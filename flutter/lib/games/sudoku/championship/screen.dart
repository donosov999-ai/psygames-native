import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shell/aux_action.dart';
import '../../../shell/game_clock.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/level_result.dart';
import '../../../shell/resume_store.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../keypad.dart';
import '../leave_guard.dart';
import '../marks.dart';
import 'board.dart';
import 'puzzle.dart';

const championshipBankAsset = 'assets/levels/sudoku-championship.json';

Future<List<ChampionshipPuzzle>> loadChampionshipBank(
  ChampionshipVariant variant,
) async {
  final data = await rootBundle.load(championshipBankAsset);
  final bank = jsonDecode(
    utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    ),
  ) as Map;
  return [
    for (final row in bank[variant.id] as List)
      ChampionshipPuzzle.fromJson(
        variant,
        (row as Map).cast<String, dynamic>(),
      ),
  ];
}

class ChampionshipSudokuScreen extends StatefulWidget {
  const ChampionshipSudokuScreen({
    super.key,
    required this.state,
    required this.variant,
  });
  final SharedState state;
  final ChampionshipVariant variant;

  @override
  State<ChampionshipSudokuScreen> createState() =>
      _ChampionshipSudokuScreenState();
}

typedef _Move = ({int cell, int digit, int notes});

class _ChampionshipSudokuScreenState extends State<ChampionshipSudokuScreen>
    with WidgetsBindingObserver {
  late final String _profile = widget.state.activeProfile;
  late final ResumeStore _resume = ResumeStore(
    widget.state,
    widget.variant.gameId,
    1,
    profile: _profile,
  );
  late final SharedLevelStore _store = SharedLevelStore(
    widget.state,
    profile: _profile,
  );
  final _clock = GameAttemptTime();
  List<ChampionshipPuzzle> _bank = [];
  LevelLadder? _ladder;
  late ChampionshipPuzzle _puzzle;
  List<int> _values = [], _notes = [], _solution = [];
  final _moves = <_Move>[];
  int _level = 1, _selected = -1, _grid = 1, _hints = 0;
  int? _stars;
  bool _pencil = false,
      _savingWin = false,
      _saveError = false,
      _loadError = false;
  Future<void> _writes = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _moves.isNotEmpty) _persist();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bank = await loadChampionshipBank(widget.variant);
      final ladder = LevelLadder(
        gameId: widget.variant.gameId,
        store: _store,
        maxLevel: bank.length,
      );
      await ladder.load();
      final snapshot = _resume.peek();
      final stars = await _store.readStars(widget.variant.gameId);
      if (!mounted) return;
      setState(() {
        _bank = bank;
        _ladder = ladder;
        final unlocked = ladder.level;
        final savedLevel = snapshot?['level'];
        _start(
          savedLevel is int && savedLevel >= 1 && savedLevel <= unlocked
              ? savedLevel
              : unlocked,
        );
        final restored = _restore(snapshot);
        if (!restored && _level != unlocked) _start(unlocked);
        if (restored && _level < unlocked && !_puzzle.isSolved(_values)) {
          ladder.selectForSetup(_level);
        }
        final earned = stars[unlocked];
        if (!restored && unlocked == bank.length && earned != null) {
          _values = _solution.toList();
          _stars = earned;
          _clock.stop();
        }
      });
      if (_stars == null && _puzzle.isSolved(_values)) unawaited(_finish());
    } catch (error) {
      debugPrint('Could not open championship Sudoku: ${error.runtimeType}');
      if (mounted) setState(() => _loadError = true);
    }
  }

  void _start(int level) {
    _level = level;
    _puzzle = _bank[level - 1];
    _solution = _puzzle.solve(limit: 1).single;
    _values = _puzzle.givens.toList();
    _notes = List.filled(_values.length, 0);
    _moves.clear();
    _stars = null;
    _selected = -1;
    _grid = 1;
    if (widget.variant == ChampionshipVariant.linked &&
        !_values.getRange(36, 72).contains(0)) {
      final blank = _values.indexOf(0);
      if (blank >= 0) _grid = blank ~/ 36;
    }
    _hints = 0;
    _pencil = false;
    _saveError = false;
    LessonUsed.reset();
    _clock.restart();
  }

  bool _restore(Map<String, Object?>? snapshot) {
    if (snapshot == null || snapshot['level'] != _level) return false;
    final values = snapshot['values'];
    final notes = snapshot['notes'];
    if (values is! List ||
        notes is! List ||
        values.length != _values.length ||
        notes.length != _notes.length ||
        values.indexed.any((entry) {
          final (cell, value) = entry;
          final given = _puzzle.givens[cell];
          return value is! int ||
              value < 0 ||
              value > _puzzle.digits ||
              (given != 0 && given != value);
        }) ||
        notes.any(
          (note) => note is! int || note < 0 || note >= 1 << _puzzle.digits,
        )) {
      return false;
    }
    _values = values.cast<int>().toList();
    _notes = notes.cast<int>().toList();
    final selected = snapshot['selected'];
    if (selected is int && selected >= -1 && selected < _values.length) {
      _selected = selected;
    }
    final grid = snapshot['grid'];
    if (grid is int && grid >= 0 && grid < 3) _grid = grid;
    final hints = snapshot['hints'];
    if (hints is int && hints >= 0) _hints = hints;
    _pencil = snapshot['pencil'] == true;
    for (final row
        in (snapshot['moves'] is List ? snapshot['moves'] as List : const [])) {
      if (row case [final int cell, final int digit, final int note]
          when cell >= 0 &&
              cell < _values.length &&
              _puzzle.givens[cell] == 0 &&
              digit >= 0 &&
              digit <= _puzzle.digits &&
              note >= 0 &&
              note < 1 << _puzzle.digits) {
        _moves.add((cell: cell, digit: digit, notes: note));
      }
    }
    final elapsed = snapshot['elapsedMs'];
    if (elapsed is int && elapsed >= 0) _clock.restart(elapsedMs: elapsed);
    return true;
  }

  Future<void> _enqueue(Future<void> Function() write) {
    final next = _writes.then((_) => write());
    _writes = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace _) {
        debugPrint('Championship Sudoku save failed: ${error.runtimeType}');
        if (mounted) setState(() => _saveError = true);
      },
    );
    return next;
  }

  void _persist() {
    if (_ladder == null || _stars != null || _savingWin) return;
    final snapshot = <String, Object?>{
      'level': _level,
      'values': _values.toList(),
      'notes': _notes.toList(),
      'selected': _selected,
      'grid': _grid,
      'pencil': _pencil,
      'hints': _hints,
      'moves': [
        for (final m in _moves) [m.cell, m.digit, m.notes],
      ],
      'elapsedMs': _clock.elapsedMs,
    };
    unawaited(_enqueue(() => _resume.save(snapshot)).catchError((Object _) {}));
  }

  void _select(int cell) {
    if (_savingWin || _stars != null) return;
    setState(() => _selected = cell);
    _persist();
  }

  void _selectGrid(int board) {
    if (_savingWin || _stars != null) return;
    setState(() {
      _grid = board;
      if (_selected >= 0) _selected = board * 36 + _selected % 36;
    });
    _persist();
  }

  void _put(int digit, {bool hint = false}) {
    final cell = _selected;
    if (cell < 0 || _puzzle.givens[cell] != 0 || _savingWin || _stars != null) {
      return;
    }
    final pencil = _pencil && !hint;
    if (pencil && _values[cell] != 0) return;
    final note = pencil
        ? pencilInput(_notes[cell], digit, max: _puzzle.digits)
        : _notes[cell];
    if (pencil ? note == _notes[cell] : digit == _values[cell]) return;
    setState(() {
      _moves.add((cell: cell, digit: _values[cell], notes: _notes[cell]));
      if (pencil) {
        _notes[cell] = note;
      } else {
        _values[cell] = digit;
      }
      if (hint) _hints++;
    });
    _persist();
    if (_puzzle.isSolved(_values)) unawaited(_finish());
  }

  void _hint() {
    if (_savingWin || _stars != null) return;
    final target = _selected >= 0 && _solution[_selected] != _values[_selected]
        ? _selected
        : _values.indexed.where((v) => v.$2 != _solution[v.$1]).firstOrNull?.$1;
    if (target == null) return;
    _selected = target;
    if (widget.variant == ChampionshipVariant.linked) _grid = target ~/ 36;
    _put(_solution[target], hint: true);
  }

  void _undo() {
    if (_moves.isEmpty || _savingWin || _stars != null) return;
    final move = _moves.removeLast();
    setState(() {
      _selected = move.cell;
      _values[move.cell] = move.digit;
      _notes[move.cell] = move.notes;
      if (widget.variant == ChampionshipVariant.linked) _grid = move.cell ~/ 36;
    });
    _persist();
  }

  Future<void> _finish() async {
    if (_savingWin || _stars != null || !_puzzle.isSolved(_values)) return;
    final ladder = _ladder!;
    setState(() {
      _savingWin = true;
      _saveError = false;
    });
    _clock.stop();
    try {
      await _writes;
      final earned = _hints == 0 ? 3 : 2;
      final existing =
          (await _store.readStars(widget.variant.gameId))[_level] ?? 0;
      // The resume snapshot still contains the solved board if a previous
      // attempt was interrupted between the ladder and stars writes.
      if (ladder.level != _level) {
        await _store.writeStars(widget.variant.gameId, {
          ...await _store.readStars(widget.variant.gameId),
          _level: existing > earned ? existing : earned,
        });
      } else if (ladder.lastSavedWin?.level != _level) {
        final saved = await ladder.win(
          stars: earned,
          timeSeconds: _clock.seconds,
        );
        if (!saved && ladder.lastSavedWin == null) {
          throw StateError('Victory was not saved');
        }
      }
      await _enqueue(_resume.clear);
      if (mounted) setState(() => _stars = earned);
    } catch (error) {
      debugPrint(
        'Championship Sudoku victory save failed: ${error.runtimeType}',
      );
      if (mounted) setState(() => _saveError = true);
    } finally {
      if (mounted) setState(() => _savingWin = false);
    }
  }

  Future<void> _changeLevel(int level) async {
    if (_savingWin) return;
    await restartGuarded(
      context,
      live: _stars == null && _moves.isNotEmpty,
      deal: () async {
        if (!mounted) return;
        await _ladder!.pick(level);
        if (!mounted) return;
        setState(() => _start(level));
        _persist();
      },
    );
  }

  void _restart() {
    if (_savingWin) return;
    unawaited(
      restartGuarded(
        context,
        live: _stars == null && _moves.isNotEmpty,
        deal: () {
          setState(() => _start(_level));
          _persist();
        },
      ),
    );
  }

  void _rules() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L.t(widget.variant.titleKey)),
        content: SingleChildScrollView(
          child: Text(switch (widget.variant) {
            ChampionshipVariant.linked => L.t('sudokuLinkedRules'),
            ChampionshipVariant.flower => L.t('sudokuHexFlowerRules'),
            ChampionshipVariant.polyomino => L.t('sudokuParityPolyominoRules'),
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L.t('close')),
          ),
        ],
      ),
    );
  }

  List<HudItem> get _hud {
    var blanks = 0;
    var filled = 0;
    for (var cell = 0; cell < _values.length; cell++) {
      if (_puzzle.givens[cell] != 0) continue;
      blanks++;
      if (_values[cell] != 0) filled++;
    }
    return [
      HudItem(
        key: const Key('championship-hud-level'),
        label: L.t('level'),
        value: '$_level/${_bank.length}',
        icon: Icons.trending_up,
        meaning: HudMeaning.level,
      ),
      HudItem(
        key: const Key('championship-hud-progress'),
        label: L.t('progress'),
        value: '$filled/$blanks',
        widthSample: '88/88',
        icon: Icons.grid_on,
      ),
      HudItem(
        key: const Key('championship-hud-stars'),
        label: L.t('score'),
        value: '${_stars ?? 0}/3',
        widthSample: '3/3',
        icon: Icons.star_outline,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ladder = _ladder;
    final ready = ladder != null && _bank.isNotEmpty && !_loadError;
    return GameShell(
      title: L.t(widget.variant.titleKey),
      onRules: _rules,
      levelMap: ready,
      playLevel: ready ? _changeLevel : null,
      hud: ready ? _hud : const [],
      field: (context, height) {
        if (_loadError) {
          return Center(child: Text(L.t('sudokuChampionshipLoadError')));
        }
        if (!ready) return const Center(child: CircularProgressIndicator());
        return Center(
          child: SizedBox(
            height: height,
            child: Column(
              children: [
                if (_level == 1 ||
                    widget.variant == ChampionshipVariant.polyomino)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                    child: Text(
                      widget.variant == ChampionshipVariant.polyomino
                          ? L.f('sudokuPolyominoSize', {
                              'n': '${_puzzle.islandSize}',
                            })
                          : widget.variant == ChampionshipVariant.linked
                          ? L.t('sudokuLinkedStarter')
                          : L.t('sudokuHexFlowerStarter'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ChampionshipBoard(
                      puzzle: _puzzle,
                      values: _values,
                      notes: _notes,
                      selected: _selected,
                      grid: _grid,
                      onCell: _select,
                      onGrid: _selectGrid,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      auxRow: !ready || _stars != null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('championship-undo'),
                  icon: Icons.undo,
                  jewelAssetId: 'undo',
                  label: L.t('btn_undo'),
                  onPressed: _moves.isEmpty || _savingWin ? null : _undo,
                ),
                AuxAction(
                  key: const Key('championship-hint'),
                  icon: Icons.lightbulb_outline,
                  jewelAssetId: 'hint',
                  label: L.t('btn_hint'),
                  onPressed: _savingWin ? null : _hint,
                ),
                AuxAction(
                  key: const Key('championship-pencil'),
                  icon: Icons.edit_outlined,
                  jewelAssetId: 'notes',
                  label: L.t('sudokuPencilMode'),
                  active: _pencil,
                  onPressed: _savingWin
                      ? null
                      : () {
                          setState(() => _pencil = !_pencil);
                          _persist();
                        },
                ),
              ],
            ),
      pauseActions: ready
          ? [
              PauseAction(
                label: L.t('restart'),
                icon: Icons.refresh,
                onPressed: _restart,
              ),
            ]
          : const [],
      toolbar: !ready ? null : _toolbar(ladder),
    );
  }

  Widget _toolbar(LevelLadder ladder) {
    if (_stars case final stars?) {
      final next = _level + 1;
      final finished = next > _bank.length;
      return LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: true,
          playedLevel: _level,
          earnedStars: stars,
          advanceLadder: ladder,
          auto: false,
          layout: GameOutcomeLayout.inline,
          nextKey: const Key('championship-next'),
          nextLabel: finished ? L.t('retry') : null,
          playNext: finished ? _restart : () => _changeLevel(next),
        ),
      );
    }
    if (_saveError && _puzzle.isSolved(_values)) {
      return TextButton(
        onPressed: _savingWin ? null : _finish,
        child: Text(L.t('sudokuChampionshipSaveError')),
      );
    }
    return SudokuKeys(
      n: _puzzle.digits,
      onDigit: _put,
      onErase: () => _put(0),
      onPaint: (_) {},
    );
  }
}

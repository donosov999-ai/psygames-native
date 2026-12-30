import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../diogen/logic_model.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const suguruDiceRoute = '/games/suguru-dice';
const suguruDiceGameId = 'suguru_dice';

typedef _Position = ({List<int> digits, List<int> regions, Set<int> pending});

class SuguruDiceScreen extends StatefulWidget {
  const SuguruDiceScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<SuguruDiceScreen> createState() => _SuguruDiceScreenState();
}

class _SuguruDiceScreenState extends State<SuguruDiceScreen> {
  late final _personal = SpatialCourse.personal;
  late final _draft = ResumeStore(
    widget.state,
    suguruDiceGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: suguruDiceGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: suguruDiceCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <_Position>[];
  late _Position _position = _opening(_deal);
  var _level = 1;
  var _ready = false;
  var _won = false;
  var _outlining = false;
  int? _selected;
  String? _notice;
  Future<void> _writes = Future.value();

  SuguruDiceDeal get _deal => suguruDiceCourse[_level - 1];
  String get _title => L.t('worldSuguruDice');
  String get _rule => L.t('worldSuguruDiceRule');
  _Position _opening(SuguruDiceDeal deal) => (
    digits: deal.opening(),
    regions: List.filled(deal.cellCount, -1),
    pending: const {},
  );
  bool get _canEnter =>
      !_outlining && _selected != null && !_deal.givens.containsKey(_selected);
  int get _diceCount => _position.regions.toSet().where((id) => id >= 0).length;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _draft.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      _position = _opening(_deal);
      final rawDigits = saved?['digits'];
      final rawRegions = saved?['regions'];
      final rawPending = saved?['pending'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          rawDigits is List &&
          rawDigits.every((v) => v is int) &&
          rawRegions is List &&
          rawRegions.every((v) => v is int)) {
        final digits = rawDigits.cast<int>();
        final regions = rawRegions.cast<int>();
        if (_deal.canRestore(digits, regions) &&
            !_deal.solved(digits, regions)) {
          final pending =
              rawPending is List &&
                  rawPending.length <= 6 &&
                  rawPending.every(
                    (i) =>
                        i is int &&
                        _deal.active.contains(i) &&
                        regions[i] == -1,
                  )
              ? rawPending.cast<int>().toSet()
              : <int>{};
          _position = (digits: digits, regions: regions, pending: pending);
          _outlining = pending.isNotEmpty;
        }
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final (digits: digits, regions: regions, pending: pending) = _position;
    final given = _deal.opening();
    final clear =
        _won ||
        (_diceCount == 0 &&
            pending.isEmpty &&
            digits.indexed.every((entry) => entry.$2 == given[entry.$1]));
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _draft.clear();
          } else {
            await _draft.save({
              'level': level,
              'digits': digits,
              'regions': regions,
              'pending': pending.toList(),
            });
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _position = _opening(_deal);
      _selected = null;
      _outlining = false;
      _notice = null;
      _undo.clear();
      _won = false;
    });
    _save();
  }

  void _tap(int cell) {
    if (!_ready || _won) return;
    if (!_outlining) {
      setState(() {
        _selected = cell;
        _notice = null;
      });
      return;
    }
    final (digits: digits, regions: regions, pending: pending) = _position;
    final id = regions[cell];
    if (id >= 0) {
      if (pending.isNotEmpty) {
        _reject(L.t('worldSuguruClear'));
        return;
      }
      _edit((
        digits: digits,
        regions: [for (final n in regions) n == id ? -1 : n],
        pending: _deal.cellsFor(regions, id),
      ));
      return;
    }

    final outline = {...pending};
    if (outline.remove(cell)) {
      _edit((digits: digits, regions: regions, pending: outline));
      return;
    }
    if (outline.length == 6) {
      _reject(L.t('worldSuguruClear'));
      return;
    }
    if (outline.isNotEmpty && !_deal.neighbors(cell).any(outline.contains)) {
      _reject(L.t('worldSuguruAdjacent'));
      return;
    }
    outline.add(cell);
    if (outline.length != 6) {
      _edit((digits: digits, regions: regions, pending: outline));
      return;
    }
    final fold = _deal.fold(outline);
    if (fold == null) {
      _edit((
        digits: digits,
        regions: regions,
        pending: outline,
      ), notice: L.t('worldSuguruBadNet'));
      return;
    }
    final slot = Iterable<int>.generate(_deal.active.length ~/ 6)
        .firstWhere((id) => !regions.contains(id));
    final updated = [...regions];
    for (final i in outline) {
      updated[i] = slot;
    }
    _edit((digits: digits, regions: updated, pending: const {}));
  }

  void _reject(String notice) {
    setState(() => _notice = notice);
    unawaited(_completion.rejectBoard());
  }

  void _enter(int digit) {
    final cell = _selected;
    if (cell == null || !_canEnter || digit == _position.digits[cell]) return;
    _edit((
      digits: [..._position.digits]..[cell] = digit,
      regions: _position.regions,
      pending: _position.pending,
    ));
  }

  String? _boardNotice(_Position pos) {
    if (_deal.active.any((i) => _deal.duplicate(i, pos.digits))) {
      return L.t('worldSuguruRepeated');
    }
    final ids = pos.regions.toSet().where((i) => i >= 0);
    for (final id in ids) {
      final cells = _deal.cellsFor(pos.regions, id);
      if (cells.every((i) => pos.digits[i] > 0) &&
          !_deal.formsDie(_deal.fold(cells)!, pos.digits)) {
        return L.t('worldSuguruOpposite');
      }
    }
    return null;
  }

  void _edit(_Position pos, {String? notice}) {
    setState(() {
      _undo.add(_position);
      _position = pos;
      _notice = notice ?? _boardNotice(pos);
      _won = _deal.solved(pos.digits, pos.regions);
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (_notice != null) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    setState(() {
      _position = _undo.removeLast();
      _notice = _boardNotice(_position);
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final demo = SuguruDiceDeal(
      width: 3,
      height: 4,
      active: const {1, 3, 4, 5, 7, 10},
      givens: const {},
    );
    const digits = [0, 1, 0, 3, 2, 4, 0, 6, 0, 0, 5, 0];
    return NativeSpatialLesson([
      (
        explanation: L.t('worldSuguruLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: SuguruDiceBoard(
            deal: demo,
            digits: digits,
            regions: List.filled(12, -1),
            pending: demo.active,
          ),
        ),
      ),
    ]);
  }

  Widget _keypad() => SudokuKeys(
    n: 6,
    maxRows: 2,
    firstRowCount: 3,
    enabled: _canEnter,
    digitKey: sudokuDigitKeys('suguru-dice'),
    onDigit: _enter,
    onErase: null,
    onPaint: (_) {},
  );

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: suguruDiceRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) {
      final deal = suguruDiceCourse[level - 1];
      final initial = _opening(deal);
      return SizedBox(
        height: 150,
        child: SuguruDiceBoard(
          deal: deal,
          digits: initial.digits,
          regions: initial.regions,
        ),
      );
    },
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, suguruDiceCourse.length),
        HudItem(
          icon: Icons.casino_outlined,
          label: L.t('worldSuguruDiceCount'),
          value: '$_diceCount/${_deal.active.length ~/ 6}',
        ),
      ],
      levelMap: _ready && _personal,
      playLevel: _personal
          ? (level) => SpatialCourse.play(context, _ladder, level, _start)
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh_rounded,
          onPressed: () {
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          },
        ),
      ],
      field: (context, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: SuguruDiceBoard(
                      deal: _deal,
                      digits: _position.digits,
                      regions: _position.regions,
                      pending: _position.pending,
                      selected: !_outlining && !_won ? _selected : null,
                      rejected:
                          _outlining &&
                          _position.pending.length == 6 &&
                          _deal.fold(_position.pending) == null,
                      onCell: _won ? null : _tap,
                    ),
                  ),
                  if (!_won) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _notice ??
                            (_outlining
                                ? L.t('worldSuguruOutlinePrompt')
                                : L.t('worldSuguruNumberPrompt')),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (!_outlining) _keypad(),
                  ],
                ],
              ),
            ),
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('suguru-dice-outline'),
                  label: L.t('worldSuguruOutline'),
                  icon: Icons.casino_outlined,
                  active: _outlining,
                  onPressed: () => setState(() {
                    _outlining = !_outlining;
                    _notice = _boardNotice(_position);
                  }),
                ),
                AuxAction(
                  icon: Icons.backspace_outlined,
                  label: L.t('a11yErase'),
                  onPressed: _outlining
                      ? _position.pending.isEmpty
                            ? null
                            : () => _edit((
                                digits: _position.digits,
                                regions: _position.regions,
                                pending: const {},
                              ))
                      : !_canEnter
                      ? null
                      : () => _enter(unentered),
                ),
                AuxAction(
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _undo.isEmpty ? null : _rewind,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == suguruDiceCourse.length) {
                  _ladder.restoreAttemptLevel(_level);
                  _start(_level);
                } else {
                  unawaited(
                    SpatialCourse.play(context, _ladder, _level + 1, _start),
                  );
                }
              },
            )
          : null,
    ),
  );

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}

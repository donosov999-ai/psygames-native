import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/puzzle_cover_art.dart';
import '../../shell/resume_store.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import 'model.dart';

const numberTripletsRoute = '/games/number-triplets';
const numberTripletsLevelKey = 'number_triplets';

class NumberTripletsScreen extends StatefulWidget {
  const NumberTripletsScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<NumberTripletsScreen> createState() => _NumberTripletsScreenState();
}

class _NumberTripletsScreenState extends State<NumberTripletsScreen> {
  late final _ladder = LevelLadder(
    gameId: numberTripletsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: NumberTriplets.boards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  late final _resume = ResumeStore(widget.state, numberTripletsLevelKey, 1);
  late final _personal = !GamePreset.isTransit && !GamePreset.isWarmup;
  var _ready = false;
  var _playing = false;
  var _stage = 0;
  var _rejected = false;
  var _won = false;
  int? _first;
  final _pieces = <List<int>>[];
  final _history = <List<List<int>>>[];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    final savedLevel = saved?['level'];
    if (savedLevel is int && savedLevel >= 1 && savedLevel <= _ladder.best) {
      _ladder.restoreAttemptLevel(savedLevel);
    }
    setState(() {
      _ready = true;
      _stage = _completion.playingLevel - 1;
      if (!showPersonalGameHome(true)) {
        _playing = true;
        _restore(_stage + 1);
      }
    });
  }

  void _restore(int level) {
    if (!_personal) return;
    final saved = _resume.peek();
    if (saved?['level'] != level || saved?['pieces'] is! List) return;
    final board = NumberTriplets.boards[level - 1];
    final pieces = <List<int>>[];
    for (final raw in saved!['pieces'] as List) {
      if (raw is! List || raw.length != 3 || raw.any((n) => n is! int)) return;
      final piece = raw.cast<int>().toList();
      if (!board.fits(pieces, piece)) return;
      pieces.add(piece);
    }
    if (board.solves(pieces)) return;
    _pieces.addAll(pieces);
  }

  void _start(int level, {bool restore = false}) {
    _completion.reset();
    setState(() {
      _stage = level - 1;
      _playing = true;
      _pieces.clear();
      _history.clear();
      _first = null;
      _won = _rejected = false;
      if (restore) _restore(level);
    });
    if (!restore && _personal) unawaited(_resume.clear());
  }

  void _save() {
    if (!_personal) return;
    if (_pieces.isEmpty || _won) {
      unawaited(_resume.clear());
    } else {
      unawaited(_resume.save({'level': _stage + 1, 'pieces': _pieces}));
    }
  }

  Future<void> _tap(NumberTriplets board, int cell) async {
    if (_won) return;
    var edited = false;
    setState(() {
      _rejected = false;
      if (_first case final first?) {
        _first = null;
        if (first == cell) return;
        final third = board.triple(first, cell);
        if (third == null || !board.fits(_pieces, third)) {
          _rejected = true;
          return;
        }
        _history.add(List.of(_pieces));
        _pieces.add(third);
        edited = true;
      } else {
        final existing = _pieces.indexWhere((piece) => piece.contains(cell));
        if (existing >= 0) {
          _history.add(List.of(_pieces));
          _pieces.removeAt(existing);
          edited = true;
        } else {
          _first = cell;
        }
      }
      _won = edited && board.solves(_pieces);
    });
    if (_rejected) {
      await _completion.rejectBoard();
      return;
    }
    if (!edited) return;
    _save();
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_ladder.level);
    } else {
      setState(() {});
    }
  }

  void _undo() {
    if (_history.isEmpty || _won) return;
    setState(() {
      final previous = _history.removeLast();
      _pieces
        ..clear()
        ..addAll(previous);
      _first = null;
      _rejected = false;
    });
    _save();
  }

  void _openLesson() {
    final demo = NumberTriplets.fromClues(
      3,
      [(3, 6), (0, 0), (0, 0)],
      [(1, 1), (1, 2), (1, 3)],
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('numberTriplets'),
          rule: L.t('numberTripletsRules'),
          steps: [LessonStep(text: L.t('numberTripletsLesson'))],
          board: (context, side, shown) => SizedBox.square(
            dimension: side,
            child: IgnorePointer(
              child: _grid(
                demo,
                Theme.of(context),
                shown == 0 ? const {} : const {0: 1, 1: 2, 2: 3},
                interactive: false,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final board = NumberTriplets.boards[_stage];
    final theme = Theme.of(context);
    final values = {
      for (final piece in _pieces)
        for (final (index, cell) in piece.indexed) cell: index + 1,
    };
    final setup = !_playing;
    void restart() => _start(_stage + 1);
    return GameShell(
      title: L.t('numberTriplets'),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_stage + 1}/${NumberTriplets.boards.length}',
          icon: Icons.trending_up,
        ),
      ],
      allowPause: !setup,
      onLesson: _openLesson,
      setupLadder: setup ? _ladder : null,
      onSetupLevelChanged: setup
          ? () => setState(() => _stage = _completion.playingLevel - 1)
          : null,
      startAction: setup
          ? GameStartAction(
              key: const Key('triplets-start'),
              onTap: () => _start(_stage + 1, restore: true),
            )
          : null,
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) => setup
          ? SetupScroll(
              height: height,
              shellOwnsStart: true,
              onStart: null,
              children: [
                GameSetupLead.ranked(
                  slug: 'number-triplets',
                  icon: Icons.grid_on,
                  art: PuzzleCoverArt.forRoute(numberTripletsRoute),
                  ladder: _ladder,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _stage = _completion.playingLevel - 1;
                  }),
                ),
                Text(L.t('numberTripletsRules'), textAlign: TextAlign.center),
              ],
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, bounds) => Center(
                        child: SizedBox.square(
                          dimension: bounds.biggest.shortestSide.clamp(
                            0.0,
                            490.0,
                          ),
                          child: _grid(
                            board,
                            theme,
                            values,
                            interactive: !_won,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_rejected)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        L.t('numberTripletsRejected'),
                        key: const ValueKey('triplets-rejected'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
      auxRow: setup
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty ? null : _undo,
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won ? null : restart,
                ),
              ],
            ),
    );
  }

  Widget _grid(
    NumberTriplets board,
    ThemeData theme,
    Map<int, int> values, {
    required bool interactive,
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      children: [
        Expanded(
          child: Row(
            children: [
              _clue('', theme),
              for (final clue in board.columns)
                _clue('${clue.occupied}', theme),
              _clue('', theme),
            ],
          ),
        ),
        for (var row = 0; row < board.size; row++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _clue('${board.rows[row].occupied}', theme),
                for (var col = 0; col < board.size; col++)
                  _cell(
                    board,
                    theme,
                    row * board.size + col,
                    values,
                    interactive: interactive,
                  ),
                _clue('${board.rows[row].sum}', theme, sum: true),
              ],
            ),
          ),
        Expanded(
          child: Row(
            children: [
              _clue('', theme),
              for (final clue in board.columns)
                _clue('${clue.sum}', theme, sum: true),
              _clue('', theme),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _clue(String text, ThemeData theme, {bool sum = false}) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Center(
        child: Text(
          text,
          style: theme.textTheme.labelLarge?.copyWith(
            color: sum
                ? theme.colorScheme.tertiary
                : theme.colorScheme.onSurface,
            fontWeight: sum ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    ),
  );

  Widget _cell(
    NumberTriplets board,
    ThemeData theme,
    int cell,
    Map<int, int> values, {
    required bool interactive,
  }) {
    final digit = values[cell];
    final selected = interactive && _first == cell;
    final colors = GamePlaySurface.boardOf(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: Semantics(
          selected: selected,
          child: OutlinedButton(
            key: ValueKey('triplets-cell-$cell'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 43),
              padding: const EdgeInsets.all(2),
              backgroundColor: selected
                  ? colors.selected
                  : digit != null
                  ? colors.cellAlt
                  : colors.cell,
              foregroundColor: selected ? colors.onStrong : colors.onCell,
              side: BorderSide(
                color: selected ? colors.selected : colors.boardLine,
                width: selected ? 2 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            onPressed: interactive ? () => _tap(board, cell) : null,
            child: Text(
              digit?.toString() ?? '·',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: digit != null ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

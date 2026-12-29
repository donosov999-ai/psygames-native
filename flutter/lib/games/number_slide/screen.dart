import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_colors.dart';
import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/shared_state.dart';
import '../../shell/shared_level_store.dart';
import '../sorting_hub/procedural_course.dart';
import 'model.dart';

class NumberSlideScreen extends StatefulWidget {
  const NumberSlideScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final SlideDifficulty mode;

  @override
  State<NumberSlideScreen> createState() => _NumberSlideScreenState();
}

class _NumberSlideScreenState extends State<NumberSlideScreen>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 155),
  );
  late final _course = RankedSortingCourse.withLadder(
    widget.state,
    LevelLadder(
      gameId: widget.mode.gameId,
      store: SharedLevelStore(widget.state),
      maxLevel: SlideDifficulty.courseLength,
      sessionType: 'number_slide',
      sessionMode: widget.mode.name,
      onEarnedVictoryCue: _feedback.victory,
    ),
  );
  late final _recordKey = SharedState.gamePreferenceKey(
    '${widget.mode.gameId}_record',
  );
  late final _feedback = AnswerFeedback(widget.state);
  late final _haptics = AppHaptics(widget.state);
  late SlideBoard _board;
  SlideBoard? _undo;
  SlideTurn? _moving;
  Offset _drag = Offset.zero;
  int _record = 0;
  int _mergedTile = 0;
  bool _loaded = false;
  int get _goal => SlideDifficulty.goalAt(_course.level);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = await _course.load();
    if (!mounted) return;
    final restored = SlideBoard.restore(widget.mode, saved?['board']);
    _board = restored ?? _deal();
    _mergedTile = restored == null ? 0 : (saved?['mergedTile'] as int? ?? 0);
    _undo = restored == null
        ? null
        : SlideBoard.restore(widget.mode, saved?['undo']);
    _record = max(
      _board.score,
      int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0,
    );
    setState(() => _loaded = true);
    _checkResult();
  }

  SlideBoard _deal() => SlideBoard.course(widget.mode, _course.level);

  void _save() {
    final record = _record;
    _course.save({'board': _board.toJson(), 'undo': _undo?.toJson(), 'mergedTile': _mergedTile},
      record: () async {
        final best = int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0;
        if (record > best) await widget.state.set(_recordKey, '$record');
      });
  }

  void _checkResult() {
    final won = _mergedTile >= _goal;
    if (!won && _board.hasMoves) return;
    final settled = _course.finish(won: won, score: _board.score);
    setState(() {});
    unawaited(settled.whenComplete(() { if (mounted) setState(() {}); }));
  }

  void _move(SlideDirection direction) {
    if (_moving != null || _course.passed != null) return;
    final next = _board.move(direction);
    if (next == null) return;
    final byDestination = <int, int>{};
    for (final tile in next.motion) {
      byDestination.update(tile.destination, (value) => value + tile.value,
        ifAbsent: () => tile.value);
    }
    final made = next.motion.fold<int>(0, (best, tile) {
      final combined = byDestination[tile.destination]!;
      return combined > tile.value ? max(best, combined) : best;
    });
    final reachedGoal = made >= _goal;
    setState(() {
      _undo = _board;
      _board = next.board;
      _mergedTile = made;
      _moving = next;
      _record = max(_record, _board.score);
    });
    _save();
    _controller.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() => _moving = null);
      if (reachedGoal) {
        unawaited(_feedback.show('number-slide', 'number-slide'));
      } else {
        unawaited(_haptics.hit());
      }
      _checkResult();
    });
  }

  void _swipe() {
    final x = _drag.dx, y = _drag.dy;
    if (max(x.abs(), y.abs()) < 18) return;
    if (x.abs() >= y.abs()) {
      _move(x < 0 ? SlideDirection.left : SlideDirection.right);
    } else {
      _move(y < 0 ? SlideDirection.up : SlideDirection.down);
    }
  }

  void _undoMove() {
    final previous = _undo;
    if (_moving != null || previous == null || _course.passed != null) return;
    setState(() {
      _board = previous;
      _undo = null;
      _mergedTile = 0;
    });
    _save();
  }

  void _restart() => _redeal();

  void _redeal({bool next = false, int? level}) {
    if (_moving != null || (_course.passed != null && !_course.settled)) return;
    if (level == null) {
      _course.begin(next: next);
    } else {
      _course.pick(level);
    }
    setState(() {
      _board = _deal();
      _undo = null;
      _mergedTile = 0;
    });
    _save();
  }

  void _lesson() {
    final example = slideExample(widget.mode);
    final after = example.move(SlideDirection.left)!.board;
    LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('numberSlide'),
          rule: L.t('numberSlideRule'),
          steps: [
            LessonStep(text: L.t('numberSlideTeachMove')),
            LessonStep(text: L.t('numberSlideTeachMerge')),
          ],
          board: (_, _, shown) => Center(
            child: NumberSlideField(board: shown == 0 ? example : after),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final mode = widget.mode;
    return GameShell(
      title: L.t('numberSlide'),
      onLesson: _lesson,
      playLevel: (level) async => _redeal(level: level),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.restart_alt,
          onPressed: _restart,
        ),
      ],
      hud: [
        HudItem(
          label: L.t('runnerCounterTarget'),
          value: '$_goal',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('blockScore'),
          value: '${_board.score}',
          icon: Icons.stars_outlined,
        ),
        HudItem(
          label: L.t('hud_best'),
          value: '$_record',
          icon: Icons.emoji_events_outlined,
        ),
      ],
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const Key('slide-undo'),
            icon: Icons.undo,
            label: L.t('numberChainsUndo'),
            onPressed: _undo == null || _moving != null || _course.passed != null
                ? null : _undoMove,
          ),
        ],
      ),
      toolbar: _course.result(_board.score, () => _redeal(next: true)),
      field: (_, height) => CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: min(
                450,
                max(180, (height - 78) * mode.columns / mode.rows),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${_board.highest} / $_goal',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                        _move(SlideDirection.left),
                    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                        _move(SlideDirection.right),
                    const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                        _move(SlideDirection.up),
                    const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                        _move(SlideDirection.down),
                  },
                  child: Focus(
                    autofocus: true,
                    child: Semantics(
                      label: L.t('courseReachTile'),
                      onIncrease: () => _move(SlideDirection.up),
                      onDecrease: () => _move(SlideDirection.down),
                      customSemanticsActions: {
                        CustomSemanticsAction(
                          label: L.t('numberSlideLeft'),
                        ): () =>
                            _move(SlideDirection.left),
                        CustomSemanticsAction(
                          label: L.t('numberSlideRight'),
                        ): () =>
                            _move(SlideDirection.right),
                      },
                      child: GestureDetector(
                        key: const Key('slide-board'),
                        behavior: HitTestBehavior.opaque,
                        dragStartBehavior: DragStartBehavior.down,
                        onPanStart: (_) => _drag = Offset.zero,
                        onPanUpdate: (event) => _drag += event.delta,
                        onPanEnd: (_) => _swipe(),
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (_, _) => NumberSlideField(
                            board: _board,
                            turn: _moving,
                            progress: _controller.value,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

SlideBoard slideExample(SlideDifficulty mode) {
  final cells = List.filled(mode.size, 0)
    ..[1] = 2
    ..[2] = 2
    ..[mode.columns] = 8
    ..[mode.columns * 2 + 1] = 16
    ..[mode.columns * (mode.rows - 1)] = 32
    ..[mode.size - 1] = 4;
  return SlideBoard(mode, cells, 42);
}

class NumberSlidePreview extends StatelessWidget {
  const NumberSlidePreview({super.key, required this.mode, this.level});
  final SlideDifficulty mode;
  final int? level;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240),
      child: NumberSlideField(board: level == null ? slideExample(mode) : SlideBoard.course(mode, level!)),
    ),
  );
}

class NumberSlideField extends StatelessWidget {
  const NumberSlideField({
    super.key,
    required this.board,
    this.turn,
    this.progress = 1,
  });

  final SlideBoard board;
  final SlideTurn? turn;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final mode = board.difficulty;
    final colors = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: mode.columns / mode.rows,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: LayoutBuilder(
            builder: (_, bounds) {
              final size = min(
                bounds.maxWidth / mode.columns,
                bounds.maxHeight / mode.rows,
              );
              Offset position(int i) =>
                  Offset(i % mode.columns * size, i ~/ mode.columns * size);
              Widget tile(
                Offset point,
                int value, {
                int? index,
                double scale = 1,
              }) => Positioned(
                left: point.dx + 3,
                top: point.dy + 3,
                width: size - 6,
                height: size - 6,
                child: Transform.scale(
                  scale: scale,
                  child: Container(
                    key: index == null ? null : ValueKey('slide-tile-$index'),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _tileColor(colors, value),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: value == 0
                        ? null
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: Text(
                                '$value',
                                style: TextStyle(
                                  fontSize: min(size * .44, 38),
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              );

              final movement = turn;
              final sliding = movement != null && progress < .78;
              return Stack(
                children: [
                  for (var i = 0; i < board.cells.length; i++)
                    tile(position(i), 0),
                  if (sliding)
                    for (final move in movement.motion)
                      tile(
                        Offset.lerp(
                          position(move.origin),
                          position(move.destination),
                          Curves.easeOutCubic.transform(progress / .78),
                        )!,
                        move.value,
                      )
                  else
                    for (final (i, value) in board.cells.indexed)
                      if (value != 0)
                        tile(
                          position(i),
                          value,
                          index: i,
                          scale: movement?.spawned == i
                              ? .65 + .35 * ((progress - .78) / .22)
                              : 1,
                        ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

Color _tileColor(ColorScheme colors, int value) {
  if (value == 0) return colors.surfaceContainerHigh;
  final tint = value >= SlideBoard.goal
      ? NumberTilePalette.slideMax
      : NumberTilePalette.slide[(value.bitLength - 2) % NumberTilePalette.slide.length];
  return Color.alphaBlend(
    tint.withValues(alpha: .55),
    colors.surfaceContainerHighest,
  );
}

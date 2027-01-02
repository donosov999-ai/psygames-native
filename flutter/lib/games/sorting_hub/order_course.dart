import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart' show InlineAnswerCue;

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'ranked_course.dart';

class SortingOrderCourse<T extends Object> extends StatefulWidget {
  const SortingOrderCourse({
    super.key,
    required this.state,
    required this.id,
    required this.title,
    required this.rule,
    required this.levels,
    required this.move,
    required this.solved,
    required this.solution,
    required this.explain,
    required this.field,
  });

  final SharedState state;
  final String id, title, rule;
  final List<T> levels;
  final T? Function(T board, int action) move;
  final bool Function(T board) solved;
  final List<int> Function(T board) solution;
  final String Function(T board, int action) explain;
  final Widget Function(T board, ValueChanged<int>? input) field;

  @override
  State<SortingOrderCourse<T>> createState() => _SortingOrderCourseState<T>();
}

class _SortingOrderCourseState<T extends Object>
    extends State<SortingOrderCourse<T>> {
  late final SortingRankedCourse _course;
  final _history = <T>[];
  final _moves = <int>[];
  var _ready = false;
  var _playing = false;
  var _rejected = false;
  var _finishing = false;
  var _level = 0;

  T get _board => _history.last;

  @override
  void initState() {
    super.initState();
    _course = SortingRankedCourse(
      widget.state,
      ladder: LevelLadder(
        gameId: widget.id,
        store: SharedLevelStore(widget.state),
        maxLevel: widget.levels.length,
      ),
      cover: '128',
    );
    _load();
  }

  Future<void> _load() async {
    await _course.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _playing = GamePreset.autostart || GamePreset.isTransit;
      _restore();
    });
  }

  void _reset() {
    _level = _course.selectedIndex;
    _moves.clear();
    _rejected = false;
    _history
      ..clear()
      ..add(widget.levels[_level]);
  }

  void _restore() {
    _reset();
    for (final move in _course.readBoard(_level)) {
      final next = move is int ? widget.move(_board, move) : null;
      if (next == null || widget.solved(next)) {
        _reset();
        return;
      }
      _moves.add(move as int);
      _history.add(next);
    }
  }

  void _start({bool restore = false}) {
    _course.completion.reset();
    setState(() {
      _playing = true;
      if (restore) {
        _restore();
      } else {
        _reset();
        _save();
      }
    });
  }

  void _save() => _course.save(_level, List<int>.of(_moves));

  Future<void> _move(int action) async {
    if (widget.solved(_board)) return;
    final next = widget.move(_board, action);
    if (next == null) {
      setState(() => _rejected = true);
      await _course.completion.rejectBoard();
      return;
    }
    setState(() {
      _rejected = false;
      _finishing = widget.solved(next);
      _moves.add(action);
      _history.add(next);
    });
    if (widget.solved(next)) {
      final advance = await _course.finish(context);
      if (!mounted) return;
      setState(() => _finishing = false);
      if (advance) _start();
    } else {
      _save();
      _course.completion.editAccepted();
    }
  }

  void _undo() {
    setState(() {
      _history.removeLast();
      _moves.removeLast();
      _rejected = false;
    });
    _save();
  }

  void _lesson() {
    final initial = widget.levels[_level];
    final frames = [initial];
    final moves = widget.solution(initial);
    for (final move in moves) {
      frames.add(widget.move(frames.last, move)!);
    }
    if (frames.length < 2) return;
    if (_playing) LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: widget.title,
          rule: widget.rule,
          steps: [
            for (final (i, move) in moves.indexed)
              LessonStep(text: widget.explain(frames[i], move)),
          ],
          board: (_, size, step) => SizedBox.square(
            dimension: size,
            child: widget.field(frames[step.clamp(0, frames.length - 1)], null),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_playing) {
      return _course.home(
        title: widget.title,
        rule: widget.rule,
        modePicker: const SizedBox.shrink(),
        play: () => _start(restore: true),
        pick: (_) => setState(_restore),
        lesson: _lesson,
        preview: OrderBoardPreview(
          child: widget.field(widget.levels[_level], null),
        ),
      );
    }
    final won = widget.solved(_board);
    return GameShell(
      title: widget.title,
      onLesson: won ? null : _lesson,
      suppressAnswerCue: true,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_level + 1}/${widget.levels.length}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('hud_moves'),
          value: '${_moves.length}',
          icon: Icons.swap_horiz,
        ),
      ],
      field: (context, h) => SizedBox(
        height: h,
        child: Column(
          children: [
            Expanded(child: widget.field(_board, won ? null : _move)),
            SizedBox(
              height: 24,
              child: _rejected
                  ? Semantics(
                      liveRegion: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const InlineAnswerCue(right: false),
                          const SizedBox(width: 6),
                          Flexible(child: Text(L.t('incorrect'))),
                        ],
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const Key('sorting-order-undo'),
            icon: Icons.undo,
            label: L.t('btn_undo'),
            onPressed: _moves.isEmpty || won ? null : _undo,
          ),
        ],
      ),
      pauseActions: [
        if (!_finishing)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.replay,
            onPressed: _start,
          ),
      ],
      toolbar: _course.completion.guestResult(context),
    );
  }
}

class OrderBoardPreview extends StatelessWidget {
  const OrderBoardPreview({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(width: 300, height: 260, child: child),
  );
}

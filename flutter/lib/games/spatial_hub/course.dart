import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/level_ladder.dart';
import 'course_setup.dart';
import 'native_lesson.dart';

/// A personal entry uses the same finite ladder as the actual board.
/// An authored trail, workout, or quick Play goes straight to that board.
class SpatialCourse extends StatefulWidget {
  const SpatialCourse({
    super.key,
    required this.ladder,
    required this.ready,
    required this.rule,
    required this.prepare,
    required this.game,
    required this.nativeLesson,
    this.route,
    this.preview,
    this.levelPreview,
  });

  final LevelLadder ladder;
  final bool ready;
  final String rule;
  final ValueChanged<int> prepare;
  final GameShell game;
  final String? route;
  final Widget? preview;
  final Widget Function(int level)? levelPreview;
  final NativeSpatialLesson Function() nativeLesson;

  static bool get personal => !GamePreset.isTransit && !GamePreset.isWarmup;

  static Future<void> play(
    BuildContext context,
    LevelLadder ladder,
    int level,
    ValueChanged<int> prepare,
  ) async {
    if (!personal) return;
    await ladder.pick(level);
    if (context.mounted) prepare(level);
  }

  @override
  State<SpatialCourse> createState() => _SpatialCourseState();
}

class _SpatialCourseState extends State<SpatialCourse> {
  late bool _started = _quickLaunch;
  int? _selected;

  bool get _quickLaunch =>
      GamePreset.autostart || GamePreset.isTransit || GamePreset.isWarmup;

  @override
  void didUpdateWidget(SpatialCourse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ladder != widget.ladder) {
      _started = _quickLaunch;
      _selected = null;
    }
  }

  void _start() {
    final level = _selected;
    // With no explicit selection, preserve the loaded attempt.
    if (level != null && level != widget.ladder.level) {
      widget.ladder.selectForSetup(level);
      widget.prepare(level);
    }
    setState(() => _started = true);
  }

  @override
  Widget build(BuildContext context) {
    final ladder = widget.ladder;
    void lesson() => widget.nativeLesson().open(
      context,
      title: widget.game.title,
      rule: widget.rule,
    );
    if (_started) {
      final game = widget.game;
      return GameLessonScope(open: lesson, child: game);
    }
    final level = _selected ?? ladder.level;
    return SpatialCourseSetup(
      title: widget.game.title,
      route: widget.route ?? '/games/${ladder.gameId.replaceAll('_', '-')}',
      ladder: ladder,
      level: level,
      rule: widget.rule,
      ready: widget.ready,
      onPick: (level) => setState(() => _selected = level),
      onStart: _start,
      onRules: widget.game.onRules,
      onLesson: widget.game.onLesson ?? lesson,
      preview: widget.levelPreview?.call(level) ?? widget.preview,
    );
  }
}

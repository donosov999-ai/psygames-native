import 'package:flutter/widgets.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_rules.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'modal_catalog.dart';

/// Authored read-only teaching. The preview displays just the board; the
/// lesson may show marked moves in a separate, immutable example position.
class DiogenModeTeaching {
  const DiogenModeTeaching({required this.preview, required this.lesson});

  final Widget preview;
  final NativeSpatialLesson Function() lesson;
}

/// Distinguishes a catalogue launch from an old contextual shortcut.
class DiogenModeScope extends InheritedWidget {
  const DiogenModeScope({
    super.key,
    required this.mode,
    required this.state,
    required super.child,
  });

  final DiogenMode mode;
  final SharedState state;

  static DiogenMode? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DiogenModeScope>()?.mode;

  @override
  bool updateShouldNotify(DiogenModeScope oldWidget) =>
      oldWidget.mode != mode || oldWidget.state != state;
}

Widget diogenModeEntry(
  BuildContext context, {
  required String id,
  required LevelLadder? ladder,
  required GameShell game,
  required ValueChanged<int> prepare,
  String? rule,
  required DiogenModeTeaching teaching,
}) {
  final mode = DiogenModeScope.of(context);
  if (mode == null || mode.id != id || ladder == null) return game;
  final instructions = rule ?? mode.rule;
  return _course(mode, ladder, game, prepare, instructions, teaching);
}

Widget _course(
  DiogenMode mode,
  LevelLadder ladder,
  GameShell game,
  ValueChanged<int> prepare,
  String instructions,
  DiogenModeTeaching teaching,
) => GameRuleText(
  text: instructions,
  child: SpatialCourse(
    ladder: ladder,
    ready: true,
    rule: instructions,
    prepare: prepare,
    game: game,
    route: mode.route,
    preview: teaching.preview,
    nativeLesson: teaching.lesson,
  ),
);

import 'package:flutter/widgets.dart';

import '../../shell/game_shell.dart';
import '../../shell/game_rules.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'modal_catalog.dart';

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
}) {
  final mode = DiogenModeScope.of(context);
  if (mode == null || mode.id != id || ladder == null) return game;
  final instructions = rule ?? mode.rule;
  final steps = <String>[];
  final clauses = instructions.split(RegExp(r'(?<=[.!?])\s+|(?<=[。！？])\s*'));
  String pending = '';
  for (final clause in clauses) {
    final step = '$pending $clause'.trim();
    // Keep abbreviated targets (such as "π") with their instruction.
    if (RegExp(r'\p{L}{3,}', unicode: true).allMatches(step).length < 2) {
      pending = step;
    } else {
      steps.add(step);
      pending = '';
    }
  }
  if (steps.isEmpty) {
    steps.add(instructions);
  } else if (pending.isNotEmpty) {
    steps.last = '${steps.last} $pending';
  }
  final hint = mode.hintKey;
  if (hint != null) {
    final text = L.t(hint);
    if (!instructions.contains(text) && !text.contains('{')) {
      steps.add(text);
    }
  }
  return GameRuleText(
    text: instructions,
    child: SpatialCourse(
      ladder: ladder,
      ready: true,
      rule: instructions,
      prepare: prepare,
      game: game,
      route: mode.route,
      preview: _BoardPreview(field: game.field),
      nativeLesson: () => NativeSpatialLesson([
        for (final explanation in steps)
          (
            explanation: explanation,
            field: (_, _) => _BoardPreview(field: game.field),
          ),
      ]),
    ),
  );
}

/// Render the mode's own field without mounting another game or changing the
/// idea of the current attempt. Use play-screen constraints rather than
/// clipping the top of a ListView to the much smaller preview rectangle.
class _BoardPreview extends StatelessWidget {
  const _BoardPreview({required this.field});

  final Widget Function(BuildContext, double) field;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 390,
          height: 530,
          child: PrimaryScrollController.none(child: field(context, 530)),
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';

import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';

typedef SpatialLessonFrame = ({
  String explanation,
  Widget Function(BuildContext, double) field,
});

/// A read-only demonstration on the same field widget as the playable board.
/// Each builder receives authored example state, never the player's attempt.
final class NativeSpatialLesson {
  const NativeSpatialLesson(this.frames);

  final List<SpatialLessonFrame> frames;

  void open(
    BuildContext context, {
    required String title,
    required String rule,
  }) {
    if (frames.isEmpty) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LessonPlayerScreen(
          title: title,
          rule: rule,
          steps: [
            for (final frame in frames) LessonStep(text: frame.explanation),
          ],
          board: (context, side, frame) => IgnorePointer(
            key: const Key('spatial-lesson-native-field'),
            child: frames[frame.clamp(0, frames.length - 1)].field(
              context,
              side,
            ),
          ),
        ),
      ),
    );
  }
}

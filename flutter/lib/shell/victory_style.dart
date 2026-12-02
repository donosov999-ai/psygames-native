import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game_colors.dart';

/// Decorative variants of a single victory. Progress, rewards, timing and
/// navigation belong to the ladder/result, never to the profile's look.
class VictoryStyle extends ThemeExtension<VictoryStyle> {
  const VictoryStyle({this.playful = false});

  final bool playful;
  int get sparkCount => playful ? 20 : 16;
  Color get sparkGlint =>
      playful ? ChromePilot.victorySparkPlayfulGlint : ChromePilot.victorySparkGlint;

  /// A small hop during departure, within the existing walk duration.
  double synapseLift(double walkProgress) {
    const hopEnd = .34;
    if (!playful || walkProgress <= 0 || walkProgress >= hopEnd) return 0;
    return 12 * math.sin(math.pi * walkProgress / hopEnd);
  }

  static VictoryStyle of(BuildContext context) =>
      Theme.of(context).extension<VictoryStyle>() ?? const VictoryStyle();

  @override
  VictoryStyle copyWith({bool? playful}) =>
      VictoryStyle(playful: playful ?? this.playful);

  @override
  VictoryStyle lerp(covariant VictoryStyle? other, double t) =>
      other == null || t < .5 ? this : other;
}

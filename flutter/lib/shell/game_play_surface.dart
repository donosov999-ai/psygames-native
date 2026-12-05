import 'package:flutter/material.dart';

import 'aurora_scope.dart';
import 'design_template.dart';
import 'game_colors.dart';

/// Playfield colors, separate from the colors of the stimuli and of the chrome.
class GamePlaySurface {
  GamePlaySurface._();

  static bool usesCrystal(BuildContext context) =>
      (AuroraFrame.of(context) ?? Theme.of(context))
          .extension<UiTemplateTheme>()
          ?.template ==
      UiTemplate.aurora;

  static GameColors boardOf(BuildContext context) {
    final theme = AuroraFrame.of(context) ?? Theme.of(context);
    final roles =
        theme.extension<GameColors>() ??
        GameColors.classicFor(theme.colorScheme);
    return usesCrystal(context)
        ? GameColors.crystalBoard(roles, theme.brightness)
        : roles;
  }

  /// Native Tatham ink is dark, including in the dark theme. Its board stays
  /// light enough to read, but picks up crystal warmth or a cooler night tone.
  static Color paperOf(BuildContext context) {
    final theme = AuroraFrame.of(context) ?? Theme.of(context);
    return theme.brightness == Brightness.dark
        ? Color.lerp(Colors.white, GameColors.auroraDark.link, .13)!
        : GameColors.crystalBoard(
            GameColors.auroraLight,
            Brightness.light,
          ).cell;
  }
}

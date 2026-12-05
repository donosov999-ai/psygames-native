import 'package:flutter/material.dart';

import 'chrome_art.dart';
import 'game_colors.dart';

/// Opt-in readability adjustments to tab content (not to shared chrome).
abstract final class AuroraReadability {
  static const routes = {
    '/',
    '/warmup-picker',
    '/statistics',
    '/pet',
  };
  static const ink = ChromePilot.readableInk;
  static const secondaryInk = ChromePilot.readableSecondaryInk;
  static const bottomGap = 20.0;

  static bool tab(BuildContext context, String? route) =>
      routes.contains(route) && ChromeArt.aurora(context);

  /// Never tint the artwork itself: mask only the content area and preserve
  /// the illuminated left/right crystal edges. Fixed ink remains legible for
  /// all equipped crystal palettes, including very light ones.
  static const matte = BoxDecoration(
    borderRadius: BorderRadius.all(Radius.circular(24)),
    gradient: LinearGradient(
      colors: [
        ChromePilot.readableMatteEdge,
        ChromePilot.readableMatteCenter,
        ChromePilot.readableMatteCenter,
        ChromePilot.readableMatteEdge,
      ],
      stops: [0, .04, .96, 1],
    ),
  );
}

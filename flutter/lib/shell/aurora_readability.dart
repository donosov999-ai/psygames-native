import 'package:flutter/material.dart';

import 'chrome_art.dart';

/// The readable shell is deliberately limited to the five main Aurora tabs
/// and the profile picker. Game chrome and other templates keep their own UI.
abstract final class AuroraReadability {
  static const routes = {
    '/',
    '/games',
    '/warmup-picker',
    '/statistics',
    '/pet',
  };
  static const ink = Color(0xFFFFF7EB);
  static const secondaryInk = Color(0xFFF5E7D6);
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
        Color(0x00150E10),
        Color(0xBF150E10),
        Color(0xBF150E10),
        Color(0x00150E10),
      ],
      stops: [0, .04, .96, 1],
    ),
  );
}

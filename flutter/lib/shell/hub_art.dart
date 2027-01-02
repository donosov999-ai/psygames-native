import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'puzzle_cover_art.dart';

/// Decorative covers only. Routes, progress and launch actions stay in hubs.json.
/// Query parameters are significant: two modes must not silently share a cover.
abstract final class HubArt {
  static const manifest = 'assets/hub_art/index.json';
  static const worldManifest = 'assets/world_art/index.json';
  static const championshipManifest = 'assets/championship_art/index.json';
  static const championshipDirectory = 'assets/championship_art/';
  static const mentalRotation = 'mental-rotation.webp';

  static Future<Map<String, dynamic>> load() async {
    Future<Map<String, dynamic>> read(String path) async {
      final bytes = await rootBundle.load(path);
      return jsonDecode(
        utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
      ) as Map<String, dynamic>;
    }

    final [standard, world, championship] = await Future.wait([
      read(manifest),
      read(worldManifest),
      read(championshipManifest),
    ]);
    return {
      ...standard,
      'worldByRoute': world['byRoute'],
      'byFamily': world['byFamily'],
      'championshipByRoute': championship['byRoute'],
    };
  }

  /// A family and its first mode share a route but have different artwork.
  static String? family(
    Map<String, dynamic> index,
    String titleKey,
    Brightness brightness,
  ) => _themePath((index['byFamily'] as Map?)?[titleKey], brightness);

  static String? resolve(
    Map<String, dynamic> index,
    String route,
    Brightness brightness,
  ) =>
      PuzzleCoverArt.forRoute(route) ??
      themed(index, route, brightness) ??
      _themePath((index['worldByRoute'] as Map?)?[route], brightness) ??
      ((index['championshipByRoute'] as Map?)?[route] as String?);

  /// Only artwork specifically supplied for this theme and route.
  static String? themed(
    Map<String, dynamic> index,
    String route,
    Brightness brightness,
  ) => _themePath((index['byRoute'] as Map?)?[route], brightness);

  static String? _themePath(Object? entry, Brightness brightness) {
    final path = (entry as Map?)?[brightness.name];
    return path is String ? path : null;
  }

  /// Картинка без тёмной пары в тёмной теме притеняется каркасом, а готовые тёмные
  /// картинки остаются как нарисованы (решение Дениса 27.12.2026). Светлый фон уходит в
  /// темноту, цвета остаются сочными: серая плёнка делала плитку похожей на выключенную.
  /// В светлой теме картинка не меняется.
  static Widget atNight(BuildContext context, Widget cover) =>
      Theme.of(context).brightness == Brightness.light
      ? cover
      : ColorFiltered(colorFilter: _night, child: cover);

  static final _night = () {
    const saturation = 1.55, gain = 1.05, shift = -118.0;
    const r = .2126 * (1 - saturation), g = .7152 * (1 - saturation), b = .0722 * (1 - saturation);
    return const ColorFilter.matrix(<double>[
      (r + saturation) * gain, g * gain, b * gain, 0, shift,
      r * gain, (g + saturation) * gain, b * gain, 0, shift,
      r * gain, g * gain, (b + saturation) * gain, 0, shift,
      0, 0, 0, 1, 0,
    ]);
  }();

  static String mentalRotationPath(Brightness brightness) =>
      'assets/hub_art/${brightness.name}/$mentalRotation';
}

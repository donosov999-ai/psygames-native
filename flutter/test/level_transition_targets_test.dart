import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

/// 🔴 ЦЕЛИ СТУПЕНЕЙ-ПЕРЕХОДОВ ЛЕСТНИЦЫ «СУДОКУ» — ОТКРЫВАЮТСЯ И ОТДАЮТ ИТОГ (задача 4e3d3443).
///
/// The assets provide the routes; only non-obvious source-directory aliases
/// need to be listed here. New generated trails use the same test.
///
/// 📍 ЗАЧЕМ. Переход узнаёт итог только от [LevelLadder] (`win`/`fail`) или от
/// `LevelLadder.reportOutcome`. Замер 02.10.2026: «Бездна» не делала ни того ни другого —
/// босс 128 и 176 не узнал бы победы никогда. Экран, который молчит, ступенью быть не может.
const targets = <String, String>{
  '/games/cats': 'cats',
  '/games/puzzles?mode=Towers': 'puzzles',
  '/games/puzzles?mode=Unequal': 'puzzles',
  '/games/puzzles?mode=Keen': 'puzzles',
  '/games/puzzles?mode=Solo': 'puzzles',
  '/games/puzzles?mode=Undead': 'puzzles',
  '/games/puzzles?mode=Singles': 'puzzles',
  '/games/puzzles?mode=Filling': 'puzzles',
  '/games/sudoku-samurai': 'samurai',
  '/games/sudoku-fractal': 'fractal',
  '/games/sudoku-fractal-deep': 'deep',
};

final _files = Directory('assets/levels').listSync().whereType<File>().where(
  (file) => RegExp(r'-(trail|trail-siblings|ladder-transit)\.json$').hasMatch(file.path),
).toList();

Map<String, String> _declaredTargets() {
  final routes = <String, String>{...targets};
  const aliases = {
    'sudoku-samurai': 'samurai',
    'sudoku-fractal': 'fractal',
    'sudoku-fractal-deep': 'deep',
    'go-no-go': 'gonogo',
    'nut-sort': 'sort_tubes',
    'pizza-sort': 'cake_sort',
  };
  for (final file in _files) {
    final doc = jsonDecode(file.readAsStringSync());
    final steps = switch (doc) {
      final List rows => rows,
      final Map root => root['steps'] ?? root['stages'],
      _ => null,
    };
    if (steps is! List || steps.isEmpty) {
      throw StateError('${file.path}: expected a non-empty steps list');
    }
    for (final row in steps.cast<Map>()) {
      final supplemental = const {
        'chess-puzzle-trail.json', 'sorting-trail-siblings.json',
      }.contains(file.uri.pathSegments.last);
      for (final route in [
        row['route'], row['game'], row['bossGame'],
        if (row['slug'] case final String slug when supplemental) '/games/$slug',
        if (row['mode'] case final String mode when supplemental)
          '/games/puzzles?mode=${Uri.encodeComponent(mode)}',
      ]) {
        if (route is! String || !route.startsWith('/games/')) continue;
        final slug = Uri.parse(route).pathSegments.last;
        routes[route] = aliases[slug] ?? slug.replaceAll('-', '_');
      }
    }
  }
  return routes;
}

void main() {
  for (final f in _files) {
    final name = f.uri.pathSegments.last;
    // Embedded courses still present a confirmed shared outcome even though
    // they do not launch each task as another game route.
    final embeddedCourse = name == 'language-trail.json';
    final host = switch (name) {
      'span-trail.json' => 'span_hub',
      'language-trail.json' => 'languages/trail',
      'word-games-trail.json' => 'languages/trail',
      'spatial-trail.json' => 'spatial_hub',
      'chess-puzzle-trail.json' => 'authored_trails',
      'sorting-trail-siblings.json' => 'sorting_hub',
      _ when name.startsWith('sudoku-') => 'sudoku',
      _ => name.replaceAll('.json', '').replaceAll('-', '_'),
    };
    test('$name uses the shared transition controller', () {
      final directory = Directory('lib/games/$host');
      expect(directory.existsSync(), isTrue, reason: 'Unregistered trail host: $host');
      final sources = directory.listSync(recursive: true).whereType<File>()
          .where((file) => file.path.endsWith('.dart'));
      final shared = sources.any((file) {
        final source = file.readAsStringSync();
        return embeddedCourse
            ? source.contains('LevelResult.adapt(') && source.contains('RecordedLevelJourney(')
            : source.contains('LevelTransition.play(');
      });
      expect(shared, isTrue,
          reason: 'The host must not implement its own guest outcome, voice or map navigation');
    });
  }
  for (final e in _declaredTargets().entries) {
    test('${e.key} — нативный экран, и он отдаёт итог', () {
      final route = HybridApp.routeOf(e.key);
      // Some routes have a dedicated native alias; the others resolve the
      // base screen and LevelTransition passes the original query as preset.
      expect(route, anyOf(e.key, Uri.parse(e.key).path),
          reason: 'адрес лестницы не находит нативный экран');
      expect(HybridApp.native.containsKey(route), isTrue);

      final src = Directory('lib/games/${e.value}')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .map((f) => f.readAsStringSync())
          .join('\n');
      final viaLadder = RegExp(r'LevelLadder\(').hasMatch(src) &&
          (RegExp(r'\.win\(').hasMatch(src) || src.contains('BossRound.countedWinThenBoss('));
      final direct = src.contains('LevelLadder.reportOutcome(');
      expect(viaLadder || direct, isTrue,
          reason: 'lib/games/${e.value}: ни лестницы с win, ни reportOutcome — итог ступени не придёт');
    });
  }
}

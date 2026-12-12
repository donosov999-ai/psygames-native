import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test(
    'Cube preserves all four solids and wins the new icosahedron deals',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Cube');
      final original = engine.presetsOf(index);
      final steps = resolveSteps(PuzzleModes.all['Cube']!, engine, index);
      final fixtures = (jsonDecode(
        File('test/fixtures/spatial_cube_ordinary.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();

      expect(original, hasLength(4));
      expect(steps, hasLength(20));
      expect(fixtures, hasLength(16));
      for (final (i, old) in original.indexed) {
        expect(steps[i].params, old.params);
        expect(steps[i].title, old.name);
        expect(steps[i].seed, isNull);
      }

      var previousRolls = 0;
      var previousVisitBound = 0;
      final initialFrames = <String>{};
      for (final (i, fixture) in fixtures.indexed) {
        final level = steps[original.length + i];
        final label = 'level ${original.length + i + 1}';
        final route = (fixture['route'] as List).cast<int>();
        final visitBound = fixture['visit_lower_bound'] as int;
        expect(route.length, greaterThan(previousRolls), reason: label);
        expect(
          visitBound,
          greaterThanOrEqualTo(previousVisitBound),
          reason: label,
        );
        previousRolls = route.length;
        previousVisitBound = visitBound;
        expect(level.params, 'i3x3', reason: label);
        expect(level.params, fixture['params'], reason: label);
        expect(level.seed, fixture['seed'], reason: label);
        expect(engine.start(index, level.params, level.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        expect(
          initialFrames.add(engine.draw().join('\n')),
          isTrue,
          reason: label,
        );
        final start = engine.statePos;
        for (final direction in route) {
          engine.cursor(direction);
        }
        expect(engine.statePos - start, route.length, reason: label);
        expect(engine.status, 1, reason: label);
        expect(engine.undo(), isTrue, reason: label);
        expect(engine.status, 0, reason: label);
      }
    },
  );
}

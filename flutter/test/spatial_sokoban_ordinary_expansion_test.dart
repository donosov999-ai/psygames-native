import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test(
    'Sokoban keeps its five old slots and wins 15 new 20×16 deals',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Sokoban');
      final steps = resolveSteps(PuzzleModes.all['Sokoban']!, engine, index);
      final fixtures = (jsonDecode(
        File('test/fixtures/spatial_sokoban_ordinary.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();
      const previous = ['10x8', '12x10', '14x11', '16x12', '20x16'];

      expect(steps, hasLength(20));
      expect(fixtures, hasLength(15));
      for (final (i, params) in previous.indexed) {
        expect(steps[i].params, params);
        expect(steps[i].title, params.replaceFirst('x', '×'));
        expect(steps[i].seed, isNull);
      }

      var lastLowerBound = 0;
      final initialFrames = <String>{};
      for (final (i, fixture) in fixtures.indexed) {
        final level = steps[previous.length + i];
        final label = 'level ${previous.length + i + 1}';
        final lowerBound = fixture['push_lower_bound'] as int;
        expect(lowerBound, greaterThan(lastLowerBound), reason: label);
        lastLowerBound = lowerBound;
        expect(level.params, '20x16', reason: label);
        expect(level.seed, fixture['seed'], reason: label);
        expect(engine.start(index, level.params, level.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        expect(
          initialFrames.add(engine.draw().join('\n')),
          isTrue,
          reason: label,
        );
        final start = engine.statePos;
        final route = fixture['route'] as String;
        for (final move in route.codeUnits) {
          engine.cursor(move - 0x30);
        }
        expect(engine.statePos - start, route.length, reason: label);
        expect(engine.status, 1, reason: label);
        expect(engine.undo(), isTrue, reason: label);
        expect(engine.status, 0, reason: label);
        engine.cursor(route.codeUnitAt(route.length - 1) - 0x30);
        expect(engine.status, 1, reason: label);
      }
    },
  );
}

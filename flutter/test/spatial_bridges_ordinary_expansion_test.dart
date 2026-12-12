import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test(
    'Bridges keeps nine stock slots and extends the 15×15 hard board',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Bridges');
      final original = engine.presetsOf(index);
      final steps = resolveSteps(PuzzleModes.all['Bridges']!, engine, index);
      final fixtures = (jsonDecode(
        File('test/fixtures/spatial_bridges_ordinary.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();

      expect(original, hasLength(9));
      expect(steps, hasLength(20));
      expect(fixtures, hasLength(11));
      for (final (i, old) in original.indexed) {
        expect(steps[i].params, old.params);
        expect(steps[i].title, old.name);
        expect(steps[i].seed, isNull);
      }

      var previousBridges = 0;
      var previousIslands = 0;
      final initialFrames = <String>{};
      for (final (i, fixture) in fixtures.indexed) {
        final level = steps[original.length + i];
        final label = 'level ${original.length + i + 1}';
        expect(level.params, '15x15i30e10m2d2', reason: label);
        expect(level.seed, fixture['seed'], reason: label);
        expect(engine.start(index, level.params, level.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        expect(
          initialFrames.add(engine.draw().join('\n')),
          isTrue,
          reason: label,
        );
        final start = engine.statePos;
        final islands = <(int, int)>{};
        final tile = engine.size.w ~/ 16;
        var bridges = 0;
        for (final link in fixture['links'] as List) {
          final [x, y, targetX, targetY, copies] = (link as List).cast<int>();
          islands.add((x, y));
          islands.add((targetX, targetY));
          final endX = (targetX + 1) * tile;
          final endY = (targetY + 1) * tile;
          for (var n = 0; n < copies; n++) {
            engine.pointer((x + 1) * tile, (y + 1) * tile, 0);
            engine.pointer(endX, endY, 1);
            engine.pointer(endX, endY, 2);
            bridges++;
          }
        }
        expect(bridges, fixture['bridges'], reason: label);
        expect(bridges, greaterThan(previousBridges), reason: label);
        expect(islands.length, fixture['islands'], reason: label);
        expect(
          islands.length,
          greaterThanOrEqualTo(previousIslands),
          reason: label,
        );
        previousBridges = bridges;
        previousIslands = islands.length;
        expect(engine.statePos - start, bridges, reason: label);
        expect(engine.status, 1, reason: label);
        expect(engine.undo(), isTrue, reason: label);
        expect(engine.status, 0, reason: label);
      }
    },
  );
}

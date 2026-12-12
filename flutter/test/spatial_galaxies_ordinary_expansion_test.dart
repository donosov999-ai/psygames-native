import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test('Galaxies keeps six original slots and wins each new deal', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
    );
    final index = engine.indexOf('Galaxies');
    final original = engine.presetsOf(index);
    final steps = resolveSteps(PuzzleModes.all['Galaxies']!, engine, index);
    final fixtures = (jsonDecode(
      File('test/fixtures/spatial_galaxies_ordinary.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    expect(original, hasLength(6));
    expect(steps, hasLength(20));
    expect(fixtures, hasLength(14));
    for (final (i, old) in original.indexed) {
      expect(steps[i].params, old.params);
      expect(steps[i].title, old.name);
      expect(steps[i].seed, isNull);
    }

    var previousWalls = 0;
    final initialFrames = <String>{};
    for (final (i, fixture) in fixtures.indexed) {
      final level = steps[original.length + i];
      final label = 'level ${original.length + i + 1}';
      expect(level.params, fixture['params'], reason: label);
      expect(level.seed, fixture['seed'], reason: label);
      expect(engine.start(index, level.params, level.seed!), isTrue);
      expect(engine.status, 0, reason: label);
      final frame = engine.draw();
      expect(initialFrames.add(frame.join('\n')), isTrue, reason: label);
      final start = engine.statePos;
      final walls = fixture['walls'] as List;
      final moves = walls.length;
      expect(moves, greaterThan(previousWalls), reason: label);
      previousWalls = moves;
      final tile = engine.size.w ~/ 17;
      for (final wall in walls) {
        final [x, y] = (wall as List).cast<int>();
        engine.tap(tile + x * tile ~/ 2, tile + y * tile ~/ 2);
      }
      expect(engine.statePos - start, moves, reason: label);
      expect(engine.status, 1, reason: label);
      expect(engine.undo(), isTrue, reason: label);
      expect(engine.status, 0, reason: label);
    }
  });
}

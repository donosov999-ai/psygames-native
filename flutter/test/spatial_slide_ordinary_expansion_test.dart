import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test('Slide preserves stock slots and extends the 8×6 progression', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
    );
    final index = engine.indexOf('Slide');
    final original = engine.presetsOf(index);
    final steps = resolveSteps(PuzzleModes.all['Slide']!, engine, index);
    final fixtures = (jsonDecode(
      File('test/fixtures/spatial_slide_ordinary.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    expect(original, hasLength(3));
    expect(steps, hasLength(20));
    expect(fixtures, hasLength(17));
    for (final (i, old) in original.indexed) {
      expect(steps[i].params, old.params);
      expect(steps[i].title, old.name);
      expect(steps[i].seed, isNull);
    }

    var previousMinimum = 0;
    final initialFrames = <String>{};
    for (final (i, fixture) in fixtures.indexed) {
      final level = steps[original.length + i];
      final label = 'level ${original.length + i + 1}';
      final drags = fixture['drags'] as List;
      expect(level.params, '8x6u', reason: label);
      expect(level.seed, fixture['seed'], reason: label);
      expect(drags.length, fixture['minimum_moves'], reason: label);
      expect(drags.length, greaterThan(previousMinimum), reason: label);
      previousMinimum = drags.length;
      expect(engine.start(index, level.params, level.seed!), isTrue);
      expect(engine.status, 0, reason: label);
      expect(
        initialFrames.add(engine.draw().join('\n')),
        isTrue,
        reason: label,
      );
      final tile = engine.size.w ~/ 9;
      for (final pair in drags) {
        final [source, target] = (pair as List).cast<int>();
        final x = (target % 8 + 1) * tile;
        final y = (target ~/ 8 + 1) * tile;
        engine.pointer((source % 8 + 1) * tile, (source ~/ 8 + 1) * tile, 0);
        engine.pointer(x, y, 1);
        engine.pointer(x, y, 2);
      }
      expect(engine.status, 1, reason: label);
      expect(engine.undo(), isTrue, reason: label);
      expect(engine.status, 0, reason: label);
    }
  });
}

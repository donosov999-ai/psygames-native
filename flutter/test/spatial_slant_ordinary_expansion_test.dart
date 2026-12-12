import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test('Slant keeps six original slots and wins each new deal', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
    );
    final index = engine.indexOf('Slant');
    final original = engine.presetsOf(index);
    final steps = resolveSteps(PuzzleModes.all['Slant']!, engine, index);
    final fixtures = (jsonDecode(
      File('test/fixtures/spatial_slant_ordinary.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    expect(original, hasLength(6));
    expect(steps, hasLength(20));
    expect(fixtures, hasLength(14));
    for (final (i, old) in original.indexed) {
      expect(steps[i].params, old.params);
      expect(steps[i].title, old.name);
      expect(steps[i].seed, isNull);
    }

    var previousDensity = 1.0;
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
      final width = fixture['width'] as int;
      final height = fixture['height'] as int;
      final diagonals = fixture['diagonals'] as String;
      final moves = width * height;
      expect(diagonals.length, moves, reason: label);
      final clueCount = PuzzleFrame.parse(frame).ops
          .whereType<OpText>()
          .map((clue) => (clue.x, clue.y))
          .toSet()
          .length;
      expect(clueCount, fixture['clues'], reason: label);
      final density = clueCount / ((width + 1) * (height + 1));
      expect(density, lessThan(previousDensity), reason: label);
      previousDensity = density;
      final tile = (engine.size.w - 1) ~/ (width + 2);
      for (var i = 0; i < diagonals.length; i++) {
        engine.tap(
          (i % width + 1) * tile + tile ~/ 2,
          (i ~/ width + 1) * tile + tile ~/ 2,
          right: diagonals[i] == '1',
        );
      }
      expect(engine.statePos - start, moves, reason: label);
      expect(engine.status, 1, reason: label);
      expect(engine.undo(), isTrue, reason: label);
      expect(engine.status, 0, reason: label);
    }
  });
}

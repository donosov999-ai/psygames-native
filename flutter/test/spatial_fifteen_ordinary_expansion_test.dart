import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test('Fifteen keeps its original slots and wins each new deal', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
    );
    final index = engine.indexOf('Fifteen');
    const original = [
      (name: '3×3, восемь плиток', params: '3x3'),
      (name: '4×4, пятнадцать', params: '4x4'),
      (name: '4×5, девятнадцать', params: '4x5'),
      (name: '5×5, двадцать четыре', params: '5x5'),
      (name: '6×6, тридцать пять', params: '6x6'),
    ];
    final steps = resolveSteps(PuzzleModes.all['Fifteen']!, engine, index);
    final fixtures = (jsonDecode(
      File('test/fixtures/spatial_fifteen_ordinary.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    expect(original, hasLength(5));
    expect(steps, hasLength(20));
    expect(fixtures, hasLength(20 - original.length));
    for (final (i, old) in original.indexed) {
      expect(steps[i].params, old.params);
      expect(steps[i].title, old.name);
      expect(steps[i].seed, isNull);
    }

    var previousDistance = 0;
    final initialFrames = <String>{};
    for (final (i, fixture) in fixtures.indexed) {
      final level = steps[original.length + i];
      final label = 'level ${original.length + i + 1}';
      final distance = fixture['distance'] as int;
      expect(distance, greaterThan(previousDistance), reason: label);
      previousDistance = distance;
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
      final taps = fixture['taps'] as List;
      final tile = engine.size.w ~/ 7;
      for (final cell in taps.cast<int>()) {
        engine.tap((cell % 6 + 1) * tile, (cell ~/ 6 + 1) * tile);
      }
      expect(engine.statePos - start, taps.length, reason: label);
      expect(engine.status, 1, reason: label);
      expect(engine.undo(), isTrue, reason: label);
      expect(engine.status, 0, reason: label);
    }
  });
}

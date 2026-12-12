import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test('Loopy keeps its original slots and wins each new deal', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PuzzleModes.load();
    final engine = TathamEngine.open(
      '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
    );
    final index = engine.indexOf('Loopy');
    const original = [
      ('7×7, лёгкая', '7x7t0de'),
      ('7×7, обычная', '7x7t0dn'),
      ('10×10, трудная', '10x10t0dh'),
      ('12×10, трудная', '12x10t0dh'),
      ('15×15, трудная', '15x15t0dh'),
    ];
    final steps = resolveSteps(PuzzleModes.all['Loopy']!, engine, index);
    final fixtures = (jsonDecode(
      File('test/fixtures/spatial_loopy_ordinary.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    expect(steps, hasLength(20));
    expect(fixtures, hasLength(20 - original.length));
    for (final (i, (name, params)) in original.indexed) {
      expect(steps[i].params, params);
      expect(steps[i].title, name);
      expect(steps[i].seed, isNull);
    }

    var previous = 0;
    final initialFrames = <String>{};
    for (final (i, fixture) in fixtures.indexed) {
      final level = steps[original.length + i];
      final label = 'level ${original.length + i + 1}';
      final taps = fixture['taps'] as List;
      expect(taps.length, greaterThan(previous), reason: label);
      previous = taps.length;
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
      for (final tap in taps) {
        final [x, y] = (tap as List).cast<int>();
        engine.tap(x, y);
      }
      expect(engine.statePos - start, taps.length, reason: label);
      expect(engine.status, 1, reason: label);
      expect(engine.undo(), isTrue, reason: label);
      expect(engine.status, 0, reason: label);
    }
  });
}

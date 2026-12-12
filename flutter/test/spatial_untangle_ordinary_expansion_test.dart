import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

int _side((int, int) a, (int, int) b, (int, int) c) =>
    (b.$1 - a.$1) * (c.$2 - a.$2) - (b.$2 - a.$2) * (c.$1 - a.$1);

int _crossings(List<String> frame) {
  final edges = PuzzleFrame.parse(frame).ops.whereType<OpLine>().toList();
  var crossings = 0;
  for (final (i, first) in edges.indexed) {
    final a = (first.x1, first.y1);
    final b = (first.x2, first.y2);
    for (var j = i + 1; j < edges.length; j++) {
      final second = edges[j];
      final c = (second.x1, second.y1);
      final d = (second.x2, second.y2);
      if (_side(a, b, c) * _side(a, b, d) < 0 &&
          _side(c, d, a) * _side(c, d, b) < 0) {
        crossings++;
      }
    }
  }
  return crossings;
}

void main() {
  test(
    'Untangle keeps its five preset indices and adds 15 measured levels',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Untangle');
      final original = engine.presetsOf(index);
      final steps = resolveSteps(PuzzleModes.all['Untangle']!, engine, index);
      final fixtures = (jsonDecode(
        File('test/fixtures/spatial_untangle_ordinary.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();

      expect(original, hasLength(5));
      expect(steps, hasLength(20));
      expect(fixtures, hasLength(15));
      for (final (i, old) in original.indexed) {
        expect(steps[i].params, old.params);
        expect(steps[i].title, old.name);
        expect(steps[i].seed, isNull);
      }

      var previous = 0;
      for (final (i, fixture) in fixtures.indexed) {
        final step = steps[original.length + i];
        final label = 'level ${original.length + i + 1}';
        expect(step.params, fixture['params'], reason: label);
        expect(step.seed, fixture['seed'], reason: label);
        expect(engine.start(index, step.params, step.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        final crossings = _crossings(engine.draw());
        expect(crossings, fixture['initial_crossings'], reason: label);
        expect(crossings, greaterThan(previous), reason: label);
        previous = crossings;
        for (final drag in fixture['drags'] as List) {
          final [x, y, targetX, targetY] = (drag as List).cast<int>();
          final before = engine.statePos;
          engine.pointer(x, y, 0);
          engine.pointer(targetX, targetY, 1);
          engine.pointer(targetX, targetY, 2);
          expect(engine.statePos, greaterThan(before), reason: label);
        }
        expect(engine.status, 1, reason: label);
        expect(_crossings(engine.draw()), 0, reason: label);
      }
    },
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

void main() {
  test(
    'Black Box accepts layouts inferred from the rays on all 15 new boards',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await PuzzleModes.load();
      final engine = TathamEngine.open(
        '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
      );
      final index = engine.indexOf('Black Box');
      final original = engine.presetsOf(index);
      final steps = resolveSteps(PuzzleModes.all['Black Box']!, engine, index);
      final fixtures = (jsonDecode(
        File('test/fixtures/spatial_blackbox_ordinary.json').readAsStringSync(),
      ) as List).cast<Map<String, dynamic>>();

      expect(original, hasLength(5));
      expect(steps, hasLength(20));
      expect(fixtures, hasLength(15));
      for (final (i, old) in original.indexed) {
        expect(steps[i].params, old.params);
        expect(steps[i].title, old.name);
        expect(steps[i].seed, isNull);
      }

      var previousBalls = 0;
      var previousNonstraight = 0;
      for (final (i, fixture) in fixtures.indexed) {
        final level = steps[original.length + i];
        final label = 'level ${original.length + i + 1}';
        expect(level.params, fixture['params'], reason: label);
        expect(level.seed, fixture['seed'], reason: label);
        expect(engine.start(index, level.params, level.seed!), isTrue);
        expect(engine.status, 0, reason: label);
        final tile = engine.size.w ~/ 13;
        (int, int) point(int x, int y) => ((x + 1) * tile, (y + 1) * tile);
        final balls = fixture['balls'] as List;
        expect(
          balls.length,
          greaterThanOrEqualTo(previousBalls),
          reason: label,
        );
        if (balls.length != previousBalls) previousNonstraight = 0;
        var nonstraight = 0;
        final seen = <(int, int)>{};
        for (final ray
            in (fixture['rays'] as List).cast<Map<String, dynamic>>()) {
          final [x, y] = (ray['port'] as List).cast<int>();
          final (px, py) = point(x, y);
          expect(seen.add((x, y)), isTrue, reason: label);
          engine.tap(px, py);
          final labels = {
            for (final text in PuzzleFrame.parse(
              engine.draw(),
            ).ops.whereType<OpText>())
              (text.x, text.y): text.text,
          };
          final reading = labels[(px, py)];
          if (ray['outcome'] case final List<dynamic> endpoint) {
            final [endX, endY] = endpoint.cast<int>();
            expect(seen.add((endX, endY)), isTrue, reason: label);
            expect(int.tryParse(reading ?? ''), isNotNull, reason: label);
            expect(labels[point(endX, endY)], reading, reason: label);
            final straight =
                (endX == x && (endY - y).abs() == 11) ||
                (endY == y && (endX - x).abs() == 11);
            if (!straight) nonstraight++;
          } else {
            expect(reading, ray['outcome'], reason: label);
            if (reading == 'R') nonstraight++;
          }
        }
        expect(seen, hasLength(40), reason: label);
        expect(nonstraight, fixture['nonstraight'], reason: label);
        expect(nonstraight, greaterThan(previousNonstraight), reason: label);
        previousBalls = balls.length;
        previousNonstraight = nonstraight;
        for (final ball in balls) {
          final [x, y] = (ball as List).cast<int>();
          final (px, py) = point(x, y);
          engine.tap(px, py);
        }
        final (confirmX, confirmY) = point(0, 0);
        engine.tap(confirmX, confirmY);
        expect(engine.status, 1, reason: label);
      }
    },
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_trail/plan.dart';

List<Map<String, Object?>> rows(String json) =>
    (jsonDecode(json)['steps'] as List).cast<Map<String, Object?>>();
void main() {
  test(
    'fixed opening, deterministic bytes, and a new stock level exactly once',
    () {
      final raw = File(trailAsset).readAsStringSync();
      final previous = rows(raw);
      // Keep the already shipped sequence even after adding new sources. A
      // clean generation interleaves all sources immediately and is not a
      // migration from the published trail.
      final shipped = rows(
        File('test/fixtures/search_counting_credit/counting.json')
            .readAsStringSync(),
      );
      expect(shipped, hasLength(89));
      expect(
        previous.take(shipped.length),
        shipped,
        reason: 'the published tasks must not move or change',
      );
      expect(
        previous.take(opening.length).map((r) => r['taskId']),
        opening.map((s) => s.taskId),
      );
      final migrated = rows(generateTrail(published: shipped));
      expect(migrated.take(shipped.length), shipped);
      expect(migrated, unorderedEquals(previous));
      expect(generateTrail(published: previous), raw);
      final fresh = generateTrail();
      expect(generateTrail(published: rows(fresh)), fresh);
      expect(rows(fresh), unorderedEquals(previous));
      final route = sources.keys.first;
      final stock = sources[route]!;
      final extra = Step(
        'added-level-test',
        route,
        stock.last.gameLevel + 1,
        'new-stock-rules',
      );
      final expanded = {
        ...sources,
        route: [...stock, extra],
      };
      final next = generateTrail(inventory: expanded, published: previous);
      expect(next, generateTrail(inventory: expanded, published: rows(next)));
      expect(rows(next), [...previous, extra.toJson()]);
    },
  );

  test('duplicates, deleted and changed published tasks, and foreign routes stop generation', () {
    final previous = rows(File(trailAsset).readAsStringSync());
    final route = sources.keys.first;
    final stock = sources[route]!;
    expect(
      () => generateTrail(
        inventory: {
          ...sources,
          route: [...stock, stock.first],
        },
      ),
      throwsStateError,
    );
    expect(
      () => generateTrail(
        inventory: {...sources, route: stock.skip(1).toList()},
        published: previous,
      ),
      throwsStateError,
    );
    final first = stock.first;
    final changed = Step(first.taskId, route, first.gameLevel, 'changed');
    expect(
      () => generateTrail(
        inventory: {
          ...sources,
          route: [changed, ...stock.skip(1)],
        },
        published: previous,
      ),
      throwsStateError,
    );
    expect(
      () => generateTrail(
        inventory: {...sources, '/games/mahjong?unknown=1': []},
      ),
      throwsFormatException,
    );
  });
}

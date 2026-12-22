import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart';

List<Map<String, Object?>> rows(String json) =>
    (jsonDecode(json)['steps'] as List).cast<Map<String, Object?>>();
void main() {
  test('runtime reads the bundled map and rejects changed seed or opening', () {
    final map = File(trailAsset).readAsStringSync();
    final published = rows(map);
    expect(readTrail(map).map((step) => step.toJson()), published);
    String changed(int at, String key, Object? value) => jsonEncode({
      'version': 1,
      'steps': [
        for (final (i, row) in published.indexed)
          if (i == at) {...row, key: value} else row,
      ],
    });
    expect(
      () => readTrail(changed(opening.length, 'seed', 'other')),
      throwsFormatException,
    );
    expect(() => readTrail(changed(0, 'rounds', 12)), throwsFormatException);
  });
  test(
    'fixed opening, deterministic bytes, and a new stock level exactly once',
    () {
      final previous = rows(File(trailAsset).readAsStringSync());
      expect(
        previous.take(opening.length).map((r) => r['taskId']),
        opening.map((s) => s.taskId),
      );
      expect(
        generateTrail(published: previous),
        File(trailAsset).readAsStringSync(),
      );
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

  test(
    'new guests append without moving published Search or Schulte tasks',
    () {
      final live = rows(File(trailAsset).readAsStringSync());
      final old = live.take(67).toList();
      expect(old.map((row) => row['route']).toSet(), {
        '/games/visual-search',
        '/games/find-differences',
        '/games/set-game',
      });
      final tables = sources['/games/schulte']!;
      expect(tables, hasLength(20));
      expect(
        live.skip(old.length).take(tables.length),
        tables.map((table) => table.toJson()),
      );
      final preTatham = live.take(225).toList();
      expect(
        preTatham.any(
          (row) => (row['route'] as String).startsWith('/games/puzzles?'),
        ),
        isFalse,
      );
      final withTatham = live.take(245).toList();
      expect(rows(generateTrail(published: withTatham)), live);
      expect(live, hasLength(311));
    },
  );

  test('duplicates, deleted and changed published tasks, and foreign routes stop generation', () {
    final previous = rows(generateTrail());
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

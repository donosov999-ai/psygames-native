import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart';

List<Map<String, Object?>> rows(String json) =>
    (jsonDecode(json)['steps'] as List).cast<Map<String, Object?>>();
void main() {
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
    'Schulte appends fixed tables without moving published Search tasks',
    () {
      final live = rows(File(trailAsset).readAsStringSync());
      final old = live
          .where((row) => row['route'] != '/games/schulte')
          .toList();
      expect(old, hasLength(67));
      expect(live.take(old.length), old);
      final tables = sources['/games/schulte']!;
      expect(tables, hasLength(20));
      expect(live.skip(old.length), tables.map((table) => table.toJson()));
      expect(rows(generateTrail(published: old)), live);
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

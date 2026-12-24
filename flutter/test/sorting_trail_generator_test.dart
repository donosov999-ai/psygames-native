import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/sync_sorting_trail.dart';
import '../tool/sync_trail_manifest.dart';

TrailRow read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as TrailRow;

void main() {
  final hubs = read('assets/hubs.json');
  final catalogs = {
    for (final file in sortingCatalogFiles) file: read('assets/levels/$file'),
  };
  final published = (read(sortingTrailAsset)['steps'] as List).cast<TrailRow>();

  Map<String, TrailRow> changeGoods(void Function(List<TrailRow>) change) {
    final source = catalogs['goods_sort_trail.json']!;
    final levels = [
      for (final level in (source['levels'] as List).cast<TrailRow>())
        {...level},
    ];
    change(levels);
    return {
      ...catalogs,
      'goods_sort_trail.json': {...source, 'levels': levels},
    };
  }

  test('shared generator reproduces the published 325 distinct sorting tasks', () {
    expect(sortingTrailRows(hubs, catalogs), published);
    final rows = sortingTrailRows(hubs, catalogs, published: published);
    expect(rows, hasLength(325));
    expect(rows.map((row) => row['taskId']).toSet(), hasLength(325));
    expect(
      '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': rows})}\n',
      File(sortingTrailAsset).readAsStringSync(),
    );
  });

  test(
    'one new goods board appends exactly once without moving other tasks',
    () {
      final expanded = changeGoods((rows) {
        rows.add({...rows.first, 'level': rows.length + 1});
      });
      final newLevel = (expanded['goods_sort_trail.json']!['levels'] as List).length;
      final results = sortingTrailRows(hubs, expanded, published: published);
      expect(results.take(published.length), published);
      expect(results.skip(published.length).map((row) => row['taskId']), [
        'goods-sort/$newLevel',
      ]);
      expect(sortingTrailRows(hubs, expanded, published: results), results);
    },
  );

  test('published board deletion, replacement or duplication fails closed', () {
    for (final (change, error) in <(void Function(List<TrailRow>), String)>[
      ((rows) => rows.add(rows.first), 'Duplicate taskId'),
      ((rows) => rows.removeLast(), 'Missing or duplicate pinned'),
      (
        (rows) =>
            rows.first['reference'] = (rows.first['reference'] as int) + 1,
        'Published trail task changed',
      ),
      ((rows) => rows.first.remove('cells'), 'Unsupported board parameters'),
    ]) {
      expect(
        () => sortingTrailRows(hubs, changeGoods(change), published: published),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains(error),
          ),
        ),
      );
    }
    final hubMap = (hubs['hubs'] as Map).cast<String, Object?>();
    final cards = (hubMap['/games/sorting-hub'] as List).cast<TrailRow>();
    final withoutGoods = {
      ...hubs,
      'hubs': {
        ...hubMap,
        '/games/sorting-hub': cards
            .where((c) => c['route'] != '/games/goods-sort')
            .toList(),
      },
    };
    expect(
      () => sortingTrailRows(withoutGoods, catalogs, published: published),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Unsupported route'),
        ),
      ),
    );
  });
}

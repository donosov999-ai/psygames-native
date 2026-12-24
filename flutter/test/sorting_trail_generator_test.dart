import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/l10n.dart';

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
    final source = catalogs['goods_sort.json']!;
    final levels = [
      for (final level in (source['levels'] as List).cast<TrailRow>())
        {...level},
    ];
    change(levels);
    return {
      ...catalogs,
      'goods_sort.json': {...source, 'levels': levels},
    };
  }

  test('shared generator reproduces the published 331 distinct sorting tasks', () {
    // Первые 325 шагов опубликованы с Лондоном на 25 уровней, их порядок закреплён.
    // Уровни 26–31 (24.12.2026) дописаны в конец: вставь их в чередование — и у
    // людей сдвинулись бы пройденные шаги.
    final london = catalogs['tower_london.json']!;
    final first = {
      ...catalogs,
      'tower_london.json': {...london, 'levels': (london['levels'] as List).take(25).toList()},
    };
    expect(sortingTrailRows(hubs, first), published.take(325));
    expect(published.skip(325).map((row) => row['taskId']), [
      for (var level = 26; level <= 31; level++) 'tower-london/$level',
    ]);
    final rows = sortingTrailRows(hubs, catalogs, published: published);
    expect(rows, hasLength(331));
    expect(rows.map((row) => row['taskId']).toSet(), hasLength(331));
    expect(
      '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'steps': rows})}\n',
      File(sortingTrailAsset).readAsStringSync(),
    );
  });

  test('новые шаги встают в конец всей тропы и не возвращают прошедшего дальше', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
    await PuzzleModes.load();
    final ids = [for (final step in await HubTrailKind.sorting.load()) step.id];
    expect(ids.take(325), published.take(325).map((row) => row['taskId']));
    // Места, опубликованные до 24.12.2026: первый и последний шаг второго списка.
    expect(ids[325], 'sorting-native/v1/nut-sort/1');
    expect(ids[589], 'sorting-native/v1/card-solitaire/20');
    expect(ids.skip(ids.length - 6), [for (var level = 26; level <= 31; level++) 'tower-london/$level']);

    final passed = {for (final id in ids.take(400)) id: 3};
    expect(AuthoredTrailProgress.firstUnfinished(ids, passed), 400);
  });

  test(
    'one new goods board appends exactly once without moving other tasks',
    () {
      final expanded = changeGoods((rows) {
        rows.add({...rows.first, 'level': rows.length + 1});
      });
      final newLevel = (expanded['goods_sort.json']!['levels'] as List).length;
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

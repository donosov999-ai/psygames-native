import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    // Все 590 мест, опубликованных до 24.12.2026: отпечаток снят с тропы, собранной
    // из main 2a3ad9556. Переставил любой шаг — отпечаток другой.
    expect(ids[325], 'sorting-native/v1/nut-sort/1');
    expect(ids[589], 'sorting-native/v1/card-solitaire/20');
    expect(
      sha256.convert(utf8.encode(ids.take(590).join('\n'))).toString(),
      '5d79c9c246b7697869013fa9f0341388a288a2a68859a384683d08dc1ef0211c',
    );
    final originalTail = [
      for (var level = 1; level <= 20; level++) 'sorting-native/v1/cake-place/$level',
      for (var level = 26; level <= 31; level++) 'tower-london/$level',
      for (var level = 1; level <= 10; level++) 'block-puzzles-v1-$level',
    ];
    final additions = [
      for (var level = 11; level <= 20; level++) 'block-puzzles-v2-$level',
      for (var level = 1; level <= 10; level++) 'block-puzzles-rotate-$level',
    ];
    expect(ids.skip(ids.length - originalTail.length - additions.length),
        [...originalTail, ...additions]);

    final passed = {for (final id in ids.take(400)) id: 3};
    expect(AuthoredTrailProgress.firstUnfinished(ids, passed), 400);
  });

  // Раздачи «Косынки» и лестница «Ханоя» сменились под прежними id (24.12.2026).
  // Запись — как её оставила прошлая версия: `id → звёзды`, без слова о доске.
  for (final (name, all) in [('вся прежняя тропа', true), ('только «Косынка» и «Ханой»', false)]) {
    testWidgets('пройденное до обновления остаётся пройденным: $name', (t) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      const kind = HubTrailKind.sorting;
      final ids = (await t.runAsync(() async {
        await PuzzleModes.load();
        return [for (final step in await kind.load()) step.id];
      }))!;
      final changed = [
        for (var level = 1; level <= 20; level++) 'sorting-native/v1/card-solitaire/$level',
        for (var level = 3; level <= 13; level++) 'sorting-native/v1/hanoi/$level',
      ];
      final passed = all ? ids.take(590).toList() : changed;
      expect(passed, containsAll(changed));
      await state.set(
        AuthoredTrailProgress.key(state.activeProfile, kind.host),
        jsonEncode({for (final id in passed) id: 2}),
      );
      final setup = find.byType(HubTrailSetup);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(home: kind.screen(state)));
        for (var i = 0; i < 200 && setup.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await t.pump();
        }
      });
      final map = t.widget<HubTrailSetup>(setup);
      final onMap = {
        for (final at in map.stars.keys) map.previewAt!(at)?.taskId ?? 'место $at': map.stars[at],
      };
      expect(map.stars, hasLength(passed.length));
      expect(onMap.keys, containsAll(changed));
      expect(map.stars.values.toSet(), {2});
      expect(map.current, all ? 591 : 1);
      await t.pumpWidget(const SizedBox());
    });
  }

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

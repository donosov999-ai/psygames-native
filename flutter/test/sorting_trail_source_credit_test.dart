import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_source_credit.dart';

const _version =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const _changedVersion =
    '1123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

Map<String, Object?> task(SortingTrailBank bank, int level) => {
  'taskId': '${bank.slug}/$level',
  'route': bank.route,
  'gameLevel': level,
  'params': bank.params,
  'boardSha256': _version,
};

Future<Map<String, Object?>> bankData(SortingTrailBank bank) async =>
    (jsonDecode(
      await rootBundle.loadString('assets/levels/${bank.asset}'),
    ) as Map).cast<String, Object?>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('five source modes bind to their exact authored native board', () async {
    for (final bank in SortingTrailBank.values) {
      final data = await bankData(bank);
      final step = SortingTrailSourceCredit.fromTask(task(bank, 1))!;
      final row = (data['levels'] as List).first;
      final stock = bank.stockRef(
        actualMode: bank.modeId,
        catalog: data,
        level: 1,
        fingerprint: (payload) {
          expect(
            payload,
            bank == SortingTrailBank.tower
                ? {'rounds': data['rounds'], 'row': row}
                : row,
          );
          return _version;
        },
      );
      expect(step.matchesVerifiedSource(stock), isTrue, reason: bank.slug);
      expect(step.matchesVerifiedSource(null), isFalse);
    }
  });

  test(
    'Goods wide, another shelf and an old version never map to Mix narrow',
    () async {
      const bank = SortingTrailBank.goods;
      final data = await bankData(bank);
      final raw = jsonEncode(data);
      final narrow = GoodsLevelSet.fromJsonString(raw, width: 390).byLevel(1);
      // Широкая сетка есть только у личной лестницы: доски тропы — узкие, отдельным файлом.
      final wide = GoodsLevelSet.fromJsonString(
        File('assets/levels/goods_sort.json').readAsStringSync(), width: 800).byLevel(1);
      expect(narrow.cells, isNot(equals(wide.cells)));
      final step = SortingTrailSourceCredit.fromTask(task(bank, 1))!;
      for (final mode in ['mix/wide', 'food/narrow', 'food/wide', 'mix']) {
        expect(
          bank.stockRef(
            actualMode: mode,
            catalog: data,
            level: 1,
            fingerprint: (_) => throw StateError('Unrelated board was hashed'),
          ),
          isNull,
        );
      }
      final otherVersion = bank.stockRef(
        actualMode: bank.modeId,
        catalog: data,
        level: 1,
        fingerprint: (_) => _changedVersion,
      );
      expect(step.matchesVerifiedSource(otherVersion), isFalse);
    },
  );

  test('enumeration supplies the shell with one task per stock row', () async {
    const bank = SortingTrailBank.water;
    final original = await bankData(bank);
    final rows = original['levels'] as List;
    final old = bank.authoredTasks(original, fingerprint: (_) => _version);
    final next = bank.authoredTasks({
      ...original,
      'levels': [
        ...rows,
        {...(rows.last as Map), 'level': rows.length + 1},
      ],
    }, fingerprint: (_) => _version);
    expect(next.take(old.length), old);
    expect(next.length, old.length + 1);
    expect(next.last['taskId'], 'water-sort/${rows.length + 1}');
  });

  test(
    'a different game, mode or a farther win credits no intervening task',
    () async {
      const water = SortingTrailBank.water;
      final data = await bankData(water);
      final twelve = water.stockRef(
        actualMode: water.modeId,
        catalog: data,
        level: 12,
        fingerprint: (_) => _version,
      );
      for (final bank in [water, SortingTrailBank.balls]) {
        for (final level in [5, 11, 12, 13]) {
          final step = SortingTrailSourceCredit.fromTask(task(bank, level))!;
          expect(
            step.matchesVerifiedSource(twelve),
            bank == water && level == 12,
          );
        }
      }
      expect(
        SortingTrailSourceCredit.fromTask({
          ...task(water, 12),
          'params': {'skin': 'balls'},
        }),
        isNull,
      );
      expect(
        SortingTrailSourceCredit.fromTask({
          ...task(water, 12),
          'taskId': 'water-sort/11',
        }),
        isNull,
      );
    },
  );
}

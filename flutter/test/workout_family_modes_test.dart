import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/solver.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Повтор игры в зарядке заменяется другим режимом её семьи
/// (`frontend/src/services/workoutRepeats.ts`). Режим обязан открываться сразу
/// партией и отдавать результат под именем, которого ждёт шаг зарядки.
void main() {
  setUpAll(() => L.load('ru'));
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    }),
  );
  tearDown(() {
    SessionReport.sink = null;
    GamePreset.clear();
  });

  Future<void> open(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final address = Uri.parse(route);
    final url = address
        .replace(
          queryParameters: {
            'wu': '1',
            'progress': '1',
            'auto': '1',
            ...address.queryParameters,
          },
        )
        .toString();
    final target = HybridApp.routeOf(url);
    expect(target, route);
    GamePreset.set(HybridApp.queryOf(url));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[target]!(state)),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump(const Duration(seconds: 1));
  }

  for (final mode in [
    'square',
    'all',
    'cross',
    'links',
    'linked-grid',
    'honeycomb',
  ]) {
    testWidgets('анаграммы · $mode: шаг зарядки открывает партию', (
      tester,
    ) async {
      await open(tester, '/games/anagrams?mode=$mode');
      expect(tester.takeException(), isNull);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const Key('game-start')), findsNothing);
      expect(find.text(L.t('diogenLoadError')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  for (final (route, type) in [
    ('/games/goods-sort-daily', 'goods_sort_daily'),
    ('/games/goods-sort-workshop', 'goods_sort_workshop'),
  ]) {
    testWidgets('$type: партия в зарядке отдаёт свой результат', (
      tester,
    ) async {
      // Как в приложении (`main.dart`): победа засчитывается сама, без кнопки.
      LevelResult.autoAdvance = true;
      addTearDown(() => LevelResult.autoAdvance = false);
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (body) async =>
          reports.add(jsonDecode(body) as Map<String, dynamic>);
      await open(tester, route);
      if (find.text(L.t('btn_got_it')).evaluate().isNotEmpty) {
        await tester.tap(find.text(L.t('btn_got_it')));
        await tester.pump(const Duration(seconds: 1));
      }
      final level = tester.widget<GoodsField>(find.byType(GoodsField)).level;
      final solution = solveStrict(GoodsPlay.start(level));
      expect(solution.solvable, isTrue);
      for (final move in solution.path) {
        final field = tester.widget<GoodsField>(find.byType(GoodsField));
        final top = field.board.cells[move.from].length - 1;
        await tester.tap(find.byKey(ValueKey('item-${move.from}-$top')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('niche-${move.to}')));
        // В выпускной сборке товар едет, и во время движения ход не принимается.
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        if (find.text(L.t('btn_got_it')).evaluate().isNotEmpty) {
          await tester.tap(find.text(L.t('btn_got_it')));
          await tester.pump(const Duration(seconds: 1));
        }
      }
      // Экран открыт в `runAsync`, и очередь его записей живёт в настоящем времени.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], type);
      expect(reports.single['details']?['won'] ?? true, isNot(false));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}

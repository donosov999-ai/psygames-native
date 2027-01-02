import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/challenges.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

/// ПРОБА РАЗВИЛКИ «СОРТИРОВКА» — и заодно ОБЩЕГО хаба, на котором она стоит.
///
/// Здесь проверяется то, ради чего хаб вообще существует: видно ли восемь игр
/// раздела, стоит ли рядом УРОВЕНЬ из общей памяти (то самое, за чем человек
/// возвращается), и возвращает ли нажатие маршрут наверх — открывать игру должна
/// оболочка, а не хаб.
Future<void> _boot(WidgetTester tester, SharedState state) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(MaterialApp(
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute(
          builder: (_) => SortingHubScreen(
            state: state,
            isNative: (r) => r == '/games/goods-sort',
          ),
        ),
      ),
    ));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(Card).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
}

void main() {
  setUp(() async {
    // Развилка берёт названия карточек из СЛОВАРЯ (ключи в assets/hubs.json),
    // а не из готовых строк: без него на экране были бы сами ключи.
    await L.load('ru');
    SharedPreferences.setMockInitialValues({
      // Уровни пишет веб-половина ТЕМИ ЖЕ ключами: psygames_<игра>_level_<профиль>.
      'psygames_goods_sort_level___shared__': '7',
      'psygames_hanoi_level___shared__': '12',
    });
  });

  testWidgets('развилка показывает игры раздела, включая Блок-пазлы', (tester) async {
    final state = await SharedState.open();
    await _boot(tester, state);
    expect(find.text('Сортировка'), findsWidgets, reason: 'заголовок развилки');
    expect(find.text('Выбери упражнение'), findsOneWidget);
    // ⚠️ Список ПРОКРУЧИВАЕТСЯ, и нижние карточки не построены, пока не
    // показаны: проверять их надо с прокруткой, иначе проба врёт про «нет».
    for (final (lead, name) in [
      ('/games/goods-sort', 'Сортировка'),
      ('/games/falling-blocks', 'Соединяй и убирай'),
      ('/games/block-puzzles', 'Блоки и фигуры'),
      ('/games/card-solitaire', 'Пасьянсы'),
      ('/games/hanoi', 'Башни'),
      ('/games/kids-sort', 'Для малышей'),
    ]) {
      await tester.scrollUntilVisible(hubCard(lead), 120, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: hubCard(lead), matching: find.text(name)), findsOneWidget,
          reason: 'карточка «$name»');
    }
  });

  testWidgets('🔴 НА КАРТОЧКЕ СТОИТ УРОВЕНЬ ИЗ ОБЩЕЙ ПАМЯТИ, а не единица', (tester) async {
    // Прогресс общий с веб-половиной: человек возвращается в развилку именно
    // чтобы увидеть, где остановился.
    final state = await SharedState.open();
    await _boot(tester, state);
    final goods = hubCard('/games/goods-sort');
    await tester.tap(goods);
    await tester.pumpAndSettle();
    expect(find.text('ур. 1'), findsWidgets, reason: 'у нетронутых игр — первый');
    expect(
      find.descendant(
        of: find.byKey(const Key('hub-mode-/games/goods-sort')),
        matching: find.text('ур. 7'),
      ),
      findsOneWidget,
      reason: 'уровень классики виден при выборе режима',
    );
    await tester.tap(find.byTooltip(L.t('back')).first);
    await tester.pumpAndSettle();
    final towers = hubCard('/games/hanoi');
    await tester.ensureVisible(towers);
    await tester.pumpAndSettle();
    await tester.tap(towers);
    await tester.pumpAndSettle();
    expect(find.text('ур. 12'), findsOneWidget, reason: 'и «Ханоя» — тоже из памяти');
  });

  testWidgets('🔴 нажатие ВОЗВРАЩАЕТ МАРШРУТ наверх, а не открывает игру само', (tester) async {
    /*
     * Так же, как это делает оболочка: она ОТКРЫВАЕТ хаб через push и ждёт
     * результат. Хаб не знает ни карты нативных экранов, ни веб-адресов — иначе
     * он стал бы второй оболочкой.
     */
    final state = await SharedState.open();
    Object? popped;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              popped = await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SortingHubScreen(state: state, isNative: (r) => true),
                ),
              );
            },
            child: const Text('открыть развилку'),
          ),
        ),
      ));
      await tester.pump();
      await tester.tap(find.text('открыть развилку'));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (find.byType(Card).evaluate().isNotEmpty) break;
      }
      /*
       * ⚠️ НАЖАТИЕ И ОЖИДАНИЕ — ВНУТРИ `runAsync`. Продолжение `await push(...)`
       * живёт в НАСТОЯЩЕМ асинхронном мире; выйди из `runAsync` раньше — и оно
       * не выполнится никогда, а проба скажет «хаб ничего не вернул».
       */
      // С 07.10 над карточками стоит поиск (решение Дениса 04.10, 99628ecf) — карточку довести до экрана.
      await tester.ensureVisible(hubCard('/games/nut-sort'));
      await tester.pumpAndSettle();
      await tester.tap(hubCard('/games/nut-sort'));
      await tester.pumpAndSettle();
      final gear = find.byKey(const Key('hub-mode-settings-/games/nut-sort'));
      await tester.ensureVisible(gear);
      await tester.pumpAndSettle();
      await tester.tap(gear);
      await tester.pumpAndSettle();
      expect(popped, isNull);
      await tester.tap(find.byKey(const Key('hub-mode-home-start')));
      for (var i = 0; i < 20 && popped == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(popped, isA<HubCardTap>());
    expect((popped! as HubCardTap).route, '/games/nut-sort');
  });

  testWidgets('all solo games open a home and retain their exact native launch route', (tester) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'kids',
      'psygames_goods_sort_level___shared__': '7',
      'psygames_goods_sort_set___shared__': 'mix',
      'psygames_hanoi_stars___shared__': '{"1":2}',
      'psygames_hanoi_level___shared__': '2',
      'psygames_kids_sort_input___shared__': 'drag',
    });
    final state = await SharedState.open();
    final nav = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final hubs = (jsonDecode(File('assets/hubs.json').readAsStringSync()) as Map)['hubs'] as Map;
    // These families own a direct mode home, verified by their own play probes.
    const rankedHomes = {'/games/card-layout', '/games/pentomino'};
    expect(
      {for (final card in hubs['/games/sorting-hub'] as List) (card as Map)['route']}
          .difference(SortingHubScreen.homeRoutes.toSet()),
      rankedHomes,
    );
    expect(HybridApp.native.keys, containsAll(rankedHomes));
    for (final route in SortingHubScreen.homeRoutes) {
      expect(HybridApp.native[HybridApp.routeOf(route)], isNotNull, reason: route);
      // Grouped entries have their own mode picker and native capture tests.
      if ([
        '/games/block-puzzles',
        '/games/card-solitaire',
        '/games/falling-blocks',
        '/games/number-chains',
        '/games/number-slide',
      ].contains(route)) {
        continue;
      }

      final result = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(builder: (_) => SortingHubScreen(state: state)),
      );
      await tester.runAsync(() async {
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 45));
          if (find.byKey(const Key('hub-search')).evaluate().isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await tester.pumpAndSettle();
      final tile = hubCard(route);
      if (tile.evaluate().isEmpty) {
        await tester.scrollUntilVisible(tile, 110, scrollable: find.byType(Scrollable).first);
      }
      await Scrollable.ensureVisible(tester.element(tile), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      if (route == '/games/goods-sort') {
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('hub-mode-/games/goods-sort-daily')), findsOneWidget);
        expect(find.byKey(const Key('hub-mode-/games/goods-sort-workshop')), findsOneWidget);
        final sample = find.byKey(const Key('hub-mode-field-/games/goods-sort'));
        for (var i = 0; i < 70 && sample.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 32));
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
        }
        expect(sample, findsOneWidget);
        expect(tester.getBottomLeft(find.byKey(const Key('hub-mode-preview'))).dy,
            lessThan(tester.getTopLeft(find.byKey(const Key('hub-mode-/games/goods-sort'))).dy));
        await tester.tap(find.byKey(const Key('hub-mode-play')));
      } else {
        await tester.pumpAndSettle();
        // В семье «Сортировка» 32 игры: дальняя строка появляется при прокрутке.
        await showHubMode(tester, route);
        final gear = find.byKey(Key('hub-mode-settings-$route'));
        await tester.ensureVisible(gear);
        await tester.pumpAndSettle();
        await tester.tap(gear);
      }
      final path = Uri.parse(route).path;
      final level = switch (path) {
        '/games/goods-sort' => 7,
        '/games/hanoi' => 2,
        _ => 1,
      };
      final preview = path == '/games/puzzles'
          ? find.byKey(const Key('puzzle-setup-board'))
          : find.byKey(ValueKey('hub-field-$path-$level'));
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && preview.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 32));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget, reason: route);

      final before = state.snapshot();
      if (route == '/games/hanoi') {
        final trail = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
        expect(trail.current, 2);
        expect(trail.stars, {1: 2});
        trail.onPick(1);
        await tester.pump();
      } else if (route == '/games/goods-sort') {
        final pets = find.byKey(const Key('hub-goods-set-pets'));
        expect(tester.widget<ChoiceChip>(pets).onSelected, isNull);
        await tester.tap(find.byKey(const Key('hub-goods-set-food')));
      } else if (route == '/games/kids-sort') {
        await tester.tap(find.byKey(const Key('hub-kids-tap')));
      }
      expect(state.snapshot(), before, reason: 'setup is still just a draft');

      await tester.tap(find.byKey(const Key('hub-mode-home-start')));
      await tester.pumpAndSettle();
      final launched = await result;
      expect(launched?.route, route);
      expect(launched?.groupedMode, isTrue);
      expect(launched?.launchParams, {
        'auto': '1',
        if (route == '/games/hanoi') 'menuReplayLevel': '1',
      });
    }
    expect(state.get('psygames_goods_sort_set___shared__'), 'food');
    expect(state.get('psygames_kids_sort_input___shared__'), 'tap');
    expect(state.get('psygames_hanoi_level___shared__'), '2');
  });

  testWidgets('daily home only offers today and an unfinished previous order', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await SharedState.open();
    final bank = await GoodsDailyBank.load();
    final now = DateTime.now();
    final previous = bank.onPreviousDay(now);
    if (previous == null) return;
    final progress = GoodsChallengeProgress(state);
    await progress.draft(previous).save({'moves': 2});
    await state.set('psygames_active_profile', 'kids');
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final launch = nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => SortingHubScreen(state: state)),
    );

    Future<void> tapKey(String name) async {
      final finder = find.byKey(Key(name));
      await tester.runAsync(() async {
        for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 32));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(finder.hitTestable());
      await tester.pumpAndSettle();
    }

    await tester.runAsync(() async {
      for (var i = 0; i < 40 && find.byKey(const Key('hub-search')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 32));
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    final goods = hubCard(goodsClassicRoute);
    if (goods.evaluate().isEmpty) {
      await tester.scrollUntilVisible(goods, 110, scrollable: find.byType(Scrollable).first);
    }
    await tapKey('hub-card-${hubCardOf(goodsClassicRoute)}');
    await tapKey('hub-mode-$goodsDailyRoute');
    await tapKey('hub-mode-play');
    expect(find.byType(LevelSetupTrail), findsNothing);
    expect(find.byKey(const Key('hub-mode-home-start')), findsOneWidget);
    await tapKey('goods-resume-yesterday');
    final result = await launch;
    expect(result?.route, goodsDailyRoute);
    expect(result?.launchParams['goodsDay'], previous.day!.toIso8601String().split('T').first);
    expect(progress.draft(previous).peek(), {'moves': 2});
  });

  testWidgets('значок «перенесено» стоит только у перенесённых', (tester) async {
    final state = await SharedState.open();
    await _boot(tester, state);
    expect(find.byIcon(Icons.bolt), findsOneWidget,
        reason: 'в пробе нативной объявлена ровно одна игра');
  });
}

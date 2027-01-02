import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_hub/screen.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

/// ПРОБЫ ДВУХ РАЗВИЛОК РАЗДЕЛА — «Поиск глазами» и «Счёт».
///
/// Развилка существует ради трёх вещей: показать ВЕСЬ состав раздела, показать
/// рядом УРОВЕНЬ из общей с вебом памяти и вернуть маршрут наверх — открывать
/// игру должна оболочка. Их и меряем.
Future<void> boot(WidgetTester tester, Widget hub) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(MaterialApp(home: hub));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(Card).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
}

Future<void> seeAll(WidgetTester tester, List<String> names) async {
  for (final name in names) {
    await tester.scrollUntilVisible(find.text(name), 120, scrollable: find.byType(Scrollable).first);
    expect(find.text(name), findsOneWidget, reason: 'карточка «$name»');
  }
}

void main() {
  // Подписи карточек приехали из общего словаря (main, 23.09): в данных лежат
  // КЛЮЧИ, а не текст, поэтому без загруженного словаря развилка покажет ключи.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      // Уровни пишет веб-половина ТЕМИ ЖЕ ключами: psygames_<игра>_level_<профиль>.
      'psygames_schulte_table_level_nzt48': '9',
      'psygames_counter_level_nzt48': '14',
    });
  });

  testWidgets('«Поиск глазами» показывает шесть карточек раздела', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SearchHubScreen(state: state, isNative: (r) => true));
    expect(find.text('Поиск глазами'), findsWidgets, reason: 'заголовок развилки');
    // ⚠️ Список ПРОКРУЧИВАЕТСЯ: нижние карточки не построены, пока не показаны, —
    // проверка без прокрутки врала бы про «нет такой карточки».
    await seeAll(tester, [
      'Шульте: внимание', 'Найди на поле', 'Пары и тройки',
      // Семья из одной игры показана самой игрой: «Трекер» ушёл в «Объём памяти» (02.01.2027).
      'Поиск на ходу', 'Морской бой', 'Головоломки',
    ]);
  });

  testWidgets('«Счёт» показывает четыре карточки, забег — среди 3D-забегов', (tester) async {
    final state = await SharedState.open();
    await boot(tester, CountingHubScreen(state: state, isNative: (r) => true));
    expect(find.text('Счёт'), findsWidgets, reason: 'заголовок развилки');
    await seeAll(tester, [
      'Считай быстро', 'Числа на поле', 'Загадки с числами', 'Сапёр',
    ]);
  });

  test('Быстрый счёт не дублируется отдельной карточкой в Счёте', () async {
    final catalog = jsonDecode(await rootBundle.loadString('assets/hubs.json')) as Map;
    final hubs = catalog['hubs'] as Map;
    final counting = (hubs['/games/counting-hub'] as List)
        .cast<Map>()
        .map((card) => card['route']);
    expect(counting, isNot(contains('/games/quick-count')));
  });

  testWidgets('🔴 на карточке стоит уровень ИЗ ОБЩЕЙ ПАМЯТИ, а не единица', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SearchHubScreen(state: state, isNative: (r) => true));
    await tester.scrollUntilVisible(find.text('Шульте: внимание'), 120, scrollable: find.byType(Scrollable).first);
    expect(find.text('ур. 9'), findsOneWidget, reason: 'уровень Шульте из общей памяти');

    await boot(tester, CountingHubScreen(state: state, isNative: (r) => true));
    // У набора несколько лестниц: уровень должен стоять рядом со своим режимом.
    await tester.scrollUntilVisible(hubCard('/games/counter'), 120, scrollable: find.byType(Scrollable).first);
    await tester.tap(hubCard('/games/counter'));
    await tester.pumpAndSettle();
    expect(find.text('ур. 1'), findsWidgets, reason: 'у нетронутых игр — первый');
    final speed = find.byKey(const Key('hub-mode-/games/counter'));
    expect(find.descendant(of: speed, matching: find.text('ур. 14')), findsOneWidget,
        reason: 'уровень режима «На скорость» из общей памяти');
  });

  testWidgets('🔴 нажатие ВОЗВРАЩАЕТ МАРШРУТ наверх, а не открывает игру само', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Половина карточек «Счёта» ведёт туда, куда переезд ещё не дошёл: развилка
    // не знает, что перенесено, и отдаёт маршрут оболочке — иначе она стала бы
    // второй оболочкой, а неперенесённая игра — тупиком.
    final state = await SharedState.open();
    Object? popped;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              popped = await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => CountingHubScreen(state: state, isNative: (r) => false),
              ));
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
      // ⚠️ Нажатие и ожидание — ВНУТРИ runAsync: продолжение await push живёт в
      // настоящем асинхронном мире, выйди раньше — и оно не выполнится никогда.
      const route = '/games/mobile-balance';
      await Scrollable.ensureVisible(tester.element(hubCard(route)), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(hubCard(route));
      await tester.pumpAndSettle();
      expect(popped, isNull, reason: 'открытие выбора режима не запускает игру');
      final mode = find.byKey(const Key('hub-mode-$route'));
      await tester.ensureVisible(mode);
      await tester.pumpAndSettle();
      await tester.tap(mode);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-mode-play')));
      for (var i = 0; i < 20 && popped == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(popped, isA<HubCardTap>());
    final tap = popped! as HubCardTap;
    expect(tap.groupedMode, isTrue);
    expect(tap.route, '/games/mobile-balance',
        reason: 'маршрут обязан уходить ЦЕЛИКОМ — срежь его, и карточки откроют не то');
  });
}

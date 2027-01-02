import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/span_hub/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

/// ПРОБА РАЗВИЛКИ «ОБЪЁМ ПАМЯТИ».
///
/// Развилка существует ради трёх вещей: показать ВЕСЬ состав раздела, показать
/// рядом УРОВЕНЬ из общей с вебом памяти и вернуть маршрут наверх — открывать игру
/// должна оболочка. Плюс шапка: та же, что у веб-развилки, а не общая заглушка.
Future<void> boot(WidgetTester tester, Widget hub) async {
  // 07.10.2026: карточек 6 → 8 (OSpan и «Мнемоника» приехали, задача 668bcc73) — на 390×844 список
  // прокручивается и строится лениво; проба «лишних карточек нет» считает построенные, поэтому экран выше.
  tester.view.physicalSize = const Size(780, 2600);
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

/// Карточка развилки по адресу: в ней ищем уровень, а не по всему экрану.
Finder card(String route) => hubCard(route);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      // Уровни пишут игры ТЕМИ ЖЕ ключами: psygames_<игра>_level_<профиль>.
      // n_back и listening_span пишет пока веб-половина, picture_pairs — натив.
      'psygames_n_back_level_nzt48': '3',
      'psygames_picture_pairs_level_nzt48': '12',
      'psygames_listening_span_level_nzt48': '7',
    });
  });
  tearDown(GamePreset.clear);

  const exercises = {
    '/games/digit-span': 'Запомни цифры',
    '/games/memory-matrix': 'Позиции',
    '/games/listening-span': 'Слуховой охват',
    '/games/reading-span': 'Reading Span: память',
    '/games/n-back': 'N-back: оперативная память',
    '/games/picture-pairs': 'Парные картинки',
    '/games/picture-order': 'Порядок картинок',
    '/games/card-order': 'Порядок карт',
    '/games/targets': 'Мишени: реакция',
    // 07.10.2026: переезды по решению Дениса 18.09 (задача 668bcc73): OSpan из «Счёта» и «Мнемоника: порядок» из «Мнемотехник».
    '/games/ospan': 'OSpan: счёт+память',
    '/games/mnemonics': 'Мнемоника: порядок',
  };

  testWidgets('catalogue scope and recency are respected inside the same hub', (tester) async {
    final state = await SharedState.open();
    await tester.runAsync(Profiles.load);
    await state.set('psygames_active_profile', 'free');
    await state.set('psygames_sessions', jsonEncode([
      {'profile_id': 'free', 'game_type': 'n_back', 'timestamp': '2026-12-03T08:00:00Z'},
      {'profile_id': 'free', 'game_type': 'picture_pairs', 'timestamp': '2026-12-04T08:00:00Z'},
    ]));
    GamePreset.set({'catalogOrder': 'recent', 'catalogProfile': '1'});
    await boot(tester, SpanHubScreen(state: state, isNative: (r) => true));
    // Порядок семей постоянный; семьи, где у каталога профиля нет ни одной игры, не видно.
    expect(card('/games/picture-pairs'), findsOneWidget);
    expect(card('/games/n-back'), findsOneWidget);
    expect(card('/games/digit-span'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('новые игры доступны в «Повтори ряд» через собственные входы', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SpanHubScreen(state: state, isNative: (r) => true));
    for (final name in ['Повтори ряд', 'Помни и решай', 'Парные картинки']) {
      expect(find.text(name), findsOneWidget, reason: 'карточка «$name»');
    }
    expect(
      find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('hub-card-')),
      findsNWidgets(3 + 2),
      reason: 'три семьи плюс карточки тропы и 3D-забегов',
    );
    for (final lead in {for (final route in exercises.keys) hubCardOf(route)}) {
      if (lead == '/games/picture-pairs') continue;
      await tester.tap(card(lead));
      await tester.pumpAndSettle();
      for (final MapEntry(key: route, value: name) in exercises.entries) {
        if (hubCardOf(route) != lead || route == '/games/memory-matrix') continue;
        final mode = find.byKey(Key('hub-mode-$route'));
        expect(find.descendant(of: mode, matching: find.text(name)), findsOneWidget, reason: name);
      }
      await tester.tap(find.byTooltip(L.t('back')).first);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('🔴 шапка раздела: заголовок и свой призыв, служебной сноски нет', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SpanHubScreen(state: state, isNative: (r) => true));
    expect(find.text('Объём памяти'), findsWidgets, reason: 'заголовок развилки');
    expect(find.text('Выбери модальность'), findsOneWidget, reason: 'призыв развилки, а не общий');
    // «Биомаркер max_span…» людям ничего не говорил, Денис убрал его по кадрам 02.01.2027.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.textContaining('max_span', skipOffstage: false), findsNothing);
  });

  testWidgets('🔴 на карточке — уровень ИЗ ОБЩЕЙ ПАМЯТИ, а не единица', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SpanHubScreen(state: state, isNative: (r) => true));
    for (final e in {
      '/games/n-back': 'ур. 3',
      '/games/picture-pairs': 'ур. 12',
      '/games/listening-span': 'ур. 7',
      '/games/digit-span': 'ур. 1',
    }.entries) {
      if (e.key == '/games/picture-pairs') {
        expect(find.descendant(of: card(e.key), matching: find.text(e.value)), findsOneWidget);
        continue;
      }
      await tester.tap(card(e.key));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(Key('hub-mode-${e.key}')), matching: find.text(e.value)), findsOneWidget,
          reason: '${e.key}: уровень из общей памяти');
      await tester.tap(find.byTooltip(L.t('back')).first);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('значки карточек — свои, а не общий пазл', (tester) async {
    final state = await SharedState.open();
    await boot(tester, SpanHubScreen(state: state, isNative: (r) => true));
    final puzzles = find.descendant(of: find.byType(ListTile), matching: find.byIcon(Icons.extension_outlined));
    expect(puzzles, findsNothing, reason: 'до 30.09.2026 у пяти карточек из шести стоял пазл');
  });

  testWidgets('🔴 нажатие ВОЗВРАЩАЕТ МАРШРУТ наверх, а не открывает игру само', (tester) async {
    // «Слуховой охват» ещё в вебе: развилка не знает, что перенесено, и отдаёт
    // маршрут оболочке — иначе она стала бы второй оболочкой.
    final state = await SharedState.open();
    Object? popped;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              popped = await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SpanHubScreen(state: state, isNative: (r) => false),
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
      final listening = card('/games/listening-span');
      await tester.scrollUntilVisible(listening, 120, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(listening.hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-mode-/games/listening-span')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hub-mode-play')));
      for (var i = 0; i < 20 && popped == null; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(popped, isA<HubCardTap>());
    expect((popped! as HubCardTap).route, '/games/listening-span');
  });

  testWidgets('Позиции: каждый режим сохранил шестерёнку, свой старт и быстрый запуск', (t) async {
    final state = await SharedState.open();
    final before = state.snapshot();
    final navKey = GlobalKey<NavigatorState>();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(navigatorKey: navKey, home: const Scaffold()));
    final nav = navKey.currentState!;
    const primary = '/games/memory-matrix';
    const modes = [primary, '/games/corsi', '/games/spatial-span'];
    const startKeys = ['mm-start', 'game-start', 'показать-ряд'];

    Future<void> tap(Finder control) async {
      await t.ensureVisible(control);
      await t.pumpAndSettle();
      expect(control.hitTestable(), findsOneWidget);
      await t.tap(control);
      await t.pumpAndSettle();
    }

    for (final (i, route) in modes.indexed) {
      for (final quick in [false, true]) {
        final chosen = nav.push<HubCardTap>(MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/span']!(state),
        ));
        await t.runAsync(() async {
          for (var tick = 0; tick < 40 && card(primary).evaluate().isEmpty; tick++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await t.pump(const Duration(milliseconds: 35));
          }
        });
        await t.pumpAndSettle();
        await tap(card(primary));
        expect(t.widget<HubModePicker>(find.byType(HubModePicker))
            .options.map((m) => m.route), containsAllInOrder(modes));
        for (final member in modes) {
          expect(find.byKey(Key('hub-mode-settings-$member')), findsOneWidget);
        }
        if (quick) {
          await tap(find.byKey(Key('hub-mode-$route')));
          await tap(find.byKey(const Key('hub-mode-play')));
        } else {
          await tap(find.byKey(Key('hub-mode-settings-$route')));
        }
        final choice = (await chosen)!;
        expect(choice.route, route);
        expect(choice.groupedMode, isTrue);
        expect(choice.resumeMode, quick ? route : hubCardOf(route));
        expect(choice.launchParams, quick ? {'auto': '1'} : isEmpty);

        GamePreset.set({...choice.launchParams, 'hubModePicked': '1', 'hubLevelSetup': '1'});
        LevelLadder.newScreen();
        nav.push<void>(MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)));
        // These modes animate a stimulus once they start, not while in setup.
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(find.byType(GameSetupPreview), quick ? findsNothing : findsOneWidget);
        expect(find.byKey(const Key('setup-level-trail')), quick ? findsNothing : findsOneWidget);
        expect(find.byKey(const Key('suite-switch-suite_positions')), findsNothing);
        if (!quick) {
          await tap(find.byKey(Key(startKeys[i])));
          expect(find.byType(GameSetupPreview), findsNothing);
        }
        nav.pop();
        await t.pumpAndSettle();
        GamePreset.clear();
      }
    }
    expect(state.snapshot(), before, reason: 'setup and short launches do not mutate progress');
  });
}

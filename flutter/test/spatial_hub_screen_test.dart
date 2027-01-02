import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_hub/families.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/world_loops/families.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart' show HubCardTap, HubModeResume;
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/sudoku_hub.dart';

/// РАЗВИЛКА ВЕДЁТ ТУДА, КУДА НАПИСАНО — И ТУДА, ЧЕГО ЕЩЁ НЕТ НАТИВНО.
///
/// 🔴 Половина карточек ведёт в игры, которые ещё в вебе. Проба нажимает КАЖДУЮ и проверяет, что
/// маршрут ушёл хосту целиком, вместе с `?mode=`: срежь запрос — и «Клоцки» с «Сокобаном»
/// откроют одну и ту же игру, а никакая проверка маршрутов этого не заметит (адрес-то один).
void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_mental_rotation_level_nzt48': '7',
      'psygames_spatial_lab_net_level_nzt48': '3',
    });
    state = await SharedState.open();
    await L.load('ru');
  });

  Future<List<String>> boot(WidgetTester tester, {bool withReceiver = true}) async {
    final opened = <String>[];
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: SpatialHubScreen(
            state: state,
            onOpen: withReceiver ? opened.add : null,
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (find.byType(Card).evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();
    return opened;
  }

  /// Раздел → семья → игра → «Начать», а где нужно — ещё и её настройка.
  Future<void> openFromHub(WidgetTester tester, String route) async {
    final card = hubCard(route);
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    if (find.byType(HubModePicker).evaluate().isEmpty) return;
    await showHubMode(tester, route);
    final requested = find.byKey(ValueKey('hub-mode-$route'));
    await Scrollable.ensureVisible(tester.element(requested), alignment: .45);
    await tester.pumpAndSettle();
    expect(requested.hitTestable(), findsOneWidget);
    await tester.tap(requested.hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hub-mode-play')));
    await tester.pumpAndSettle();
    final group = spatialModeGroups
        .where((group) => group.routes.contains(route))
        .firstOrNull;
    if (group == null ||
        !group.opensSetupOnPlay(route) ||
        group.setupLevelLimits.isNotEmpty) {
      return;
    }
    final start = find.byKey(const Key('hub-mode-home-start'));
    expect(start, findsOneWidget, reason: route);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
  }

  testWidgets('🔴 состав развилки — тот же и в том же порядке, что в вебе', (tester) async {
    await boot(tester);
    expect(find.text('Пространство'), findsWidgets);
    expect(spatialHubCards.map((c) => c.route).toList(), [
      '/games/mental-rotation',
      '/games/spatial-lab?mode=twiddle',
      '/games/spatial-lab?mode=net',
      '/games/puzzles?mode=Slide',
      '/games/puzzles?mode=Sokoban',
      '/games/dots-connect',
      '/games/one-line',
      '/games/trail-making',
      '/games/navigator',
    ]);
    expect(find.text('Ментальная ротация'), findsOneWidget);
    expect(find.byKey(const Key('hub-grid-3')), findsOneWidget);
  });

  testWidgets('🔴 каждая карточка уходит хосту своим маршрутом целиком', (tester) async {
    final opened = await boot(tester);
    for (final card in spatialHubCards) {
      await openFromHub(tester, card.route);
    }
    for (final game in spatialDiogenGames) {
      expect(HybridApp.native.containsKey(HybridApp.routeOf(game.route)), isTrue);
      await openFromHub(tester, game.route);
    }
    expect(opened, [...spatialHubCards.map((c) => c.route), ...spatialDiogenGames.map((c) => c.route)],
        reason: 'маршрут уходит как написан — с запросом режима');
  });

  testWidgets('🔴 уровень на карточке берётся из ОБЩЕЙ памяти, а не заводится заново',
      (tester) async {
    await boot(tester);
    const rotation = '/games/mental-rotation';
    final rotationCard = hubCard(rotation);
    await Scrollable.ensureVisible(tester.element(rotationCard), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(rotationCard.hitTestable());
    await tester.pumpAndSettle();
    await showHubMode(tester, rotation);
    final rotationRow = find.byKey(const Key('hub-mode-$rotation'));
    expect(
      find.descendant(of: rotationRow, matching: find.text('ур. 7')),
      findsOneWidget,
      reason: 'в семье уровень «Ротации» по-прежнему из ключа веб-стороны',
    );
    final shapes = find.byKey(const Key('hub-mode-/games/spatial-shape-pairs'));
    await showHubMode(tester, '/games/spatial-shape-pairs');
    expect(find.descendant(of: shapes, matching: find.text('ур. 1')), findsOneWidget);
    final back = find.byKey(const Key('game-back')).hitTestable();
    expect(back, findsOneWidget);
    await tester.tap(back);
    await tester.pumpAndSettle();
    final pipes = hubCard('/games/spatial-lab?mode=net');
    await Scrollable.ensureVisible(tester.element(pipes), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(pipes.hitTestable());
    await tester.pumpAndSettle();
    await showHubMode(tester, '/games/spatial-lab?mode=net');
    final network = find.byKey(const Key('hub-mode-/games/spatial-lab?mode=net'));
    expect(find.descendant(of: network, matching: find.text('ур. 3')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('hub-mode-/games/puzzles?mode=Net')),
        matching: find.text('ур. 1')), findsOneWidget);
  });

  testWidgets('all grouped modes still open their original routes', (tester) async {
    final opened = await boot(tester);
    final before = state.snapshot();
    expect(find.byWidgetPredicate((w) =>
        w is InkWell && w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith('hub-card-')),
        findsNWidgets(spatialFamilies.length + 2));
    final expected = <String>[];
    for (final group in spatialModeGroups) {
      for (final route in group.routes) {
        // A source group can feed more than one user-facing family.
        final card = hubCard(route);
        expect(HybridApp.native.containsKey(HybridApp.routeOf(route)), isTrue,
            reason: 'the picker must hand off a real Flutter route: $route');
        await Scrollable.ensureVisible(tester.element(card), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        final mode = find.byKey(Key('hub-mode-$route'));
        await showHubMode(tester, route);
        expect(mode, findsOneWidget, reason: 'mode row must be reachable: $route');
        if (route == '/games/spatial-fewest-cuts') {
          expect(find.text('Разрежь на части'), findsOneWidget, reason: 'family header');
          expect(
            find.descendant(of: mode, matching: find.text('Равные части')),
            findsOneWidget,
            reason: 'the mode keeps the name shown in the game',
          );
        }
        await Scrollable.ensureVisible(tester.element(mode), alignment: .5);
        await tester.pumpAndSettle();
        final gear = find.byKey(Key('hub-mode-settings-$route'));
        final showGear = group.showSetupShortcut || !group.opensSetupOnPlay(route);
        expect(gear, findsOneWidget);
        if (showGear && (group.setupLevelLimits.containsKey(route) ||
            !group.nativeHomeRoutes.contains(route))) {
          await tester.tap(gear);
          await tester.pumpAndSettle();
          final preview = route.startsWith('/games/dots-connect')
              ? 'hub-field-/games/dots-connect-1'
              : 'hub-mode-home-preview';
          if (!route.startsWith('/games/puzzles') || group.setupLevelLimits.isEmpty) {
            expect(find.byKey(Key(preview)), findsOneWidget, reason: route);
          }
          expect(find.byKey(const Key('hub-mode-home-start')), findsOneWidget);
          expect(opened, expected, reason: 'setup alone must not open the game');
          Navigator.of(tester.element(find.byKey(const Key('hub-mode-home-start')))).pop();
          await tester.pumpAndSettle();
        }
        await tester.tap(mode.hitTestable());
        await tester.pumpAndSettle();
        expect(opened, expected, reason: 'selection alone must not open the game');
        if (group.setupLevelLimits.containsKey(route)) {
          final scroll = find.descendant(
            of: find.byKey(const Key('hub-family-setup-scroll')),
            matching: find.byType(Scrollable),
          ).first;
          tester.state<ScrollableState>(scroll).position.jumpTo(0);
          await tester.pumpAndSettle();
          final picker = tester.widget<GameModeList>(find.byType(GameModeList));
          final selected = picker.options.singleWhere((mode) => mode.route == route);
          expect(picker.selectedRoute, route);
          expect(
            tester.widget<Text>(find.byKey(const Key('hub-mode-active-label'))).data,
            selected.name,
          );
          expect(find.byKey(Key('hub-family-trail-$route')), findsOneWidget);
          expect(find.byKey(const Key('game-start-face')).hitTestable(), findsOneWidget);
        }
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
        if (group.opensSetupOnPlay(route) && group.setupLevelLimits.isEmpty) {
          expect(find.byKey(const Key('hub-field-/games/dots-connect-1')), findsOneWidget);
          expect(opened, expected, reason: 'setup alone must not open the game');
          final start = find.byKey(const Key('hub-mode-home-start'));
          await tester.ensureVisible(start);
          await tester.tap(start);
          await tester.pumpAndSettle();
        }
        expected.add(route);
        expect(opened, expected);
      }
    }
    expect(opened.toSet().length, spatialModeGroups.expand((group) => group.routes).length);
    expect(state.snapshot(), before, reason: 'choosing modes must not rewrite saves');
  });

  testWidgets('one cube card shows three neighbors with independent saves and icons', (tester) async {
    const classic = '/games/puzzles?mode=Cube';
    const dots = '/games/cube-marked-route';
    const numbers = '/games/cube-face-route';
    await state.set('psygames_puzzles_cube_level___shared__', '2');
    await state.set('psygames_cube_marked_route_level___shared__', '4');
    await state.set('psygames_cube_face_route_level___shared__', '7');
    final before = state.snapshot();
    final opened = await boot(tester);
    final card = hubCard(classic);
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('hub-card-$classic')), findsNothing);
    expect(find.byKey(const ValueKey('hub-card-$dots')), findsNothing);
    expect(find.byKey(const ValueKey('hub-card-$numbers')), findsNothing);
    await Scrollable.ensureVisible(tester.element(card), alignment: .45);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    final options = [
      for (final mode in tester.widget<GameModeList>(find.byType(GameModeList)).options)
        if ({classic, dots, numbers}.contains(mode.route)) mode,
    ];
    await showHubMode(tester, classic);
    expect(options.map((o) => o.route), [classic, dots, numbers]);
    expect(options.map((o) => o.name), ['Куб по полю', 'Путь кубика', 'Путь кубика II']);
    expect(options.map((o) => o.level), [2, 4, 7]);
    expect(options.map((o) => o.levelKey), ['puzzles_cube', 'cube_marked_route', 'cube_face_route']);
    final artwork = options.map((o) => o.art).whereType<String>().toSet();
    expect(artwork, hasLength(3));
    expect(artwork.every((path) => File(path).existsSync()), isTrue);
    for (final mode in options) {
      final row = find.byKey(Key('hub-mode-${mode.route}'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row.hitTestable());
      await tester.pumpAndSettle();
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('hub-family-setup-scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      final label = tester.widget<Text>(
        find.byKey(const Key('hub-mode-active-label')),
      );
      final trail = tester.widget<LevelSetupTrail>(
        find.byKey(Key('hub-family-trail-${mode.route}')),
      );
      expect(label.data, mode.name);
      expect(trail.current, mode.level);
      expect(find.byKey(Key('hub-mode-field-${mode.route}')), findsOneWidget);
      expect(find.byKey(const Key('game-start-face')).hitTestable(), findsOneWidget);
    }
    expect(opened, isEmpty);
    expect(state.snapshot(), before);
  });

  testWidgets('one snake family has nine original names, separate from Loops', (tester) async {
    const loopCard = '/games/puzzles?mode=Loopy';
    const names = [
      'Скрытая змея',
      'Полосатая змея',
      'Змеи простых чисел',
      'Змеи на параллелепипеде',
      'Замкнутая змея',
      'Замкнутый маршрут',
      'Один цвет',
      'Несколько цветов',
      'Соедини точки',
    ];
    final opened = await boot(tester);
    final card = hubCard(loopCard);
    await Scrollable.ensureVisible(tester.element(card), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(card.hitTestable());
    await tester.pumpAndSettle();
    // Обе лежат в «Линиях и петлях», каждая своим разделом.
    List<HubModeOption> options(String route) {
      final list = tester.widget<GameModeList>(find.byType(GameModeList));
      final section = list.sections.singleWhere((s) => s.routes.contains(route));
      return [
        for (final mode in list.options)
          if (section.routes.contains(mode.route)) mode,
      ];
    }

    final snakes = options(spatialSnakeFamilyRoute);
    // Чемпионатные режимы стоят после девяти прежних и их не двигают.
    expect(snakes.take(9).map((mode) => mode.name), names);
    expect(snakes.map((mode) => mode.route), [
      ...spatialSnakeFamilyOrder,
      for (final mode in worldLineFamily) mode.route,
    ]);
    expect(snakes.map((mode) => mode.levelKey).toSet(), hasLength(9 + worldLineFamily.length));
    expect(snakes.every((mode) => mode.levelKey != null), isTrue);
    final loops = options(loopCard);
    expect(loops, hasLength(9 + worldLoopFamily.length));
    expect(loops.map((mode) => mode.route).toSet().intersection(spatialSnakeFamilyOrder.toSet()), isEmpty);
    expect(opened, isEmpty);
  });

  test('snake family keeps individual game ids and titles in the trail roster', () async {
    final roster = await HubTrailRoster.forHub(
      state: state,
      hubRoute: '/games/spatial-hub',
      trailRoute: '/games/spatial-trail',
      additional: spatialDiogenGames,
      modeGroups: spatialModeGroups,
    );
    for (final route in spatialSnakeFamilyOrder) {
      expect(roster.gameOf(route), route);
      expect(roster.labelOf(route), isNot(anyOf(isNull, 'Змеи и линии')));
    }
    expect(roster.labelOf(spatialSnakeFamilyRoute), 'Соедини точки');
  });

  testWidgets('family level maps and selected launch levels stay independent', (tester) async {
    const hidden = '/games/spatial-hidden-snake';
    const multi = '/games/dots-connect?mode=multi-fill';
    final store = SharedLevelStore(state);
    await store.writeInt('spatial_hidden_snake.level', 3);
    await store.writeInt('spatial_hidden_snake.best', 4);
    await store.writeStars('spatial_hidden_snake', {1: 3});
    final before = state.snapshot();
    tester.view.physicalSize = const Size(312, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final launch = nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => SpatialHubScreen(state: state)),
    );
    final card = hubCard(spatialSnakeFamilyRoute);
    await tester.runAsync(() async {
      for (var i = 0; i < 40 && card.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card.hitTestable());
    await tester.pumpAndSettle();

    Future<void> select(String route) async {
      final row = find.byKey(ValueKey('hub-mode-$route'));
      await showHubMode(tester, route);
      await Scrollable.ensureVisible(tester.element(row), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(row.hitTestable());
      await tester.pumpAndSettle();
      final scroll = find.descendant(
        of: find.byKey(const Key('hub-family-setup-scroll')),
        matching: find.byType(Scrollable),
      ).first;
      tester.state<ScrollableState>(scroll).position.jumpTo(0);
      await tester.pumpAndSettle();
    }

    LevelSetupTrail map(String route) => tester.widget(
      find.byKey(ValueKey('hub-family-trail-$route')),
    );
    await select(hidden);
    expect(map(hidden).current, 3);
    expect(map(hidden).best, 4);
    expect(map(hidden).stars, {1: 3});
    await tester.tap(find.byKey(const Key('level-node-2')).hitTestable());
    await tester.pumpAndSettle();
    expect(map(hidden).current, 2);
    await select(multi);
    expect(map(multi).current, 1);
    expect(map(multi).stars, isEmpty);
    await select(hidden);
    expect(map(hidden).current, 2);
    expect(state.snapshot(), before);
    await tester.tap(find.byKey(const Key('hub-mode-play')).hitTestable());
    await tester.pumpAndSettle();
    final result = await launch;
    expect(result?.route, hidden);
    expect(result?.launchParams, containsPair('auto', '1'));
    expect(result?.launchParams, containsPair('menuReplayLevel', '2'));
    expect(state.snapshot(), before);
  });

  testWidgets('native gear opens its own mode and restores a checked Tatham mode', (tester) async {
    tester.view.physicalSize = const Size(430, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final launch = nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => SpatialHubScreen(state: state)),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (find.byKey(const Key('hub-search')).evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    await tester.pumpAndSettle();
    const net = '/games/spatial-lab?mode=net';
    const shift = '/games/spatial-lab?mode=netslide';
    const checked = '/games/puzzles?mode=Net';
    final pipes = hubCard(net);
    await Scrollable.ensureVisible(tester.element(pipes), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(pipes.hitTestable());
    await tester.pumpAndSettle();
    Future<void> press(String key) async {
      final target = find.byKey(Key(key));
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await showHubMode(tester, checked);
    await press('hub-mode-$checked');
    await press('hub-mode-settings-$shift');
    await tester.pumpAndSettle();
    final result = await launch;
    expect(result?.route, shift);
    expect(result?.groupedMode, isTrue);
    expect(result?.launchParams, isEmpty);
    expect(result?.resumeMode, checked);
    expect(state.get('psygames_spatial_lab_net_level_nzt48'), '3');
    final reopened = nav.currentState!.push<HubCardTap>(MaterialPageRoute(
      builder: (_) => HubModeResume(
        route: result!.resumeMode!,
        child: SpatialHubScreen(state: state),
      ),
    ));
    await tester.runAsync(() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (find.byKey(const Key('hub-mode-$checked')).evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(find.byKey(const Key('hub-mode-$checked'))).selected, isTrue);
    await tester.tap(find.byTooltip(L.t('back')).first);
    await tester.pumpAndSettle();
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await reopened, isNull);
  });

  testWidgets('search finds a grouped mode and preselects its original route', (tester) async {
    final opened = await boot(tester);
    await tester.enterText(find.byKey(const Key('hub-search')), 'Пятнашки');
    await tester.pumpAndSettle();
    final numbers = find.byKey(const Key('hub-card-/games/spatial-lab?mode=twiddle'));
    expect(numbers, findsOneWidget);
    expect(find.byKey(const Key('hub-card-/games/puzzles?mode=Fifteen')), findsNothing);
    await tester.ensureVisible(numbers);
    await tester.tap(numbers);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hub-mode-play')));
    await tester.pumpAndSettle();
    expect(opened, ['/games/puzzles?mode=Fifteen']);
  });

  testWidgets('🔴 без хоста нажатие не роняет экран', (tester) async {
    HybridApp.open = null;
    await boot(tester, withReceiver: false);
    final card = hubCard('/games/navigator');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('🔴 у каждой карточки — иллюстрация первой игры семьи из общей карты', (tester) async {
    final hubArt = (jsonDecode(File('assets/hub_art/index.json').readAsStringSync())
        as Map<String, dynamic>)['byRoute'] as Map<String, dynamic>;
    await boot(tester);
    for (final route in [for (final f in spatialFamilies) f.routes.first]) {
      // У «Равных частей» обложка нарисована под самой карточкой, а не в карте адресов.
      if (!hubArt.containsKey(route)) continue;
      final row = find.byKey(Key('hub-card-$route'));
      await tester.ensureVisible(row);
      await tester.pump();
      final icon = find.descendant(of: row, matching: find.byKey(ValueKey('hub-icon-$route')));
      expect(icon, findsOneWidget, reason: '$route: карточка без иллюстрации');
      final image = tester.widget<Image>(find.descendant(of: icon, matching: find.byType(Image)));
      final artwork = (hubArt[route] as Map<String, dynamic>)['light'] as String;
      expect((image.image as AssetImage).assetName, artwork,
          reason: '$route: иллюстрация чужой игры');
      expect(File(artwork).existsSync(), isTrue,
          reason: '$route: файла иллюстрации нет — экран показал бы запасной значок');
    }
  });

  testWidgets('нет карт иллюстраций и иконок — карточки с прежним значком, не пустое место', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (msg) async {
      final key = Uri.decodeFull(utf8.decode(msg!.buffer.asUint8List(msg.offsetInBytes, msg.lengthInBytes)));
      if (key == 'assets/game_icons/index.json' || key == 'assets/hub_art/index.json') {
        return ByteData.sublistView(utf8.encode('{}'));
      }
      final f = File(key);
      return f.existsSync() ? ByteData.sublistView(f.readAsBytesSync()) : null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    await boot(tester);
    final row = find.byKey(const Key('hub-card-/games/mental-rotation'));
    expect(find.descendant(of: row, matching: find.byType(Icon)), findsWidgets);
    expect(find.descendant(of: row, matching: find.byType(Image)), findsNothing);
  });
}

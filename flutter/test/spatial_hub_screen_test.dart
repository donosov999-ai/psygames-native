import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart' show HubCardTap, HubModeResume;
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      await tester.ensureVisible(find.byKey(Key('hub-card-${card.route}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('hub-card-${card.route}')));
      await tester.pumpAndSettle();
      if (spatialModeGroups.any((group) => group.routes.first == card.route)) {
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
      }
    }
    for (final game in spatialDiogenGames) {
      expect(HybridApp.native.containsKey(HybridApp.routeOf(game.route)), isTrue);
      final card = find.byKey(Key('hub-card-${game.route}'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      if (spatialModeGroups.any((group) => group.routes.first == game.route)) {
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
      }
    }
    expect(opened, [...spatialHubCards.map((c) => c.route), ...spatialDiogenGames.map((c) => c.route)],
        reason: 'маршрут уходит как написан — с запросом режима');
  });

  testWidgets('🔴 уровень на карточке берётся из ОБЩЕЙ памяти, а не заводится заново',
      (tester) async {
    await boot(tester);
    expect(find.text('ур. 7'), findsOneWidget, reason: 'уровень «Ротации» из ключа веб-стороны');
    expect(find.text('ур. 1'), findsWidgets);
    final pipes = find.byKey(const Key('hub-card-/games/spatial-lab?mode=net'));
    await Scrollable.ensureVisible(tester.element(pipes), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(pipes.hitTestable());
    await tester.pumpAndSettle();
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
        findsNWidgets(22 + spatialDiogenGames.length));
    final expected = <String>[];
    for (final group in spatialModeGroups) {
      final card = find.byKey(Key('hub-card-${group.routes.first}'));
      for (final route in group.routes) {
        expect(HybridApp.native.containsKey(HybridApp.routeOf(route)), isTrue,
            reason: 'the picker must hand off a real Flutter route: $route');
        await Scrollable.ensureVisible(tester.element(card), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        final mode = find.byKey(Key('hub-mode-$route'));
        await Scrollable.ensureVisible(tester.element(mode), alignment: .5);
        await tester.pumpAndSettle();
        final gear = find.byKey(Key('hub-mode-settings-$route'));
        expect(gear, findsOneWidget);
        if (!group.nativeHomeRoutes.contains(route)) {
          await tester.tap(gear);
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('hub-mode-home-preview')), findsOneWidget);
          expect(find.byKey(const Key('hub-mode-home-start')), findsOneWidget);
          expect(opened, expected, reason: 'setup alone must not open the game');
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        await tester.tap(mode.hitTestable());
        await tester.pumpAndSettle();
        expect(opened, expected, reason: 'selection alone must not open the game');
        await tester.tap(find.byKey(const Key('hub-mode-play')));
        await tester.pumpAndSettle();
        expected.add(route);
        expect(opened, expected);
      }
    }
    expect(opened.toSet().length, spatialModeGroups.expand((group) => group.routes).length);
    expect(state.snapshot(), before, reason: 'choosing modes must not rewrite saves');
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
    final pipes = find.byKey(const Key('hub-card-$net'));
    await Scrollable.ensureVisible(tester.element(pipes), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(pipes.hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hub-mode-$checked')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hub-mode-settings-$shift')));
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
    await tester.tap(find.byKey(const Key('hub-mode-back')));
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
    final card = find.byKey(const Key('hub-card-/games/navigator'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('🔴 у каждой из девяти карточек — иллюстрация игры из общей карты', (tester) async {
    final hubArt = (jsonDecode(File('assets/hub_art/index.json').readAsStringSync())
        as Map<String, dynamic>)['byRoute'] as Map<String, dynamic>;
    await boot(tester);
    for (final card in spatialHubCards) {
      final row = find.byKey(Key('hub-card-${card.route}'));
      await tester.ensureVisible(row);
      await tester.pump();
      final icon = find.descendant(of: row, matching: find.byKey(ValueKey('hub-icon-${card.route}')));
      expect(icon, findsOneWidget, reason: '${card.route}: карточка без иллюстрации');
      final image = tester.widget<Image>(find.descendant(of: icon, matching: find.byType(Image)));
      final artwork = (hubArt[card.route] as Map<String, dynamic>)['light'] as String;
      expect((image.image as AssetImage).assetName, artwork,
          reason: '${card.route}: иллюстрация чужой игры');
      expect(File(artwork).existsSync(), isTrue,
          reason: '${card.route}: файла иллюстрации нет — экран показал бы запасной значок');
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

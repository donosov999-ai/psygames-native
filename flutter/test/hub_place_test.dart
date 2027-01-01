import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' as wv;

import 'hybrid_overlay_route_repro_test.dart' show FakeController, FakeWebViewPlatform, resetHarnessSingletons;
import 'package:psygames_flutter/games/sudoku/hub_families.dart';

/// Решение Дениса 01.01.2027: вышел из игры — раздел там же, где был, а не с начала списка.
/// Настоящая оболочка: раздел закрывается на время игры и открывается заново.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AssetServer server;
  late SharedState state;
  late FakeWebViewPlatform web;

  setUp(() async {
    resetHarnessSingletons();
    HubPlace.forget();
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free', 'language': 'ru'});
    state = await SharedState.open();
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
    server = await AssetServer.start();
    web = FakeWebViewPlatform();
    wv.WebViewPlatform.instance = web;
  });
  tearDown(() async => server.stop());

  Future<void> until(WidgetTester t, bool Function() ok) async {
    for (var i = 0; i < 80 && !ok(); i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 400));
  }

  const hub = '/games/sudoku-hub';
  final list = find.descendant(of: find.byType(HubScreen), matching: find.byType(Scrollable));
  final search = find.byKey(const ValueKey('hub-search'));
  double offset(WidgetTester t) => t
      .stateList<ScrollableState>(list)
      .firstWhere((s) => s.position.axis == Axis.vertical && s.position.maxScrollExtent > 200)
      .position
      .pixels;
  NavigatorState nav(WidgetTester t) => t.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> start(WidgetTester t) async {
    // Восемь карточек «Судоку» входят в обычный экран: на низком есть что прокручивать.
    t.view.physicalSize = const Size(780, 1000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: HybridApp(state: state, server: server)));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> openHub(WidgetTester t) async {
    final FakeController page = web.controllers.first;
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}$hub'});
    await until(t, () => search.evaluate().isNotEmpty);
  }

  /// Поверх игры стоит окно правил первого входа: первое «назад» закрывает его.
  Future<void> leaveGame(WidgetTester t) async {
    // Раздел под открытым выбором режима для обычного поиска невидим.
    final page = find.byType(HubScreen, skipOffstage: false);
    for (var i = 0; i < 3 && page.evaluate().isEmpty; i++) {
      nav(t).pop();
      for (var k = 0; k < 12 && page.evaluate().isEmpty; k++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }
  }

  /// Самая нижняя карточка-семья раздела: до неё надо мотать.
  Finder family() => find.byKey(ValueKey('hub-card-${sudokuHubSections['worldLineLogicFamily']!.first.routes.first}'));

  testWidgets('игра закрыта — раздел и список режимов там же; «Назад» — раздел сверху', (t) async {
    await start(t);
    await openHub(t);
    expect(offset(t), 0);
    await t.scrollUntilVisible(family(), 300, scrollable: list.last);
    await Scrollable.ensureVisible(t.element(family()), alignment: .5);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final was = offset(t);
    final spot = t.getTopLeft(family());
    expect(was, greaterThan(100), reason: 'проба пустая: карточка видна и без прокрутки');
    await t.tap(family());
    await until(t, () => find.byType(HubModePicker).evaluate().isNotEmpty);

    // Режим из середины длинного списка.
    final options = t.widget<HubModePicker>(find.byType(HubModePicker)).options;
    final deep = options[options.length ~/ 2].route;
    final tile = find.byKey(ValueKey('hub-mode-$deep'));
    await t.ensureVisible(tile);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(tile);
    // «Начать» ждёт уровень выбранного режима.
    await until(t, () => find.byKey(ValueKey('hub-family-trail-$deep')).evaluate().isNotEmpty);
    await t.tap(find.byKey(const Key('hub-mode-play')));
    await until(t, () => find.byType(HubScreen, skipOffstage: false).evaluate().isEmpty);
    expect(find.byType(HubScreen, skipOffstage: false), findsNothing, reason: 'игра открыта, раздел закрыт');

    await leaveGame(t);
    await until(t, () => tile.hitTestable().evaluate().isNotEmpty);
    expect(tile.hitTestable(), findsOneWidget, reason: 'сыгранный режим сразу на экране');
    expect(t.widget<ListTile>(tile).selected, isTrue);

    nav(t).pop();
    await until(t, () => find.byType(HubModePicker).evaluate().isEmpty);
    expect(offset(t), moreOrLessEquals(was, epsilon: 1));
    expect(t.getTopLeft(family()).dy, moreOrLessEquals(spot.dy, epsilon: 1),
        reason: 'плитки не переставились под пальцем');

    nav(t).pop();
    await until(t, () => find.byType(HubScreen).evaluate().isEmpty);
    await openHub(t);
    expect(offset(t), 0, reason: 'вошёл в раздел заново — он сверху');
  });

  testWidgets('поиск раздела переживает игру', (t) async {
    await start(t);
    await openHub(t);
    final name = L.t('worldLineLogicFamily');
    await t.enterText(search, name);
    await t.pump(const Duration(milliseconds: 300));
    final cards = find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('hub-card-'));
    final found = cards.evaluate().length;
    expect(found, inInclusiveRange(1, 12), reason: 'поиск отобрал карточки');
    await t.tap(family());
    await until(t, () => find.byType(HubModePicker).evaluate().isNotEmpty);
    await t.tap(find.byKey(const Key('hub-mode-play')));
    await until(t, () => find.byType(HubScreen, skipOffstage: false).evaluate().isEmpty);
    await leaveGame(t);
    await until(t, () => find.byType(HubModePicker).evaluate().isNotEmpty);
    nav(t).pop();
    await until(t, () => find.byType(HubModePicker).evaluate().isEmpty);
    expect(t.widget<TextField>(search).controller!.text, name);
    expect(cards.evaluate().length, found);
  });
}

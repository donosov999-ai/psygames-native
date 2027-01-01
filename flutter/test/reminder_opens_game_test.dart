import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/reminders.dart';
import 'package:psygames_flutter/shell/settings_screen.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/web_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' as wv;

import 'hybrid_overlay_route_repro_test.dart' show resetHarnessSingletons;
import 'native_tabs_shell_test.dart' show RecWebViewPlatform;

class _Phone implements ReminderPhone {
  @override
  set onOpen(void Function(String open) open) {}
  @override
  Future<bool> ask() async => true;
  @override
  Future<bool> allowed() async => true;
  @override
  Future<String?> launchedWith() async => null;
  @override
  Future<void> replace(List<PhoneReminder> all) async {}
}

/// Нажал на напоминание — открылось ровно то, о чём оно. Настоящая оболочка.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AssetServer server;
  late SharedState state;
  late RecWebViewPlatform web;

  setUp(() async {
    resetHarnessSingletons();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'free',
      'psygames_rules_seen_/games/corsi': '1',
    });
    state = await SharedState.open();
    await GameRules.load();
    await LevelRules.load();
    await NativeTabs.load();
    await WebTheme.load();
    server = await AssetServer.start();
    web = RecWebViewPlatform();
    wv.WebViewPlatform.instance = web;
    PsyGamesReminders.instance = PsyGamesReminders.open(state, phone: _Phone());
  });
  tearDown(() async {
    PsyGamesReminders.instance = null;
    await server.stop();
  });

  Future<void> wait(WidgetTester t, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: HybridApp(state: state, server: server)));
    await wait(t, 4);
  }

  /// Страница догрузилась и докладывает адрес: сначала документ, потом сам роутер.
  Future<void> pageLoads(WidgetTester t) async {
    web.delegates.first.finished?.call('${server.origin}/');
    await wait(t);
    web.controllers.first.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/'});
    await wait(t);
  }

  testWidgets('запуск нажатием: игра открыта и не закрывается, когда догрузилась Главная', (t) async {
    PsyGamesReminders.instance!.opened.value = '/games/corsi';
    await start(t);
    expect(find.byType(CorsiScreen), findsNothing, reason: 'до загрузки страницы ждём');
    await pageLoads(t);
    expect(find.byType(CorsiScreen), findsOneWidget);
    expect(PsyGamesReminders.instance!.opened.value, isNull);
  });

  testWidgets('запуск нажатием на зарядку: страницу ведут туда же, Главная не перебивает', (t) async {
    PsyGamesReminders.instance!.opened.value = remindersWorkoutRoute;
    await start(t);
    await pageLoads(t);
    final go = HybridApp.pageGoJs(server.origin, remindersWorkoutRoute);
    expect(web.controllers.first.js, contains(go));
    expect(PsyGamesReminders.instance!.opened.value, isNull);
  });

  testWidgets('приложение осталось на настройках: нажатие ведёт в игру', (t) async {
    await start(t);
    await pageLoads(t);
    HybridApp.open!('/settings');
    await wait(t);
    expect(find.byType(SettingsScreen), findsOneWidget);
    PsyGamesReminders.instance!.opened.value = '/games/corsi';
    await wait(t);
    expect(find.byType(CorsiScreen), findsOneWidget);
    expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('та же игра уже открыта — партию не трогаем', (t) async {
    await start(t);
    await pageLoads(t);
    HybridApp.open!('/games/corsi');
    await wait(t);
    final before = t.state(find.byType(CorsiScreen));
    PsyGamesReminders.instance!.opened.value = '/games/corsi';
    await wait(t);
    expect(t.state(find.byType(CorsiScreen)), same(before));
  });
}

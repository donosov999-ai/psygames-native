import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/feedback_screen.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/update_news.dart';
import 'package:psygames_flutter/shell/web_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' as wv;

import 'hybrid_overlay_route_repro_test.dart' show resetHarnessSingletons;
import 'native_tabs_shell_test.dart' show RecWebViewPlatform;

/// 🔴 ПОСЛЕ ОБНОВЛЕНИЯ «ЧТО НОВОГО» ОТКРЫВАЕТСЯ САМО, ОДИН РАЗ (канон, Денис 24.12.2026; жалоба 02.01.2027:
/// «не открывается окно BugFix с «Что нового», давно причём уже»). Настоящая оболочка, как у человека.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final entries = ((jsonDecode(File('assets/whats_new.json').readAsStringSync()) as Map)['entries'] as List).cast<Map>();
  final version = entries.first['version'] as String, older = entries[3]['version'] as String;
  late AssetServer server;
  late SharedState state;
  late RecWebViewPlatform web;

  Future<void> wait(WidgetTester t, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> install(Map<String, Object> saved, {String? app}) async {
    resetHarnessSingletons();
    ScreenUi.model(FeedbackHost.route).value = null;
    SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_rules_seen_/games/corsi': '1', ...saved});
    PackageInfo.setMockInitialValues(
        appName: 'PsyGames', packageName: 'com.psygames.app', version: app ?? version, buildNumber: '1', buildSignature: '');
    state = await SharedState.open();
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
    await NativeTabs.load();
    await WebTheme.load();
    server = await AssetServer.start();
    web = RecWebViewPlatform();
    wv.WebViewPlatform.instance = web;
  }

  /// Страница догрузилась, доложила адрес и закрытое окно BugFix — как делает её `FeedbackWidget`.
  Future<void> launch(WidgetTester t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(key: UniqueKey(), home: HybridApp(state: state, server: server)));
    await wait(t, 4);
    web.delegates.last.finished?.call('${server.origin}/');
    await wait(t);
    web.controllers.last.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/'});
    await wait(t);
    ScreenUi.model(FeedbackHost.route).value = {'open': false};
    await wait(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
    await t.runAsync(server.stop);
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  final form = <String, Object?>{
    ...(jsonDecode(File('test/fixtures/feedback_model.json').readAsStringSync()) as Map).cast<String, Object?>(),
    'open': true, 'messenger': true, 'title': 'BugFix', 'close': 'Закрыть', 'newsLabel': 'Что нового',
  };
  const known = {'psygames_active_profile': 'free', 'psygames_onboarding_picked_free': '1'};

  for (final (title, seen) in [('со старой версии', older), ('версию раньше не запоминали', '')]) {
    testWidgets('обновился $title: окно открылось само, второй запуск молчит', (t) async {
      await t.runAsync(() => install({...known, if (seen.isNotEmpty) UpdateNews.seenKey: seen}));
      await launch(t);
      expect(find.byType(FeedbackScreen), findsOneWidget);
      expect(FeedbackHost.freshVersion, version);
      expect(web.controllers.last.js.where((js) => js.contains('"#feedback"') && js.contains('.open(')), hasLength(1));
      expect(state.get(UpdateNews.seenKey), version);
      ScreenUi.model(FeedbackHost.route).value = form;
      await wait(t);
      await t.tap(key(seen.isEmpty ? 'feedback-close' : 'feedback-got-it'));
      await wait(t);
      expect(find.byType(FeedbackScreen), findsNothing);
      expect(FeedbackHost.freshVersion, isNull, reason: 'дальше окно открывает человек, как обычно');
      ScreenUi.model(FeedbackHost.route).value = null;
      await launch(t);
      expect(find.byType(FeedbackScreen), findsNothing, reason: 'один раз на версию');
      await close(t);
    });
  }

  testWidgets('новый человек: окна нет, версия запомнена', (t) async {
    await t.runAsync(() => install({}));
    await launch(t);
    expect(find.byType(FeedbackScreen), findsNothing);
    expect(state.get(UpdateNews.seenKey), version);
    await close(t);
  });

  testWidgets('поверх игры не открывается, ждёт возвращения', (t) async {
    await t.runAsync(() => install({...known, UpdateNews.seenKey: older}));
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: HybridApp(state: state, server: server)));
    await wait(t, 4);
    web.delegates.last.finished?.call('${server.origin}/');
    await wait(t);
    web.controllers.last.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/'});
    await wait(t);
    HybridApp.open!('/games/corsi');
    await wait(t);
    expect(find.byType(CorsiScreen), findsOneWidget);
    ScreenUi.model(FeedbackHost.route).value = {'open': false};
    await wait(t);
    expect(find.byType(FeedbackScreen, skipOffstage: false), findsNothing, reason: 'игру не перебиваем');
    Navigator.of(t.element(find.byType(HybridApp, skipOffstage: false))).popUntil((r) => r.isFirst);
    await wait(t);
    expect(find.byType(FeedbackScreen), findsOneWidget);
    await close(t);
  });

  test('рассказывать нечего: та же версия, откат назад, версия без заметок', () async {
    SharedPreferences.setMockInitialValues({});
    final s = await SharedState.open();
    final archive = <String, Object?>{'entries': entries};
    expect(UpdateNews.due(s, version, archive), version);
    expect(UpdateNews.due(s, '9.9.9', archive), isNull);
    await UpdateNews.seen(s, version);
    expect(UpdateNews.due(s, version, archive), isNull);
    expect(UpdateNews.due(s, older, archive), isNull);
  });

  testWidgets('в окне новая версия развёрнута и стоит наверху, старые свёрнуты', (t) async {
    PackageInfo.setMockInitialValues(
        appName: 'PsyGames', packageName: 'com.psygames.app', version: version, buildNumber: '1', buildSignature: '');
    rootBundle.clear();
    await t.runAsync(() => L.load('ru'));
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    FeedbackHost.freshVersion = version;
    addTearDown(() => FeedbackHost.freshVersion = null);
    ScreenUi.model(FeedbackHost.route).value = {
      ...(jsonDecode(File('test/fixtures/feedback_model.json').readAsStringSync()) as Map).cast<String, Object?>(),
      'open': true, 'messenger': true, 'title': 'BugFix', 'close': 'Закрыть', 'newsLabel': 'Что нового',
      'dialog': {'bubbles': [for (var i = 0; i < 12; i++) {'key': 'm$i', 'me': true, 'sender': 'Вы', 'text': 'сообщение $i', 'timestamp': '2026-12-${10 + i}T10:00:00Z'}]},
    };
    await t.runAsync(() async {
      await t.pumpWidget(const MaterialApp(home: FeedbackScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await t.pump();
    final card = find.byKey(ValueKey('feedback-release-v$version'));
    for (var i = 0; i < 40 && card.evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await wait(t, 6);
    expect(card, findsOneWidget);
    final line = (entries.first['ru'] as List).first as String;
    expect(find.textContaining(line), findsOneWidget, reason: 'заметки видны без нажатия');
    final tile = t.widget<ExpansionTile>(find.descendant(of: card, matching: find.byType(ExpansionTile)));
    expect(tile.shape, const Border(), reason: 'черта не торчит за скруглённые углы');
    expect(t.getRect(card).top, lessThan(260));
    expect(find.textContaining((entries[1]['ru'] as List).first as String), findsNothing);
    // Два выхода, как в Chess & Go; форма отзыва ждёт за «Написать нам».
    expect(key('feedback-close').hitTestable(), findsOneWidget);
    expect(find.descendant(of: key('feedback-got-it'), matching: find.text('Понятно')), findsOneWidget);
    expect(t.getSize(key('feedback-got-it')).height, greaterThanOrEqualTo(52));
    expect(key('feedback-text'), findsNothing);
    await t.tap(find.text('Написать нам'));
    await t.pump();
    expect(key('feedback-text'), findsOneWidget);
    expect(key('feedback-got-it'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });
}

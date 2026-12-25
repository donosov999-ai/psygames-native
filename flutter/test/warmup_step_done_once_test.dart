import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' as wv;
import 'package:psygames_flutter/games/sdmt/screen.dart';
import 'package:psygames_flutter/games/switching_task/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_progress.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';

import 'hybrid_overlay_route_repro_test.dart' show Trace, resetHarnessSingletons;
import 'fixtures/warmup_host.dart';

/// 🔴 ОДИН ШАГ ЗАРЯДКИ — ОДИН ПЕРЕХОД.
///
/// 06.10.2026, 2.56.12, отчёт 02d98918 («зарядка не дала перейти от третьего к
/// следующему»): трасса `/games/sdmt → / → /games/switching-task → /`. После SDMT
/// пришли ДВА `warmupStepDone{fromIdx:2}` — партию сохранили и нативный экран, и
/// веб-копия игры под ним. Встали два моста; первый снялся пустым, закрыл уже
/// открытый следующий шаг и остановил зарядку. Здесь — настоящая оболочка
/// [HybridApp] на подменённом WebView: повтор «готов» того же шага — не новый мост.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AssetServer server;
  late SharedState state;
  late WarmupWebViewPlatform web;
  late Trace trace;
  setUp(() async {
    resetHarnessSingletons();
    SharedPreferences.setMockInitialValues({
      'psygames_first_run_done': '1',
      // Окно первого правила здесь ни при чём: проба про сдачу шага.
      for (final g in ['sdmt', 'switching-task']) 'psygames_rules_seen_/games/$g': '1',
    });
    state = await SharedState.open();
    await GameRules.load();
    await LevelRules.load();
    server = await AssetServer.start();
    web = WarmupWebViewPlatform();
    web.nextUrls[3] = '/games/switching-task?wu=1';
    wv.WebViewPlatform.instance = web;
    trace = Trace();
  });
  tearDown(() async => server.stop());

  testWidgets('native Skip retries a rejected owner request and closes only the accepted step', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var skipCalls = 0;
    web.reply = (js) async => js.contains('?.skip?.(') ? ++skipCalls == 2 : 'null';
    await tester.pumpWidget(MaterialApp(navigatorObservers: [trace], home: HybridApp(state: state, server: server)));
    await tester.pump(const Duration(milliseconds: 400));
    final page = web.controllers.first;
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/games/sdmt?wu=1&wuRun=local&wuStep=2&wuAttempt=old'});
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byType(SdmtScreen), findsOneWidget);
    final confirm = find.byKey(const Key('skip-step-confirm'));
    await tester.tap(find.byKey(const Key('warmup-skip-step')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(confirm);
    for (var i = 0; i < 5; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byKey(const Key('skip-step-failed')), findsOneWidget);
    expect(find.byType(SdmtScreen), findsOneWidget);
    await tester.tap(confirm);
    for (var i = 0; i < 5; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(skipCalls, 2);
    expect(page.js.where((js) => js.contains('?.skip?.(')).every((js) =>
        js.contains('"run_id":"local"') && js.contains('"attempt_id":"old"')), isTrue);
    expect(find.byType(SdmtScreen), findsNothing);
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/games/switching-task?wu=1&wuRun=local&wuStep=3&wuAttempt=new'});
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byType(SwitchingTaskScreen), findsOneWidget);
    expect(find.byType(SdmtScreen), findsNothing);
  });

  testWidgets('replacement mounts one new game on the same step and rejects the old completion', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const newUrl = '/games/switching-task?wu=1&wuRun=run&wuStep=2&wuAttempt=new';
    web.reply = (js) async => js.contains('.replace(') ? jsonEncode({
      'active': true, 'idx': 2, 'total': 4, 'title': 'Replacement', 'url': newUrl,
      'playedSteps': [0],
      'owner': {'run_id': 'run', 'step_idx': 2, 'attempt_id': 'new'},
    }) : 'null';
    await tester.pumpWidget(MaterialApp(navigatorObservers: [trace], home: HybridApp(state: state, server: server)));
    await tester.pump(const Duration(milliseconds: 400));
    final page = web.controllers.first;
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/games/sdmt?wu=1&wuRun=run&wuStep=2&wuAttempt=old'});
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    await tester.tap(find.byKey(const Key('warmup-skip-step')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('skip-step-replace')));
    await tester.pump(const Duration(milliseconds: 300));
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}$newUrl'});
    page.emit(SharedState.channel, {
      'op': 'warmupStepDone', 'fromIdx': 2, 'total': 4, 'evening': false,
      'owner': {'run_id': 'run', 'step_idx': 2, 'attempt_id': 'old'},
      'next': {'url': '/games/sdmt?wu=1', 'title': 'Old'},
    });
    for (var i = 0; i < 25; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byType(SwitchingTaskScreen), findsOneWidget);
    expect(find.byType(SdmtScreen), findsNothing);
    expect(find.byType(WarmupStepBridge), findsNothing);
    final strip = find.byKey(const Key('warmup-position'));
    expect(tester.widget<WarmupProgressStrip>(strip).progress.segments, [
      WarmupSegmentState.played, WarmupSegmentState.skipped,
      WarmupSegmentState.active, WarmupSegmentState.pending,
    ]);
    expect(find.textContaining('3/4'), findsNothing);
    expect(page.js.where((j) => j.contains('__psyWarmupHost.replace(')), hasLength(1));
  });

  testWidgets('два «готов» после SDMT — один мост, дальше «Переключение задач», зарядка не остановлена', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(navigatorObservers: [trace], home: HybridApp(state: state, server: server)));
    await tester.pump(const Duration(milliseconds: 400));
    final page = web.controllers.first;
    page.emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/games/sdmt?wu=1&wuRun=run&wuStep=2&wuAttempt=step-2'});
    for (var i = 0; i < 40 && find.byType(SdmtScreen).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SdmtScreen), findsOneWidget);

    final stepDone = {
      'op': 'warmupStepDone',
      'fromIdx': 2,
      'owner': {'run_id': 'run', 'step_idx': 2, 'attempt_id': 'step-2'},
      'total': 4,
      'evening': false,
      'next': {'url': '/games/switching-task?wu=1', 'title': 'Переключение задач'},
      'afterNext': null,
      'played': {'score': 12, 'time_seconds': 60},
    };
    page.emit(SharedState.channel, stepDone);
    page.emit(SharedState.channel, stepDone);   // веб-копия SDMT под нативным экраном
    // Итог игры 2 с — затем мост.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(WarmupStepBridge), findsOneWidget, reason: 'повтор того же шага — не второй мост');

    // Отсчёт моста 5 с — «дальше».
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(SwitchingTaskScreen), findsOneWidget);
    expect(find.byType(SdmtScreen), findsNothing);
    expect(find.byType(WarmupStepBridge), findsNothing);
    expect(page.js.where((j) => j.contains('goTo(3,')), hasLength(1));
    expect(page.js.where((j) => j.contains('.stop()')), isEmpty, reason: 'зарядка не останавливается');
    expect(GameRules.currentRoute, '/games/switching-task');
  });
}

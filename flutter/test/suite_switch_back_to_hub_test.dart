import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/span_hub/screen.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/memory_matrix/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart' as wv;

import 'hybrid_overlay_route_repro_test.dart' show FakeController, FakeWebViewPlatform, resetHarnessSingletons;

/// The real shell preserves the Positions picker when returning from any mode.
/// One more Back returns to the parent hub without stacking prior modes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AssetServer server;
  late SharedState state;
  late FakeWebViewPlatform web;

  setUp(() async {
    resetHarnessSingletons();
    // Профиль и состав, посчитанный вебом (`hubVisibility.ts`): у набора «Позиции» открыты три игры.
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'free',
      // Окно первого правила здесь ни при чём: проба про возврат в раздел.
      for (final g in ['corsi', 'memory-matrix', 'spatial-span']) 'psygames_rules_seen_/games/$g': '1',
      for (final k in ['grid6', 'fast', 'two_series', 'decoys']) LevelRules.seenKey('memory_matrix', k): '1',
      'psygames_hub_visible': jsonEncode({
        'profile': 'free',
        'hubs': <String, Object>{},
        'suites': {
          'suite_positions': ['/games/memory-matrix', '/games/corsi', '/games/spatial-span'],
        },
      }),
    });
    state = await SharedState.open();
    await GameRules.load();
    await LevelRules.load();
    server = await AssetServer.start();
    web = FakeWebViewPlatform();
    wv.WebViewPlatform.instance = web;
  });
  tearDown(() async => server.stop());

  FakeController page() => web.controllers.first;

  Future<void> until(WidgetTester t, bool Function() ok) async {
    for (var i = 0; i < 60 && !ok(); i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('«Позиции»: режим → назад в мини-хаб → назад в раздел', (t) async {
    t.view.physicalSize = const Size(780, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: HybridApp(state: state, server: server),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));
    page().emit(SharedState.channel, {'op': 'route', 'url': '${server.origin}/games/span'});
    await until(t, () => find.byType(SpanHubScreen).evaluate().isNotEmpty);
    expect(find.byType(SpanHubScreen), findsOneWidget);

    final matrixCard = hubCard('/games/memory-matrix');
    await until(t, () => matrixCard.evaluate().isNotEmpty);
    // Строки «Классики» с картинкой выше прежних: картинки догружаются после первой прокрутки,
    // поэтому довести карточку до экрана ещё раз, когда кадр устоялся.
    await t.ensureVisible(matrixCard);
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(matrixCard);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(matrixCard);
    final picker = find.byKey(const Key('hub-mode-play'));
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    for (final (route, screen) in [
      ('/games/corsi', CorsiScreen),
      ('/games/memory-matrix', MemoryMatrixScreen),
      ('/games/corsi', CorsiScreen),
    ]) {
      final settings = find.byKey(Key('hub-mode-settings-$route'));
      await until(t, () => settings.evaluate().isNotEmpty);
      await t.ensureVisible(settings);
      await t.pump(const Duration(milliseconds: 300));
      await until(t, () => settings.hitTestable().evaluate().isNotEmpty);
      expect(settings.hitTestable(), findsOneWidget);
      await t.tap(settings.hitTestable());
      await until(t, () => find.byType(screen).evaluate().isNotEmpty);
      await t.pump(const Duration(milliseconds: 350));
      expect(find.byType(screen), findsOneWidget);
      nav.pop();
      await until(t, () => picker.hitTestable().evaluate().isNotEmpty &&
          find.byType(screen).evaluate().isEmpty);
      expect(picker.hitTestable(), findsOneWidget, reason: 'возвращаемся в тот же выбор режима');
      expect(find.byType(screen), findsNothing, reason: 'игровые экраны не копятся');
    }

    // The hub's own Start uses auto=1; this is still the personal grid,
    // not the fixed classical board of a warmup or assessment.
    final corsi = find.byKey(const Key('hub-mode-/games/corsi'));
    await t.ensureVisible(corsi);
    await t.tap(corsi);
    await t.pump();
    await t.tap(picker);
    await until(t, () => find.byType(CorsiBoardView).evaluate().isNotEmpty);
    expect(t.widget<CorsiBoardView>(find.byType(CorsiBoardView).first).layout, CorsiLayout.grid);
    expect(find.byKey(const Key('corsi-layout-selector')), findsNothing);
    nav.pop();
    await until(t, () => picker.hitTestable().evaluate().isNotEmpty);

    nav.pop();
    await until(t, () => picker.evaluate().isEmpty);
    await t.pump(const Duration(milliseconds: 300));
    expect(picker, findsNothing);
    expect(find.byType(SpanHubScreen), findsOneWidget);
  });
}

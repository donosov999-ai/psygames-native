import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/compact_workout_art.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _steps = [
  {
    'game_id': 'number_run',
    'game_route': '/games/number-run',
    'settings': {'level': 1},
    'est_duration_sec': 90,
  },
  {
    'game_id': 'eye_gym',
    'game_route': '/games/eye-gym',
    'settings': {'level': 1},
    'est_duration_sec': 60,
  },
];

Finder _key(String id) => find.byKey(ValueKey(id));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('one workout route across Number Run and Eye Gym', (t) async {
    final server = await AssetServer.startOfflineTest();
    addTearDown(server.stop);
    addTearDown(GamePreset.clear);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_theme_override': 'dark',
      uiTemplateKey: UiTemplate.aurora.id,
      'psygames_first_run_done': '1',
      'psygames_onboarding_picked_free': '1',
      'psygames_onboarding_picked_nzt48': '1',
      'psygames_embedded_build': await server.fingerprint(),
      'language': 'ru',
      'psygames_playlists_override': jsonEncode({
        'профили': {
          'nzt48': {
            'сетка': {
              for (var day = 0; day < 7; day++)
                '$day': {
                  'вечер': {'5': _steps},
                },
            },
          },
        },
      }),
    });
    final state = await SharedState.open();
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();

    Future<void> waitUntil(bool Function() check, String message) async {
      final end = DateTime.now().add(const Duration(seconds: 25));
      while (!check() && DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 125));
      }
      expect(check(), isTrue, reason: message);
    }

    Future<void> tap(Finder control) async {
      final visible = control.hitTestable();
      await waitUntil(() => visible.evaluate().length == 1, '$visible');
      await t.tap(visible);
      await t.pump();
    }

    final strip = find.byType(WarmupProgressStrip);
    final field = _key('game-field');
    final skip = _key('warmup-skip-step');
    final confirm = _key('skip-step-confirm');
    final road = _key('nr-road');
    final eyes = _key('pause-eye');
    WarmupProgress progress() => t.widget<WarmupProgressStrip>(strip).progress;

    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => AppStatusBarStyle(child: child!),
        theme: appShellTheme(
          state,
          brightness: Brightness.dark,
          templateOverride: UiTemplate.aurora,
        ),
        home: HybridApp(state: state, server: server),
      ),
    );
    final bootDeadline = DateTime.now().add(const Duration(seconds: 40));
    var hydrated = false;
    while (!hydrated && DateTime.now().isBefore(bootDeadline)) {
      await t.pump(const Duration(milliseconds: 125));
      try {
        final ready = await HybridApp.runJs
            ?.call('Boolean(location.pathname==="/" && window.__psyWarmupHost)')
            .timeout(const Duration(seconds: 3));
        hydrated = ready == true || ready == 'true';
      } on Exception {
        // The native page may replace the WebView document during boot.
      }
    }
    expect(hydrated, isTrue);
    await tap(_key('native-tab-/warmup-picker'));
    final evening = _key('warmup-card-evening');
    await waitUntil(() => evening.evaluate().length == 1, 'evening picker');
    await t.ensureVisible(evening);
    await tap(evening);
    final chosen = find.byWidgetPredicate(
      (w) => w is WorkoutTimeGem && w.id == 'evening' && w.selected,
    );
    await waitUntil(() => chosen.evaluate().length == 1, 'evening selected');
    await t.pump(const Duration(milliseconds: 450));
    await tap(
      find.byWidgetPredicate(
        (w) =>
            w is FilledButton &&
            w.key == const Key('warmup-picker-start') &&
            w.onPressed != null,
      ),
    );

    await waitUntil(
      () => road.evaluate().length == 1 && strip.evaluate().length == 1,
      'Number Run started and received the real workout route',
    );
    await t.pump(const Duration(milliseconds: 450));
    expect(progress().segments, [
      WarmupSegmentState.active,
      WarmupSegmentState.pending,
    ]);
    expect(t.getRect(strip).bottom, t.getRect(field).top);
    expect(
      t.getRect(_key('nr-readout-viewport')).top,
      greaterThan(t.getRect(strip).bottom),
    );
    expect(_key('nr-distance').hitTestable(), findsNothing);
    expect(_key('nr-clock').hitTestable(), findsOneWidget);
    final firstFooter = t.getCenter(skip.hitTestable());
    final run = GamePreset.str('wuRun');
    final attempt = GamePreset.str('wuAttempt');
    expect(run, isNotEmpty);
    expect(attempt, isNotEmpty);

    await tap(skip);
    await tap(confirm);
    await waitUntil(
      () =>
          eyes.evaluate().length == 1 &&
          road.evaluate().isEmpty &&
          strip.evaluate().length == 1 &&
          progress().active == 1,
      'Eye Gym took the same workout over; the old runner is gone',
    );
    await t.pump(const Duration(milliseconds: 450));
    expect(GamePreset.str('wuRun'), run);
    expect(GamePreset.str('wuAttempt'), isNot(attempt));
    expect(progress().segments, [
      WarmupSegmentState.skipped,
      WarmupSegmentState.active,
    ]);
    expect(t.getRect(strip).bottom, t.getRect(field).top);
    expect(
      t.getRect(_key('pause-eye-instr')).top,
      greaterThan(t.getRect(strip).bottom),
    );
    expect(_key('eye-gym-progress').hitTestable(), findsNothing);
    expect(
      (t.getCenter(skip.hitTestable()) - firstFooter).distance,
      lessThan(.1),
    );
    expect(readSessions(state, const {}), isEmpty);

    await tap(skip);
    await tap(confirm);
    await waitUntil(
      () =>
          _key('warmup-complete-hero').evaluate().length == 1 &&
          state.get('psygames_warmup_history') != null,
      'the last skip opens and saves the real workout result',
    );
    final history = jsonDecode(state.get('psygames_warmup_history')!) as List;
    expect(history, hasLength(1));
    expect(history.single, containsPair('steps_total', 2));
    expect(history.single, containsPair('steps_done', 0));
    expect(readSessions(state, const {}), isEmpty);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
  });
}

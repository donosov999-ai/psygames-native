import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _steps = [
  {
    'game_id': 'puzzles',
    'game_route': '/games/puzzles',
    'mode': 'Galaxies',
    'difficulty': 'easy',
    'est_duration_sec': 45,
  },
  {
    'game_id': 'corsi',
    'game_route': '/games/corsi',
    'mode': 'forward',
    'settings': {'startLen': 3},
    'est_duration_sec': 45,
  },
  {
    'game_id': 'breathing',
    'game_route': '/games/breathing',
    'settings': {'tech': 'calm478', 'dim': '1'},
    'est_duration_sec': 75,
  },
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'a real workout skips Galaxies exactly once without recording a game',
    (t) async {
      final server = await AssetServer.startOfflineTest();
      addTearDown(server.stop);
      expect(
        await server.has('warmup-picker.html'),
        isTrue,
        reason:
            'embed the web build before running the native integration test',
      );
      final embeddedVersion = await server.fingerprint();
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_first_run_done': '1',
        'psygames_onboarding_picked_free': '1',
        'psygames_onboarding_picked_nzt48': '1',
        'psygames_embedded_build': embeddedVersion,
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
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: HybridApp(state: state, server: server),
        ),
      );

      Future<void> waitFor(Finder finder, {String? reason}) async {
        final end = DateTime.now().add(const Duration(seconds: 20));
        while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
          await t.pump(const Duration(milliseconds: 125));
        }
        if (finder.evaluate().isEmpty) {
          final web = await HybridApp.runJs
              ?.call(
                'JSON.stringify({path:location.pathname,scheme:location.protocol,'
                'warmup:typeof window.__psyWarmupHost, ready:document.readyState})',
              )
              .timeout(const Duration(seconds: 3));
          fail('${reason ?? finder.description}; WebView: $web');
        }
        expect(finder, findsOneWidget, reason: reason);
      }

      final readyBy = DateTime.now().add(const Duration(seconds: 45));
      var hydrated = false;
      while (!hydrated && DateTime.now().isBefore(readyBy)) {
        await t.pump(const Duration(milliseconds: 125));
        try {
          final result = await HybridApp.runJs?.call(
            'Boolean(location.pathname==="/" && window.__psyReplace && '
            'window.__psyWarmupHost)',
          );
          hydrated = result == true || result == 'true';
        } on Exception {
          // WKWebView can reject an evaluation as it swaps in the first page.
        }
      }
      expect(
        hydrated,
        isTrue,
        reason: 'load the real shell before touching a tab',
      );
      const picker = ValueKey('native-tab-/warmup-picker');
      await waitFor(find.byKey(picker));
      await t.tap(find.byKey(picker));
      final evening = find.byKey(const Key('warmup-card-evening'));
      await waitFor(evening);
      await t.ensureVisible(evening);
      await t.tap(evening);
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.byKey(const Key('warmup-picker-start')));
      await waitFor(
        find.byType(PuzzlesScreen),
        reason: 'the first step is the actual native game',
      );
      await waitFor(
        find.byKey(const Key('board')),
        reason: 'the native Tatham board loads',
      );
      // iOS slides the route in from the right. Verify final geometry,
      // not the position in an arbitrary frame of the route animation.
      await t.pump(const Duration(milliseconds: 600));
      expect(GamePreset.str('mode'), 'Galaxies');
      expect(GamePreset.str('wuStep'), '0');
      final runId = GamePreset.str('wuRun');
      final attemptId = GamePreset.str('wuAttempt');
      expect(runId, isNotEmpty);
      expect(attemptId, isNotEmpty);
      final skip = find.byKey(const Key('warmup-skip-step'));
      final x = t.getCenter(skip).dx;
      await t.tap(skip);
      final confirm = find.byKey(const Key('skip-step-confirm'));
      await waitFor(confirm);
      await t.tap(confirm);

      // The real browser workout presents the next exercise. Press Start, not
      // "skip next"; that intentional action would advance a second step.
      final bridgeStart = find.byKey(const Key('warmup-bridge-web-start'));
      final nextGame = find.byType(CorsiScreen);
      final bridgeDeadline = DateTime.now().add(const Duration(seconds: 20));
      while (bridgeStart.evaluate().isEmpty && nextGame.evaluate().isEmpty) {
        final failure = find.byKey(const Key('skip-step-failed'));
        expect(
          failure,
          findsNothing,
          reason: 'the real workout accepted the owner',
        );
        await t.pump(const Duration(milliseconds: 100));
        if (DateTime.now().isAfter(bridgeDeadline)) {
          fail('neither the bridge nor the next native game opened');
        }
      }
      if (bridgeStart.evaluate().isNotEmpty) {
        await t.tap(bridgeStart);
      }
      await waitFor(nextGame);
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(attemptId));
      expect(find.byType(PuzzlesScreen), findsNothing);
      await waitFor(skip);
      await t.pump(const Duration(milliseconds: 600));
      expect(t.getCenter(skip).dx, closeTo(x, .1));
      expect(readSessions(state, const {}), isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}

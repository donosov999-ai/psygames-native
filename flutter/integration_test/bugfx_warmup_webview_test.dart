import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:practice_kit/practice_kit.dart' show StepNowPanel;
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/memory_matrix/screen.dart';
import 'package:psygames_flutter/games/pause/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/compact_workout_art.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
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
    'settings': {'tech': 'calm478', 'dim': '1', 'level': 1},
    'est_duration_sec': 75,
  },
];

const _alternateEvening = [
  // Memory Matrix and Corsi share the visual-memory skill and memory
  // category. Their measured durations also fit the replacement window.
  {
    'game_id': 'memory_matrix',
    'game_route': '/games/memory-matrix',
    'mode': '3x3',
    'est_duration_sec': 45,
  },
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real workout: skip Galaxies, replace Corsi, advance a breathing phase',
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
      final today = DateTime.now().weekday % 7;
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
                    'вечер': {'5': day == today ? _steps : _alternateEvening},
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
      final start = find.byWidgetPredicate(
        (w) =>
            w is FilledButton &&
            w.key == const Key('warmup-picker-start') &&
            w.onPressed != null,
      );
      await waitFor(
        find.byWidgetPredicate(
          (w) => w is WorkoutTimeGem && w.id == 'evening' && w.selected,
        ),
      );
      await waitFor(start);
      await t.tap(start);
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
      final position = t.getCenter(skip);
      final pause = find.byKey(const Key('game-pause'));
      final pausePosition = t.getCenter(pause);
      void expectSameSlot() {
        expect(
          (t.getCenter(skip) - position).distance,
          lessThan(.1),
          reason: 'Skip: $position → ${t.getRect(skip)}',
        );
        expect(
          (t.getCenter(pause) - pausePosition).distance,
          lessThan(.1),
          reason: 'Pause: $pausePosition → ${t.getRect(pause)}',
        );
      }

      final confirm = find.byKey(const Key('skip-step-confirm'));
      final bridgeStart = find.byKey(const Key('warmup-bridge-web-start'));

      Future<void> skipTo(Finder next) async {
        await t.tap(skip);
        await waitFor(confirm);
        await t.tap(confirm);

        // Press Start on the intermission, not "skip next"; that action
        // intentionally advances a second step.
        final bridgeDeadline = DateTime.now().add(const Duration(seconds: 20));
        while (bridgeStart.evaluate().isEmpty && next.evaluate().isEmpty) {
          expect(
            find.byKey(const Key('skip-step-failed')),
            findsNothing,
            reason: 'the real workout accepted the owner',
          );
          await t.pump(const Duration(milliseconds: 100));
          if (DateTime.now().isAfter(bridgeDeadline)) {
            fail('neither the bridge nor the next game opened');
          }
        }
        if (bridgeStart.evaluate().isNotEmpty) {
          await t.tap(bridgeStart);
        }
        await waitFor(next);
        await waitFor(skip);
        await t.pump(const Duration(milliseconds: 600));
        expectSameSlot();
      }

      await skipTo(find.byType(CorsiScreen));
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(attemptId));
      expect(find.byType(PuzzlesScreen), findsNothing);

      final replacedAttempt = GamePreset.str('wuAttempt');
      await t.tap(skip);
      final replace = find.byKey(const Key('skip-step-replace'));
      await waitFor(replace);
      await t.tap(replace);
      await waitFor(find.byType(MemoryMatrixScreen));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(CorsiScreen), findsNothing);
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(replacedAttempt));
      final oldOwner = jsonEncode({
        'run_id': runId,
        'step_idx': 1,
        'attempt_id': replacedAttempt,
      });
      final stale = await HybridApp.runJs?.call(
        'Boolean(window.__psyWarmupHost.skip($oldOwner))',
      );
      expect(stale == false || stale == 'false', isTrue);
      await waitFor(skip);
      expectSameSlot();
      expect(readSessions(state, const {}), isEmpty);

      await skipTo(find.byType(PauseScreen));
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '2');
      expect(GamePreset.flag('dim'), isTrue);
      final shell = t.element(find.byType(GameShell));
      expect(GameShell.auroraFrameOf(shell)?.brightness, Brightness.dark);
      final phase = find.byKey(const Key('pause-skip'));
      await waitFor(phase);
      await waitFor(find.byKey(const Key('pause-playing')));
      Object? currentCue() => t
          .widget<StepNowPanel>(find.byType(StepNowPanel))
          .cues
          .single['stepId'];
      final beforeCue = currentCue();
      expect(beforeCue, isNotNull);
      final breathAttempt = GamePreset.str('wuAttempt');
      await t.tap(phase);
      await t.pump(const Duration(milliseconds: 600));
      expect(confirm, findsNothing);
      expect(find.byType(PauseScreen), findsOneWidget);
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '2');
      expect(GamePreset.str('wuAttempt'), breathAttempt);
      expect(currentCue(), isNot(beforeCue));
      expect(readSessions(state, const {}), isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}

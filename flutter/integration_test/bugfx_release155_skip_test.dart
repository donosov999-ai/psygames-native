import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/compact_workout_art.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _release155 = bool.fromEnvironment('PSY_BUGFX_RELEASE_155_PROBE');
const _programme = [
  {
    'game_id': 'puzzles',
    'game_route': '/games/puzzles',
    'mode': 'Galaxies',
    'settings': {'level': 1},
    'est_duration_sec': 45,
  },
  {
    'game_id': 'corsi',
    'game_route': '/games/corsi',
    'mode': 'forward',
    'settings': {'level': 1, 'startLen': 3},
    'est_duration_sec': 45,
  },
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Galaxies: WebView rejects one command, then native Skip retries exactly once',
    (t) async {
      final server = await AssetServer.startOfflineTest();
      addTearDown(server.stop);
      final build = await server.fingerprint();
      final day = DateTime.now().weekday % 7;
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_first_run_done': '1',
        'psygames_onboarding_picked_free': '1',
        'psygames_onboarding_picked_nzt48': '1',
        'psygames_embedded_build': build,
        'psygames_sound_enabled': 'false',
        'language': 'ru',
        'psygames_playlists_override': jsonEncode({
          'профили': {
            'nzt48': {
              'сетка': {
                '$day': {
                  if (!_release155)
                    'утро': {
                      '5': [
                        ..._programme,
                        ..._programme,
                        ..._programme,
                        ..._programme,
                      ],
                    },
                  'вечер': {'5': _programme},
                },
              },
            },
          },
        }),
      });
      final state = await SharedState.open();
      await L.load('ru');
      await LevelRules.load();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          // Isolate the historical transport test from the old broken
          // card reveal. The current app is exercised with normal motion.
          builder: _release155
              ? (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                )
              : null,
          home: HybridApp(state: state, server: server),
        ),
      );

      Future<void> waitFor(Finder finder) async {
        final until = DateTime.now().add(const Duration(seconds: 25));
        while (finder.evaluate().isEmpty && DateTime.now().isBefore(until)) {
          await t.pump(const Duration(milliseconds: 125));
        }
        expect(finder, findsOneWidget);
      }

      Future<Object?> js(String script) => HybridApp.runJs!.call(script);
      var hydrated = false;
      final limit = DateTime.now().add(const Duration(seconds: 45));
      while (!hydrated && DateTime.now().isBefore(limit)) {
        await t.pump(const Duration(milliseconds: 125));
        try {
          final ready = await HybridApp.runJs?.call(
            'Boolean(location.pathname==="/" && window.__psyReplace && window.__psyWarmupHost)',
          );
          hydrated = ready == true || ready == 'true';
        } on Exception {
          // The bundled WebView document can still be changing.
        }
      }
      expect(hydrated, isTrue);
      final picker = find
          .byKey(const Key('native-tab-/warmup-picker'))
          .hitTestable();
      await waitFor(picker);
      await t.tap(picker);
      if (!_release155) {
        final morning = find.byKey(const Key('warmup-card-morning'));
        await waitFor(morning.hitTestable());
        await t.tap(morning.hitTestable());
        await waitFor(find.byKey(const Key('workout-step-7')));
        final y = t.getTopLeft(morning).dy;
        for (final id in ['day', 'evening', 'night']) {
          expect(t.getTopLeft(find.byKey(Key('warmup-card-$id'))).dy, y);
        }
      }
      final evening = find.byKey(const Key('warmup-card-evening'));
      await waitFor(evening);
      await t.ensureVisible(evening);
      await t.tap(evening);
      await waitFor(
        find.byWidgetPredicate(
          (w) => w is WorkoutTimeGem && w.id == 'evening' && w.selected,
        ),
      );
      if (!_release155) {
        for (var n = 0; n < 6; n++) {
          await t.pump(const Duration(milliseconds: 45));
          expect(t.takeException(), isNull);
        }
        expect(find.byKey(const Key('workout-step-1')), findsOneWidget);
        expect(find.byKey(const Key('workout-step-2')), findsNothing);
        expect(find.byKey(const Key('warmup-details-morning')), findsNothing);
      }
      final start = find
          .byWidgetPredicate(
            (w) =>
                w is FilledButton &&
                w.key == const Key('warmup-picker-start') &&
                w.onPressed != null,
          )
          .hitTestable();
      await waitFor(start);
      await t.tap(start);
      await waitFor(find.byType(PuzzlesScreen));
      await waitFor(find.byKey(const Key('board')));
      final skip = find.byKey(const Key('warmup-skip-step')).hitTestable();
      await waitFor(skip);
      expect(GamePreset.str('mode'), 'Galaxies');
      final run = GamePreset.str('wuRun');
      final attempt = GamePreset.str('wuAttempt');
      expect(run, isNotEmpty);
      expect(attempt, isNotEmpty);

      // Controlled failure at the JS transport boundary. This does not claim
      // the real player's bridge had this fault. It makes both native versions
      // handle the exact same first rejection, then delegates to the real host.
      final installed = await js('''(() => {
      const host = window.__psyWarmupHost;
      if (!host || typeof host.skip !== 'function') return false;
      const original = host.skip;
      window.__psyBugfx155Calls = 0;
      host.skip = function(owner) {
        if (++window.__psyBugfx155Calls === 1) return false;
        return original.call(this, owner);
      };
      return true;
    })()''');
      expect(installed == true || installed == 'true', isTrue);
      final confirm = find.byKey(const Key('skip-step-confirm'));
      final error = find.byKey(const Key('skip-step-failed'));
      await t.tap(skip);
      await waitFor(confirm.hitTestable());
      await t.tap(confirm.hitTestable());
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(
        num.tryParse((await js('window.__psyBugfx155Calls')).toString()),
        1,
      );
      expect(GamePreset.str('wuStep'), '0');
      expect(GamePreset.str('wuAttempt'), attempt);
      expect(find.byType(PuzzlesScreen), findsOneWidget);
      expect(readSessions(state, const {}), isEmpty);
      if (_release155) {
        expect(error, findsNothing);
        expect(
          confirm,
          findsNothing,
          reason: 'release 155 drops the feedback on rejection',
        );
        await t.tap(skip);
      } else {
        await waitFor(error);
        expect(
          confirm,
          findsOneWidget,
          reason: 'recoverable refusal stays visible in the common dialog',
        );
      }
      await waitFor(confirm.hitTestable());
      await t.tap(confirm.hitTestable());
      final bridge = find
          .byKey(const Key('warmup-bridge-web-start'))
          .hitTestable();
      final next = find.byType(CorsiScreen);
      final advanceDeadline = DateTime.now().add(const Duration(seconds: 20));
      while (bridge.evaluate().isEmpty &&
          next.evaluate().isEmpty &&
          DateTime.now().isBefore(advanceDeadline)) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (bridge.evaluate().isNotEmpty) await t.tap(bridge);
      await waitFor(next);
      expect(
        num.tryParse((await js('window.__psyBugfx155Calls')).toString()),
        2,
      );
      expect(GamePreset.str('wuRun'), run);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(attempt));
      expect(readSessions(state, const {}), isEmpty);
      debugPrint(
        'BUGFX_RELEASE155 historical=$_release155 rejected=1 accepted=1 advance=1 scores=0 embedded=$build',
      );
      await t.pumpWidget(const SizedBox());
    },
  );
}

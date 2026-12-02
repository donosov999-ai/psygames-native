import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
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
    'game_id': 'word_pairs',
    'game_route': '/games/word-pairs',
    'mode': 'random',
    'settings': {'level': 1, 'pairCount': 4},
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

Finder _key(String s) => find.byKey(ValueKey(s));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final heldSave in [true, false]) {
    testWidgets(
      heldSave
          ? 'skip a visible Word Pairs result; reject the delayed old save'
          : 'saved Word Pairs result advances the workout exactly once',
      (t) async {
        final server = await AssetServer.startOfflineTest();
        addTearDown(server.stop);
        expect(await server.has('warmup-picker.html'), isTrue);
        final embeddedVersion = await server.fingerprint();
        final template = heldSave ? UiTemplate.aurora : UiTemplate.classic;
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'psygames_theme_override': 'light',
          uiTemplateKey: template.id,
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

        Future<void> waitFor(Finder finder) async {
          final end = DateTime.now().add(const Duration(seconds: 20));
          while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
            await t.pump(const Duration(milliseconds: 125));
          }
          expect(finder, findsOneWidget);
        }

        Future<Object?> js(String script) async {
          final run = HybridApp.runJs;
          if (run == null) return null;
          return await run(script).timeout(const Duration(seconds: 4));
        }

        bool accepted(Object? value) => value == true || value == 'true';
        Future<void> waitForJs(String condition) async {
          final end = DateTime.now().add(const Duration(seconds: 35));
          while (DateTime.now().isBefore(end)) {
            await t.pump(const Duration(milliseconds: 125));
            try {
              if (accepted(await js('Boolean($condition)'))) return;
            } on Exception {
              // WKWebView can reject an evaluation as it swaps a page.
            }
          }
          fail('condition not reached in the embedded WebView: $condition');
        }

        await t.pumpWidget(
          MaterialApp(
            builder: (_, child) => AppStatusBarStyle(child: child!),
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: template,
            ),
            home: HybridApp(state: state, server: server),
          ),
        );
        await waitForJs('location.pathname === "/" && window.__psyWarmupHost');
        final picker = _key('native-tab-/warmup-picker');
        await waitFor(picker);
        await t.tap(picker);
        final evening = _key('warmup-card-evening');
        await waitFor(evening);
        await t.ensureVisible(evening);
        await t.tap(evening);
        final start = find.byWidgetPredicate(
          (w) =>
              w is FilledButton &&
              w.key == const Key('warmup-picker-start') &&
              w.onPressed != null,
        );
        await waitFor(start);
        await t.tap(start);
        final wordPairs = find.byType(WordPairsScreen);
        await waitFor(wordPairs);
        await waitFor(_key('wp-check'));
        await t.pump(const Duration(milliseconds: 600));
        expect(GamePreset.str('wuStep'), '0');
        final run = GamePreset.str('wuRun');
        final attempt = GamePreset.str('wuAttempt');
        expect(run, isNotEmpty);
        expect(attempt, isNotEmpty);
        final skip = _key('warmup-skip-step');
        final pause = _key(
          template == UiTemplate.aurora ? 'game-pause' : 'warmup-footer-pause',
        );
        await waitFor(skip);
        await waitFor(pause);
        final skipCenter = t.getCenter(skip);
        final pauseCenter = t.getCenter(pause);
        if (heldSave) {
          final delayed = await js('''(function(){
            var original = window.__psySaveSession;
            if (typeof original !== 'function') return false;
            window.__bugfxWordPairsOriginal = original;
            window.__psySaveSession = function(payload) {
              window.__bugfxWordPairsDelayed = payload;
            };
            return true;
          })()''');
          expect(accepted(delayed), isTrue);
        }
        await t.tap(_key('wp-check'));
        await t.pump();
        final screen = t.state(wordPairs);
        final session = (screen as dynamic).session as WordPairsSession;
        for (final pair in session.pairs) {
          await t.tap(_key('wp-left-${pair.id}'));
          await t.pump();
          await t.tap(_key('wp-right-${pair.right}'));
          await t.pump();
        }

        final result = _key('level-result');
        await waitFor(result);
        expect(_key('level-result-next'), findsNothing);
        expect(_key('level-result-settings'), findsNothing);
        expect(_key('level-result-countdown'), findsNothing);
        expect((t.getCenter(skip) - skipCenter).distance, lessThan(.1));
        expect((t.getCenter(pause) - pauseCenter).distance, lessThan(.1));
        final next = find.byType(CorsiScreen);
        if (heldSave) {
          await waitForJs('window.__bugfxWordPairsDelayed');
          expect(readSessions(state, const {}), isEmpty);
          await t.tap(skip.hitTestable());
          await waitFor(_key('skip-step-stay'));
          await t.tap(_key('skip-step-stay'));
          await t.pump(const Duration(milliseconds: 400));
          expect(result, findsOneWidget);
          expect(GamePreset.str('wuAttempt'), attempt);
          await t.tap(skip.hitTestable());
          await waitFor(_key('skip-step-confirm'));
          await t.tap(_key('skip-step-confirm'));
        }

        final bridgeStart = _key('warmup-bridge-web-start').hitTestable();
        final end = DateTime.now().add(const Duration(seconds: 25));
        while (next.evaluate().isEmpty && DateTime.now().isBefore(end)) {
          expect(_key('skip-step-failed'), findsNothing);
          if (bridgeStart.evaluate().isNotEmpty) {
            await t.tap(bridgeStart);
          }
          await t.pump(const Duration(milliseconds: 125));
        }
        expect(next, findsOneWidget);
        await t.pump(const Duration(milliseconds: 700));
        expect(wordPairs, findsNothing);
        expect(GamePreset.str('wuRun'), run);
        expect(GamePreset.str('wuStep'), '1');
        expect(GamePreset.str('wuAttempt'), isNot(attempt));
        if (heldSave) {
          // The old delayed result must not award a session or change the next
          // owner after Skip. Deliver it through the real saved bridge handler.
          final sent = await js('''(function(){
            if (!window.__bugfxWordPairsDelayed || !window.__bugfxWordPairsOriginal) return false;
            window.__psySaveSession = window.__bugfxWordPairsOriginal;
            window.__psySaveSession(window.__bugfxWordPairsDelayed);
            return true;
          })()''');
          expect(accepted(sent), isTrue);
        }
        await t.pump(const Duration(seconds: 2));
        final rows = readSessions(state, const {});
        expect(rows.length, heldSave ? 0 : 1);
        if (!heldSave) {
          expect(rows.single['game_type'], 'word_pairs');
          expect(rows.single['warmup_id'], run);
        }
        expect(GamePreset.str('wuStep'), '1');
        expect(state.get(SharedState.levelKey('word_pairs', 'nzt48')), isNull);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
      },
    );
  }
}

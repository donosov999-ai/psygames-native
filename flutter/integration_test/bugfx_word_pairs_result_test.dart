import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/math_sprint/screen.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/compact_workout_art.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_progress.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prelude = [
  ('memory_matrix', '/games/memory-matrix'),
  ('spatial_span', '/games/spatial-span'),
  ('digit_span', '/games/digit-span'),
  ('hanoi', '/games/hanoi'),
  ('stroop', '/games/stroop'),
  ('schulte_table', '/games/schulte'),
];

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

const _sprintStep = {
  'game_id': 'math_sprint',
  'game_route': '/games/math-sprint',
  'settings': {'level': 1, 'duration': 30},
  'est_duration_sec': 35,
};

enum _Case { delayed, normal, complete }

Finder _key(String s) => find.byKey(ValueKey(s));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final scenario in _Case.values) {
    final heldSave = scenario == _Case.delayed;
    final complete = scenario == _Case.complete;
    testWidgets(
      switch (scenario) {
        _Case.delayed =>
          'skip Word Pairs on 7/8, reject stale save and finish from 8/8',
        _Case.normal =>
          'saved Word Pairs result advances the workout exactly once',
        _Case.complete =>
          'complete both workout steps with large text and one spoken route',
      },
      (t) async {
        final server = await AssetServer.startOfflineTest();
        addTearDown(server.stop);
        expect(await server.has('warmup-picker.html'), isTrue);
        final embeddedVersion = await server.fingerprint();
        final template = heldSave || complete
            ? UiTemplate.aurora
            : UiTemplate.classic;
        final slot = complete ? 'day' : 'evening';
        final startIndex = heldSave ? _prelude.length : 0;
        final steps = [
          if (heldSave)
            for (final (id, route) in _prelude)
              {
                'game_id': id,
                'game_route': route,
                'settings': {'level': 1},
                'est_duration_sec': 45,
              },
          _steps.first,
          complete ? _sprintStep : _steps.last,
        ];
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
                      (complete ? 'день' : 'вечер'): {'5': steps},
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
          while (finder.evaluate().length != 1 &&
              DateTime.now().isBefore(end)) {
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

        final skip = _key('warmup-skip-step');
        final confirm = _key('skip-step-confirm');
        final bridgeStart = _key('warmup-bridge-web-start').hitTestable();

        Future<void> waitForStep(
          int index, {
          String? sameRun,
          bool noStepCount = false,
          List<int> played = const [],
        }) async {
          final frame = find.byType(WarmupStepFrame);
          WarmupStepInfo? info() => frame.evaluate().length == 1
              ? t.widget<WarmupStepFrame>(frame).info.value
              : null;
          final end = DateTime.now().add(const Duration(seconds: 25));
          bool ready() {
            final native = info();
            return GamePreset.str('wuStep') == '$index' &&
                (sameRun == null || GamePreset.str('wuRun') == sameRun) &&
                frame.evaluate().length == 1 &&
                (noStepCount
                    ? (native?.total ?? 0) == 0
                    : native?.idx == index && native?.total == steps.length);
          }

          while (!ready() && DateTime.now().isBefore(end)) {
            expect(_key('skip-step-failed'), findsNothing);
            if (bridgeStart.evaluate().isNotEmpty) await t.tap(bridgeStart);
            await t.pump(const Duration(milliseconds: 125));
          }
          if (!ready()) {
            final native = info();
            final web = await js(
              'JSON.stringify({'
              'path:location.pathname,owner:window.__psyWarmupHost?.owner()})',
            );
            fail(
              'step $index of ${steps.length}; native=${native?.idx}/${native?.total} '
              'preset=${GamePreset.str('wuStep')} WebView=$web',
            );
          }
          expect(frame, findsOneWidget);
          await t.pump(const Duration(milliseconds: 450));
          final strip = find.byType(WarmupProgressStrip);
          if (noStepCount) {
            expect(strip, findsNothing);
          } else {
            final progress = info()!.progress!;
            expect(progress.active, index);
            expect(progress.total, steps.length);
            expect(progress.playedSteps, played);
            expect(progress.segments.take(index), [
              for (var i = 0; i < index; i++)
                played.contains(i)
                    ? WarmupSegmentState.played
                    : WarmupSegmentState.skipped,
            ]);
          }
        }

        Future<void> askSkip({
          bool last = false,
          bool twice = false,
          bool noStepCount = false,
        }) async {
          await waitFor(skip.hitTestable());
          await t.tap(skip.hitTestable());
          await waitFor(confirm);
          if (last || noStepCount) {
            expect(
              find.descendant(
                of: confirm,
                matching: find.text(
                  noStepCount ? L.t('skip') : L.t('warmupFinish'),
                ),
              ),
              findsOneWidget,
            );
          }
          final center = t.getCenter(confirm);
          await t.tapAt(center);
          if (twice) {
            await t.pump(const Duration(milliseconds: 45));
            await t.tapAt(center);
          }
        }

        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => AppStatusBarStyle(
              child: complete
                  ? MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: const TextScaler.linear(1.4)),
                      child: child!,
                    )
                  : child!,
            ),
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: template,
            ),
            home: HybridApp(state: state, server: server),
          ),
        );
        await waitForJs(
          'location.origin === ${jsonEncode(server.origin)} && '
          'location.pathname === "/" && window.__psyWarmupHost',
        );
        final picker = _key('native-tab-/warmup-picker');
        await waitFor(picker);
        await t.tap(picker);
        final slotCard = _key('warmup-card-$slot');
        await waitFor(slotCard);
        await t.ensureVisible(slotCard);
        await waitFor(slotCard.hitTestable());
        await t.tap(slotCard.hitTestable());
        final chosenSlot = find.byWidgetPredicate(
          (w) =>
              (w is WorkoutTimeGem && w.id == slot && w.selected) ||
              (w is Semantics &&
                  w.properties.selected == true &&
                  w.child?.key == ValueKey('warmup-card-$slot')),
        );
        try {
          await waitFor(chosenSlot);
        } on TestFailure {
          final slots = WarmupUi.picker.value?['slots'] as List?;
          fail(
            'slot $slot not selected: ${slots?.map((e) => [e['key'], e['off'], e['on']]).toList()}',
          );
        }
        final start = find.byWidgetPredicate(
          (w) =>
              w is FilledButton &&
              w.key == const Key('warmup-picker-start') &&
              w.onPressed != null,
        );
        await t.pump(const Duration(milliseconds: 450));
        await waitFor(start.hitTestable());
        if (heldSave) {
          // Withhold only display metadata for the first native step.
          // The real workout provider still validates and applies skip.
          final muted = await js('''(function(){
            var actual = window.__psyWarmupHost;
            if (!actual || typeof actual.info !== 'function') return false;
            Object.defineProperty(window, '__psyWarmupHost', {
              configurable: true,
              get: function() {
                if (!actual || actual.owner()?.step_idx > 0) return actual;
                return Object.assign({}, actual, {info: function() {
                  var o = actual.owner();
                  if (o && o.step_idx === 0) {
                    window.__bugfxMissingInfo = true;
                    return null;
                  }
                  return actual.info.apply(actual, arguments);
                }});
              },
              set: function(next) { actual = next; }
            });
            return true;
          })()''');
          expect(accepted(muted), isTrue);
        }
        await t.tap(start.hitTestable());
        await waitForStep(0, noStepCount: heldSave);
        if (heldSave) await waitForJs('window.__bugfxMissingInfo');
        final run = GamePreset.str('wuRun');
        expect(run, isNotEmpty);
        for (var index = 0; index < startIndex; index++) {
          final previous = GamePreset.str('wuAttempt');
          await askSkip(noStepCount: index == 0);
          await waitForStep(index + 1, sameRun: run);
          expect(GamePreset.str('wuAttempt'), isNot(previous));
        }
        final wordPairs = find.byType(WordPairsScreen);
        await waitFor(wordPairs);
        await waitFor(_key('wp-check'));
        await t.pump(const Duration(milliseconds: 600));
        expect(GamePreset.str('wuStep'), '$startIndex');
        final attempt = GamePreset.str('wuAttempt');
        expect(run, isNotEmpty);
        expect(attempt, isNotEmpty);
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
        final next = complete
            ? find.byType(MathSprintScreen)
            : find.byType(CorsiScreen);
        if (heldSave) {
          await waitForJs('window.__bugfxWordPairsDelayed');
          expect(readSessions(state, const {}), isEmpty);
          await t.tap(skip.hitTestable());
          await waitFor(_key('skip-step-stay'));
          await t.tap(_key('skip-step-stay'));
          await t.pump(const Duration(milliseconds: 400));
          expect(result, findsOneWidget);
          expect(GamePreset.str('wuAttempt'), attempt);
          await askSkip(twice: true);
        }

        await waitForStep(
          startIndex + 1,
          sameRun: run,
          played: heldSave ? [] : [0],
        );
        await waitFor(next);
        await t.pump(const Duration(milliseconds: 700));
        final track = t
            .widget<WarmupProgressStrip>(find.byType(WarmupProgressStrip))
            .progress;
        expect(track.segments.last, WarmupSegmentState.active);
        expect(
          track.segments.first,
          heldSave ? WarmupSegmentState.skipped : WarmupSegmentState.played,
        );
        expect(wordPairs, findsNothing);
        expect(GamePreset.str('wuRun'), run);
        expect(GamePreset.str('wuStep'), '${startIndex + 1}');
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
        expect(GamePreset.str('wuStep'), '${startIndex + 1}');
        expect(state.get(SharedState.levelKey('word_pairs', 'nzt48')), isNull);
        if (complete) {
          final route = find.byType(WarmupProgressStrip);
          final bounds = t.getRect(route);
          expect(bounds.height, GameProgressRail.height);
          expect(bounds.bottom, t.getRect(_key('game-field')).top);
          expect(
            find.descendant(of: route, matching: find.byType(Text)),
            findsNothing,
          );
          expect(
            find.byType(GameTimeStrip),
            findsNothing,
            reason: 'exercise time must not replace the two-step workout route',
          );
          await waitFor(_key('клавиша1').hitTestable());

          final semantics = t.ensureSemantics();
          try {
            await t.pump();
            final node = t.getSemantics(route).getSemanticsData();
            expect(node.label, contains(L.t('complexWarmup')));
            expect(node.value, contains('2/2'));
            expect(node.value, contains('${L.t('bridgeJustPlayed')}: 1'));
            expect(node.value, contains('${L.t('mtMissed')}: 0'));
          } finally {
            semantics.dispose();
          }

          for (var i = 0; i < sprintCorrectToPass; i++) {
            final question = t.widget<Text>(_key('задача')).data!;
            final terms = RegExp(r'^(\d+) ([-+−]) (\d+) = \?$')
                .firstMatch(question);
            expect(
              terms,
              isNotNull,
              reason: 'first-level addition/subtraction: $question',
            );
            final a = int.parse(terms!.group(1)!);
            final b = int.parse(terms.group(3)!);
            final answer = terms.group(2) == '+' ? a + b : a - b;
            for (final digit in answer.toString().split('')) {
              await t.tap(_key('клавиша$digit').hitTestable());
              await t.pump();
            }
            await t.pump(const Duration(milliseconds: 650));
          }
          expect(
            find.text('$sprintCorrectToPass/$sprintCorrectToPass'),
            findsOneWidget,
          );
          await t.pump(const Duration(seconds: 23));
          await waitFor(_key('warmup-complete-hero'));
          final until = DateTime.now().add(const Duration(seconds: 10));
          while (state.get('psygames_warmup_history') == null &&
              DateTime.now().isBefore(until)) {
            await t.pump(const Duration(milliseconds: 125));
          }
          final history =
              jsonDecode(state.get('psygames_warmup_history') ?? '[]') as List;
          expect(history, hasLength(1));
          expect(history.single, containsPair('completed', true));
          expect(history.single, containsPair('steps_total', 2));
          expect(history.single, containsPair('steps_done', 2));
          final played = readSessions(state, const {});
          expect(
            played.map((s) => s['game_type']),
            unorderedEquals(['word_pairs', 'math_sprint']),
          );
          expect(played.every((s) => s['warmup_id'] == run), isTrue);
          expect(
            state.get(SharedState.levelKey('math_sprint', 'nzt48')),
            isNull,
          );
          await waitForJs('!window.__psyWarmupHost.owner()');
        }
        if (heldSave) {
          await askSkip(last: true);
          await waitFor(_key('warmup-complete-hero'));
          final until = DateTime.now().add(const Duration(seconds: 10));
          while (state.get('psygames_warmup_history') == null &&
              DateTime.now().isBefore(until)) {
            await t.pump(const Duration(milliseconds: 125));
          }
          final history =
              jsonDecode(state.get('psygames_warmup_history') ?? '[]') as List;
          expect(history, hasLength(1));
          expect(history.single, containsPair('completed', false));
          expect(history.single, containsPair('steps_total', 8));
          expect(history.single, containsPair('steps_done', 0));
          expect(history.single, containsPair('total_score', 0));
          expect(readSessions(state, const {}), isEmpty);
          await waitForJs('!window.__psyWarmupHost.owner()');
        }
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
      },
    );
  }
}

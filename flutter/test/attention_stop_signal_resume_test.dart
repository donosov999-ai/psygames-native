import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/stop_signal/model.dart';
import 'package:psygames_flutter/games/stop_signal/screen.dart';
import 'package:psygames_flutter/games/stop_signal/trail_replay.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Stop Signal preserves cue timing and adaptation without writing personal SSD',
    (tester) async {
      const level = 4;
      const route = '/games/stop-signal';
      const profile = 'stop-trail';
      const personal = 'psygames_stop_signal_level_$profile';
      const host = 'psygames_attention_trail_level_$profile';
      GamePreset.clear();
      LevelRules.debugSetTable({});
      final oldDelay = LevelTransition.closeDelay;
      final oldResolve = LevelTransition.resolve;
      final oldSink = SessionReport.sink;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() {
        LevelTransition.closeDelay = oldDelay;
        LevelTransition.resolve = oldResolve;
        SessionReport.sink = oldSink;
        LevelRules.debugSetTable(null);
        GamePreset.clear();
      });
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere(
        (s) => s.key == '$route|regular|$level',
      );
      expect(index, greaterThan(0));
      final personalLadder = serializeLadder(
        const LadderState(
          ssdMs: 600,
          trials: [
            StopSignalTrial(
              isStop: true,
              ssdMs: 550,
              goWindowMs: 1100,
              rtMs: 259,
            ),
          ],
        ),
      );
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_sound_enabled': 'false',
        personal: '8',
        host: '${index + 1}',
        ladderKey: personalLadder,
      });
      final state = await SharedState.open();
      await L.load('ru');
      final reports = <Map>[];
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      final params = StopSignalLevel.of(level);
      final seed = List.generate(256, (i) => i + 1).firstWhere((seed) {
        final draws = stopSignalSchedule(params, Random(seed));
        return draws.first.isStop && draws[1].isStop && !draws[2].isStop;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => StopSignalScreen(
              state: s,
              rnd: Random(launch++ == 0 ? seed : 500 + launch),
            )
          : null;
      final screen = find.byType(StopSignalScreen);
      final field = find.byKey(const Key('stopsignal-field'));
      final go = find.byKey(const Key('stopsignal-go'));
      final stop = find.byKey(const Key('stopsignal-stop'));
      final failed = find.byKey(const Key('stopsignal-failed'));
      final inhibited = find.byKey(const Key('stopsignal-inhibited'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 20 && field.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(field, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 9));
        expect(screen, findsNothing);
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
        expect(state.get(ladderKey), personalLadder);
      }

      const feedbackMs = stopSignalFeedbackMs;
      final gapMs = feedbackMs + params.interTrialMs;
      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final initial = checkpoint();
      expect(initial['startSsd'], ssdStartMs);
      expect(initial['stage'], 'fixation');
      final oracle = restoreStopSignal(
        initial,
        level,
        feedbackMs,
        gameNow,
      )!.game;
      await tester.pump(
        Duration(milliseconds: (initial['remainingMs'] as int) + 35),
      );
      expect(go, findsOneWidget);
      expect(stop, findsNothing);
      await leave();
      final awaitingStop = checkpoint();
      expect(awaitingStop['stage'], 'beforeStop');
      expect(awaitingStop['remainingMs'], inInclusiveRange(190, 215));
      await start();
      expect(go, findsOneWidget);
      expect(stop, findsNothing);
      await tester.pump(const Duration(milliseconds: 45));
      await tester.tap(field);
      await tester.pump();
      expect(failed, findsOneWidget);
      final reaction = (checkpoint()['taps'] as List).single as int;
      expect(reaction, inInclusiveRange(80, 110));
      oracle.showGo();
      expect(oracle.press(elapsedMs: reaction), StopOutcome.failedStop);
      expect(oracle.ssdMs, ssdStartMs - ssdStepMs);
      await leave();
      final priorResult = checkpoint();
      expect(priorResult['stage'], 'feedback');
      await start();
      expect(failed, findsOneWidget);
      await tester.tap(field);
      await tester.pump();
      expect(checkpoint()['taps'], [reaction]);
      await tester.pump(
        Duration(milliseconds: (priorResult['remainingMs'] as int) + 5),
      );
      expect(failed, findsNothing);

      oracle.nextTrial();
      await tester.pump(Duration(milliseconds: oracle.fixationMs + 10));
      expect(go, findsOneWidget);
      expect(stop, findsNothing);
      final beforeCue = checkpoint()['remainingMs'] as int;
      expect(beforeCue, inInclusiveRange(180, 200));
      await tester.pump(Duration(milliseconds: beforeCue - 50));
      expect(stop, findsNothing);
      await tester.pump(const Duration(milliseconds: 65));
      expect(stop, findsOneWidget);
      await leave();
      final seenStop = checkpoint();
      expect(seenStop['stage'], 'response');
      expect(seenStop['stopVisible'], isTrue);
      expect(seenStop['schedule'], initial['schedule']);
      await start();
      expect(stop, findsOneWidget);
      final remaining = seenStop['remainingMs'] as int;
      await tester.pump(Duration(milliseconds: remaining - 75));
      expect(inhibited, findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(inhibited, findsOneWidget);
      oracle.showGo();
      oracle.showStop();
      expect(oracle.closeTrial(), StopOutcome.inhibited);
      expect(oracle.ssdMs, ssdStartMs);
      await tester.pump(Duration(milliseconds: gapMs + 5));

      while (oracle.nextTrial()) {
        await tester.pump(Duration(milliseconds: oracle.fixationMs + 5));
        expect(go, findsOneWidget);
        oracle.showGo();
        if (oracle.isStopTrial) {
          await tester.pump(Duration(milliseconds: params.goWindowMs + 5));
          oracle.closeTrial();
          expect(inhibited, findsOneWidget);
        } else {
          await tester.tap(field);
          await tester.pump();
          final rt = (checkpoint()['taps'] as List).last as int;
          oracle.press(elapsedMs: rt);
        }
        await tester.pump(Duration(milliseconds: gapMs + 5));
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'stop_signal');
      expect(reports.single['errors'], 1);
      expect(reports.single['score'], oracle.score);
      expect(
        reports.single['details'],
        allOf(
          containsPair('ssd_ms', oracle.ssdMs),
          containsPair('n_trials', params.trials),
          containsPair('correct_stops', oracle.inhibited),
          containsPair('pool_trials', params.trials),
        ),
      );
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '8');
      expect(state.get(ladderKey), personalLadder);
      expect(
        state.snapshot().keys.where(
          (k) => k.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

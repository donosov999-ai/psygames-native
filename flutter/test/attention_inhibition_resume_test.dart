import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/inhibition/model.dart';
import 'package:psygames_flutter/games/inhibition/screen.dart';
import 'package:psygames_flutter/games/inhibition/trail_replay.dart';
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
    'mixed Inhibition resumes its alternating cue, deadline and answer',
    (tester) async {
      const level = 4;
      const route = '/games/inhibition?mode=mixed';
      const mode = SubMode.mixed;
      const profile = 'inhibition-trail';
      const personal = 'psygames_inhibition_level_$profile';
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
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_sound_enabled': 'false',
        personal: '8',
        host: '${index + 1}',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final reports = <Map>[];
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      final params = InhibitionLevel.of(level);
      final seed = List.generate(64, (i) => i + 1).firstWhere((seed) {
        final draws = inhibitionSchedule(params, mode, Random(seed));
        return draws.first.gng == GngStim.go && draws[1].stop == true;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => InhibitionScreen(
              state: s,
              rnd: Random(launch++ == 0 ? seed : 500 + launch),
            )
          : null;
      final screen = find.byType(InhibitionScreen);
      final press = find.byKey(const Key('inhibition-press'));
      final gngGo = find.byKey(const Key('inhibition-gng-go'));
      final gngHold = find.byKey(const Key('inhibition-gng-nogo'));
      final ssGo = find.byKey(const Key('inhibition-ss-go'));
      final ssStop = find.byKey(const Key('inhibition-ss-stop'));
      final hit = find.byKey(const Key('inhibition-hit'));
      final held = find.byKey(const Key('inhibition-held'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 20 && press.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(press, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 9));
        expect(screen, findsNothing);
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
      }

      Future<void> tap() async {
        await tester.tap(press);
        await tester.pump();
      }

      Future<void> nearEnd(Map<String, Object?> saved) => tester.pump(
        Duration(milliseconds: (saved['remainingMs'] as int) - 65),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      expect(gngGo, findsOneWidget);
      final initial = checkpoint();
      expect(initial['mode'], 'mixed');
      final oracle = restoreInhibition(
        initial,
        level,
        mode,
        inhibitionFeedbackMs,
        gameNow,
      )!.game;
      await tester.pump(const Duration(milliseconds: 150));
      await leave();
      final waiting = checkpoint();
      await start();
      expect(gngGo, findsOneWidget);
      expect(waiting['stage'], 'response');
      expect(waiting['remainingMs'], lessThan(params.goWindowMs - 140));
      await tap();
      expect(hit, findsOneWidget);
      final rt = (checkpoint()['taps'] as List).single as int;
      expect(rt, inInclusiveRange(150, 210));
      expect(oracle.press(elapsedMs: rt), InhibitionOutcome.hit);
      await leave();
      final feedback = checkpoint();
      await start();
      expect(hit, findsOneWidget);
      await tap();
      expect(checkpoint()['taps'], [rt]);
      await nearEnd(feedback);
      expect(hit, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 95));
      expect(hit, findsNothing);
      oracle.nextTrial();
      expect(oracle.kind, TrialKind.ss);

      await leave();
      final fixation = checkpoint();
      expect(fixation['stage'], 'fixation');
      await start();
      await tap();
      expect(checkpoint()['taps'], [rt]);
      await nearEnd(fixation);
      expect(ssGo, findsNothing);
      await tester.pump(const Duration(milliseconds: 95));
      expect(ssGo, findsOneWidget);
      expect(ssStop, findsNothing);
      await leave();
      final beforeStop = checkpoint();
      expect(beforeStop['stage'], 'beforeStop');
      await start();
      expect(ssGo, findsOneWidget);
      await nearEnd(beforeStop);
      expect(ssStop, findsNothing);
      await tester.pump(const Duration(milliseconds: 95));
      expect(ssStop, findsOneWidget);
      await leave();
      final visibleStop = checkpoint();
      expect(visibleStop['stage'], 'response');
      expect(visibleStop['schedule'], initial['schedule']);
      await start();
      expect(ssStop, findsOneWidget);
      await nearEnd(visibleStop);
      expect(ssStop, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 95));
      expect(held, findsOneWidget);
      expect(oracle.timeout(), InhibitionOutcome.correctReject);
      await tester.pump(const Duration(milliseconds: inhibitionFeedbackMs + 5));

      while (oracle.nextTrial()) {
        final isGng = oracle.kind == TrialKind.gng;
        if (!isGng) {
          await tester.pump(Duration(milliseconds: oracle.fixationMs() + 5));
          expect(ssGo, findsOneWidget);
          oracle.showSsGo();
        } else {
          expect(
            oracle.gngStim == GngStim.go ? gngGo : gngHold,
            findsOneWidget,
          );
        }
        final shouldPress = isGng
            ? oracle.gngStim == GngStim.go
            : !oracle.isStopTrial;
        if (shouldPress) {
          await tap();
          final playedRt = (checkpoint()['taps'] as List).last as int;
          oracle.press(elapsedMs: playedRt);
        } else {
          await tester.pump(Duration(milliseconds: params.goWindowMs + 5));
          oracle.timeout();
        }
        final gap = isGng ? oracle.gngGapMs() : inhibitionFeedbackMs;
        await tester.pump(Duration(milliseconds: gap + 5));
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'inhibition');
      expect(reports.single['mode'], 'mixed');
      expect(reports.single['errors'], 0);
      expect(reports.single['score'], oracle.score);
      expect(
        reports.single['details'],
        allOf(
          containsPair('inhibition_commission', 0),
          containsPair('ssd_ms', params.ssdMs),
          containsPair('avgRT', oracle.meanRtMs),
        ),
      );
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '8');
      expect(
        state.snapshot().keys.where(
          (k) => k.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

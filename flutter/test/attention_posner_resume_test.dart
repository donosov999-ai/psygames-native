import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/posner/model.dart';
import 'package:psygames_flutter/games/posner/screen.dart';
import 'package:psygames_flutter/games/posner/trail_replay.dart';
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
    'Posner resumes an invalid cue and keeps correct target reaction time',
    (tester) async {
      const level = 4;
      const route = '/games/posner';
      const profile = 'posner-trail';
      const personal = 'psygames_posner_level_$profile';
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
      final params = PosnerLevel.of(level);
      final seed = List.generate(64, (i) => i + 1).firstWhere((seed) {
        final draws = posnerSchedule(params, Random(seed));
        return draws.first.trial.validity == CueValidity.invalid &&
            draws[1].trial.validity == CueValidity.valid;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => PosnerScreen(
              state: s,
              rnd: Random(launch++ == 0 ? seed : 500 + launch),
            )
          : null;
      final screen = find.byType(PosnerScreen);
      final boxes = find.byType(PosnerBoxes);
      final hit = find.byKey(const Key('posner-hit'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 20 && boxes.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(boxes, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 9));
        expect(screen, findsNothing);
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
      }

      Future<void> tap(PosnerSide side) async {
        await tester.tap(find.byKey(Key('posner-answer-${side.name}')));
        await tester.pump();
      }

      PosnerBoxes field() => tester.widget<PosnerBoxes>(boxes);
      Future<void> until(Map<String, Object?> saved, int offset) => tester.pump(
        Duration(milliseconds: (saved['remainingMs'] as int) + offset),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final initial = checkpoint();
      final oracle = restorePosner(
        initial,
        level,
        posnerCueMs,
        posnerFeedbackMs,
        gameNow,
      )!.game;
      await until(initial, 15);
      final targetSide = oracle.trial!.targetSide;
      final cueSide = oracle.trial!.cueDir!;
      expect(cueSide, isNot(targetSide));
      expect(field().trial!.cueDir, cueSide);
      expect(field().cueShown, isTrue);
      expect(field().targetShown, isFalse);
      await leave();
      final showingCue = checkpoint();
      expect(showingCue['stage'], 'cue');
      await start();
      expect(field().cueShown, isTrue);
      expect(field().trial!.cueDir, cueSide);
      await until(showingCue, -35);
      expect(field().cueShown, isTrue);
      await tester.pump(const Duration(milliseconds: 55));
      expect(field().cueShown, isFalse);
      expect(field().targetShown, isFalse);

      await leave();
      final blank = checkpoint();
      expect(blank['stage'], 'blank');
      await start();
      expect(field().cueShown, isFalse);
      expect(field().targetShown, isFalse);
      await until(blank, -45);
      expect(field().targetShown, isFalse);
      await tester.pump(const Duration(milliseconds: 75));
      expect(field().targetShown, isTrue);
      expect(field().trial!.targetSide, targetSide);
      await tester.pump(const Duration(milliseconds: 115));
      await leave();
      final visible = checkpoint();
      expect(visible['stage'], 'response');
      expect(visible['schedule'], initial['schedule']);
      await start();
      expect(field().trial!.targetSide, targetSide);
      expect(field().targetShown, isTrue);
      await tester.pump(const Duration(milliseconds: 60));
      await tap(targetSide);
      expect(hit, findsOneWidget);
      final rt = ((checkpoint()['taps'] as List).single as List).last as int;
      expect(rt, inInclusiveRange(190, 260));
      oracle.showTarget();
      expect(oracle.answer(targetSide, elapsedMs: rt), PosnerOutcome.hit);
      await leave();
      final feedback = checkpoint();
      expect(feedback['stage'], 'feedback');
      await start();
      expect(hit, findsOneWidget);
      await tap(cueSide);
      expect(hit, findsOneWidget);
      expect(checkpoint()['taps'], feedback['taps']);
      await until(feedback, 15);

      while (oracle.nextTrial()) {
        await tester.pump(
          Duration(
            milliseconds: oracle.cueDelayMs + posnerCueMs + oracle.soaMs + 65,
          ),
        );
        expect(field().targetShown, isTrue);
        final side = oracle.trial!.targetSide;
        expect(field().trial!.targetSide, side);
        await tap(side);
        final playedRt =
            ((checkpoint()['taps'] as List).last as List).last as int;
        oracle.showTarget();
        oracle.answer(side, elapsedMs: playedRt);
        await tester.pump(const Duration(milliseconds: posnerFeedbackMs + 5));
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'posner');
      expect(reports.single['errors'], 0);
      expect(reports.single['score'], oracle.score);
      expect(
        reports.single['details'],
        allOf(
          containsPair('mean_rt', oracle.meanRtMs),
          containsPair('validity_effect_ms', oracle.validityEffectMs),
          containsPair('n_trials', params.trials),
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

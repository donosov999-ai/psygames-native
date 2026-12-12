import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/ant/model.dart';
import 'package:psygames_flutter/games/ant/screen.dart';
import 'package:psygames_flutter/games/ant/trail_replay.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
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
    'ANT preserves spatial cues and the longer blank interval on no-cue trials',
    (tester) async {
      const level = 4;
      const route = '/games/ant';
      const profile = 'ant-trail';
      const personal = 'psygames_ant_level_$profile';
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
      final params = AntLevel.of(level);
      final seed = List.generate(256, (i) => i + 1).firstWhere((seed) {
        final draws = antSchedule(params, Random(seed));
        return draws.first.trial.cue == CueType.spatial &&
            draws[1].trial.cue == CueType.none &&
            draws.map((d) => d.trial.cue).toSet().length ==
                CueType.values.length &&
            draws.map((d) => d.trial.cong).toSet().length ==
                Congruence.values.length;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => AntScreen(
              state: s,
              rnd: Random(launch++ == 0 ? seed : 500 + launch),
            )
          : null;
      final screen = find.byType(AntScreen);
      final fieldFinder = find.byType(AntField);
      final left = find.byKey(const Key('ant-answer-left'));
      final hit = find.byKey(const Key('ant-hit'));
      AntField field() => tester.widget<AntField>(fieldFinder);

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 20 && left.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(left, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 9));
        expect(screen, findsNothing);
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
      }

      Future<void> until(Map<String, Object?> saved, int offset) => tester.pump(
        Duration(milliseconds: (saved['remainingMs'] as int) + offset),
      );

      Future<void> answer(AntGame oracle) async {
        final dir = oracle.trial!.dir;
        expect(field().trial.dir, dir);
        await tester.tap(find.byKey(Key('ant-answer-${dir.name}')));
        await tester.pump();
        expect(hit, findsOneWidget);
        final rt = ((checkpoint()['taps'] as List).last as List).last as int;
        oracle.showTarget();
        expect(oracle.answer(dir, elapsedMs: rt), AntOutcome.hit);
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final initial = checkpoint();
      final oracle = restoreAnt(initial, level, antFeedbackMs, gameNow)!.game;
      await until(initial, 10);
      expect(field().cueVisible, isTrue);
      expect(field().trial.cue, CueType.spatial);
      final position = field().trial.pos;
      expect(find.byKey(Key('ant-cue-${position.name}')), findsOneWidget);
      await leave();
      final cue = checkpoint();
      expect(cue['stage'], 'cue');
      await start();
      expect(field().trial.pos, position);
      expect(field().cueVisible, isTrue);
      await until(cue, -35);
      expect(field().cueVisible, isTrue);
      await tester.pump(const Duration(milliseconds: 60));
      expect(field().cueVisible, isFalse);
      expect(field().targetShown, isFalse);

      await leave();
      final beforeTarget = checkpoint();
      expect(beforeTarget['stage'], 'blank');
      await start();
      await until(beforeTarget, -55);
      expect(field().targetShown, isFalse);
      await tester.pump(const Duration(milliseconds: 90));
      expect(field().targetShown, isTrue);
      expect(field().trial.pos, position);
      await tester.pump(const Duration(milliseconds: 115));
      await leave();
      final response = checkpoint();
      expect(response['stage'], 'response');
      await start();
      expect(field().targetShown, isTrue);
      expect(checkpoint()['schedule'], initial['schedule']);
      await tester.pump(const Duration(milliseconds: 65));
      await answer(oracle);
      expect(oracle.records.single.rt, inInclusiveRange(190, 270));
      await leave();
      final feedback = checkpoint();
      await start();
      expect(hit, findsOneWidget);
      await until(feedback, 15);

      oracle.nextTrial();
      expect(oracle.trial!.cue, CueType.none);
      await tester.pump(Duration(milliseconds: oracle.preDelayMs() + 5));
      expect(checkpoint()['stage'], 'blank');
      expect(checkpoint()['remainingMs'], greaterThanOrEqualTo(390));
      expect(field().cueVisible, isFalse);
      await leave();
      final noCue = checkpoint();
      await start();
      await until(noCue, -55);
      expect(field().targetShown, isFalse);
      expect(field().cueVisible, isFalse);
      await tester.pump(const Duration(milliseconds: 90));
      expect(field().targetShown, isTrue);
      await answer(oracle);
      await tester.pump(const Duration(milliseconds: antFeedbackMs + 5));

      while (oracle.nextTrial()) {
        final cue = oracle.trial!.cue;
        final delay =
            oracle.preDelayMs() +
            oracle.blankMs(cue) +
            (cue == CueType.none ? 0 : AntGame.cueMs);
        await tester.pump(Duration(milliseconds: delay + 65));
        expect(field().targetShown, isTrue);
        await answer(oracle);
        await tester.pump(const Duration(milliseconds: antFeedbackMs + 5));
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'ant');
      expect(reports.single['errors'], 0);
      expect(reports.single['score'], oracle.hits * 10);
      expect(
        reports.single['details'],
        allOf(
          containsPair('mean_rt', oracle.meanRtMs),
          containsPair('alerting_ms', oracle.networks.alertingMs),
          containsPair('orienting_ms', oracle.networks.orientingMs),
          containsPair('executive_ms', oracle.networks.executiveMs),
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

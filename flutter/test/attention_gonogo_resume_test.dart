import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/gonogo/model.dart';
import 'package:psygames_flutter/games/gonogo/screen.dart';
import 'package:psygames_flutter/games/gonogo/trail_replay.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Go/No-go restores the same stimulus, reply and inter-trial clock',
    (tester) async {
      const level = 4;
      const route = '/games/go-no-go';
      const profile = 'gonogo-trail';
      const personal = 'psygames_go_no_go_level_$profile';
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
      final params = GoNoGoLevel.of(level);
      final firstSeed = List.generate(64, (i) => i + 1).firstWhere((seed) {
        final draws = goNoGoSchedule(params, Random(seed));
        return draws.first.stimulus == GoNoGoStim.go &&
            draws[1].stimulus == GoNoGoStim.nogo;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => GoNoGoScreen(
              state: s,
              rnd: Random(launch++ == 0 ? firstSeed : 200 + launch),
            )
          : null;
      final screen = find.byType(GoNoGoScreen);
      final field = find.byKey(const Key('gonogo-field'));
      final circle = find.byKey(const Key('gonogo-go'));
      final square = find.byKey(const Key('gonogo-nogo'));
      final hit = find.byKey(const Key('gonogo-hit'));
      final miss = find.byKey(const Key('gonogo-miss'));
      final alarm = find.byKey(const Key('gonogo-false-alarm'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 15 && field.evaluate().isEmpty; i++) {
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
      }

      String hud(String label) {
        final shell = tester.widget<GameShell>(
          find.descendant(of: screen, matching: find.byType(GameShell)),
        );
        return shell.hud.singleWhere((h) => h.label == L.t(label)).value;
      }

      Future<void> crossDeadline(
        Map<String, Object?> saved,
        Finder before,
      ) async {
        final remaining = saved['remainingMs'] as int;
        expect(remaining, greaterThan(100));
        await tester.pump(Duration(milliseconds: remaining - 90));
        expect(before, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 125));
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final original = checkpoint();
      final oracle = restoreGoNoGo(
        original,
        level,
        gonogoFirstDelayMs,
        gameNow,
      )!.game;
      await tester.pump(const Duration(milliseconds: 160));
      await leave();
      final waiting = checkpoint();
      expect(waiting['stage'], 'firstDelay');
      expect(waiting['remainingMs'], inInclusiveRange(550, 640));
      await start();
      expect(circle, findsNothing);
      final firstGap = waiting['remainingMs'] as int;
      await tester.pump(Duration(milliseconds: firstGap - 90));
      expect(circle, findsNothing);
      await tester.pump(const Duration(milliseconds: 125));
      expect(circle, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 115));
      await leave();
      final unanswered = checkpoint();
      expect(unanswered['stage'], 'window');
      expect(unanswered['remainingMs'], lessThan(params.windowMs - 100));
      expect(unanswered['pendingTapMs'], isNull);
      await start();
      expect(circle, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(field);
      await tester.pump();
      expect(hit, findsOneWidget);
      expect(hud('hud_correct'), '1');
      final tappedAt = checkpoint()['pendingTapMs'] as int;
      expect(tappedAt, inInclusiveRange(190, 310));
      oracle.nextTrial();
      oracle.respond(elapsedMs: tappedAt);

      await leave();
      final answered = checkpoint();
      expect(answered['pendingTapMs'], tappedAt);
      await start();
      expect(hit, findsOneWidget);
      expect(hud('reaction'), '$tappedAt');
      await tester.tap(field);
      await tester.pump();
      expect(hud('hud_correct'), '1');
      await crossDeadline(answered, circle);
      expect(circle, findsNothing);
      expect(hit, findsOneWidget);
      expect(miss, findsNothing);
      oracle.closeTrial();

      await leave();
      final between = checkpoint();
      expect(between['stage'], 'gap');
      expect(between['closedTaps'], [tappedAt]);
      await start();
      expect(hit, findsOneWidget);
      await crossDeadline(between, hit);
      expect(square, findsOneWidget);
      expect(checkpoint()['schedule'], original['schedule']);

      for (var i = 1; i < params.trials; i++) {
        oracle.nextTrial();
        if (oracle.stimulus == GoNoGoStim.go) {
          expect(circle, findsOneWidget);
          await tester.tap(field);
          await tester.pump();
          oracle.respond(elapsedMs: checkpoint()['pendingTapMs'] as int);
        } else {
          expect(square, findsOneWidget);
        }
        await tester.pump(Duration(milliseconds: params.windowMs + 5));
        final outcome = oracle.closeTrial();
        expect(
          outcome,
          anyOf(GoNoGoOutcome.hit, GoNoGoOutcome.correctRejection),
        );
        expect(alarm, findsNothing);
        expect(miss, findsNothing);
        await tester.pump(Duration(milliseconds: oracle.itiMs + 5));
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'go_no_go');
      expect(reports.single['errors'], 0);
      expect(reports.single['score'], oracle.score);
      expect(
        reports.single['details'],
        allOf(
          containsPair('avgRT', oracle.meanRtMs),
          containsPair('n_trials', params.trials),
          containsPair('correctRej', oracle.correctRejections),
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

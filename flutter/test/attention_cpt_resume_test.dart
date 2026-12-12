import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/cpt/model.dart';
import 'package:psygames_flutter/games/cpt/screen.dart';
import 'package:psygames_flutter/games/cpt/trail_replay.dart';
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
    'CPT restores AX context and accepts one response after the letter is hidden',
    (tester) async {
      const level = 13;
      const route = '/games/cpt';
      const profile = 'cpt-trail';
      const personal = 'psygames_cpt_level_$profile';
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
      final params = CptLevel.of(level);
      expect(params.mode, CptMode.ax);
      expect(params.colorRule, isTrue);
      final seed = List.generate(256, (i) => i + 1).firstWhere((seed) {
        final draws = cptSchedule(level, params.durationSec, Random(seed));
        return draws.first.stimulus.letter == 'A' &&
            draws[1].stimulus.isTarget &&
            draws
                    .skip(2)
                    .take(30)
                    .where((draw) => draw.stimulus.isTarget)
                    .length >=
                5;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => CptScreen(
              state: s,
              rnd: Random(launch++ == 0 ? seed : 500 + launch),
            )
          : null;
      final screen = find.byType(CptScreen);
      final button = find.byKey(const Key('cpt-tap'));
      final blank = find.byKey(const Key('cpt-blank'));
      final right = find.byKey(const Key('cpt-right'));
      Finder letter(String name, String color) =>
          find.byKey(Key('cpt-letter-$name-$color'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 20 && button.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(button, findsOneWidget);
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

      Future<void> tap() async {
        await tester.tap(button);
        await tester.pump();
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final initial = checkpoint();
      final deck = (initial['schedule'] as List).cast<List>();
      final oracle = restoreCpt(
        initial,
        level,
        params.durationSec,
        220,
        gameNow,
      )!.game;
      await until(initial, 25);
      final a = letter('A', StimColor.values[deck.first[1] as int].name);
      expect(a, findsOneWidget);
      await leave();
      final visibleA = checkpoint();
      expect(visibleA['stage'], 'visible');
      await start();
      expect(a, findsOneWidget);
      await until(visibleA, -55);
      expect(a, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 90));
      expect(blank, findsOneWidget);
      await until(checkpoint(), 15);
      expect(checkpoint()['closedTaps'], [null]);
      oracle.showNext();
      oracle.closeTrial();

      await leave();
      final between = checkpoint();
      expect(between['stage'], 'gap');
      await start();
      await until(between, 10);
      final target = letter(params.target, 'red');
      expect(target, findsOneWidget);
      expect(checkpoint()['schedule'], deck);
      await until(checkpoint(), 20);
      expect(blank, findsOneWidget);
      expect(target, findsNothing);
      await leave();
      final hiddenTarget = checkpoint();
      expect(hiddenTarget['stage'], 'response');
      expect(hiddenTarget['pendingTapMs'], isNull);
      await start();
      expect(target, findsNothing);
      expect(
        checkpoint()['elapsedMs'],
        lessThan((hiddenTarget['elapsedMs'] as int) + 60),
      );
      await tester.pump(const Duration(milliseconds: 45));
      await tap();
      expect(right, findsOneWidget);
      final reacted = checkpoint()['pendingTapMs'] as int;
      expect(reacted, inInclusiveRange(310, 410));
      expect(oracle.showNext().isTarget, isTrue);
      oracle.tap(elapsedMs: reacted);
      await leave();
      final responded = checkpoint();
      await start();
      expect(right, findsOneWidget);
      await tap();
      expect(checkpoint()['pendingTapMs'], reacted);
      expect(target, findsNothing);
      await until(responded, 10);
      expect(checkpoint()['closedTaps'], [null, reacted]);
      oracle.closeTrial();

      for (var i = 2; i < deck.length && reports.isEmpty; i++) {
        final own = oracle.showNext();
        await until(checkpoint(), 5);
        expect(letter(own.letter, own.color.name), findsOneWidget);
        if (own.isTarget) {
          await tester.pump(const Duration(milliseconds: 75));
          await tap();
          oracle.tap(elapsedMs: checkpoint()['pendingTapMs'] as int);
        }
        await until(checkpoint(), 5); // letter leaves; response still open
        await until(checkpoint(), 7); // response closes, next gap or result
        oracle.closeTrial();
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(oracle.trials.length, greaterThanOrEqualTo(cptMinTrialsForLevel));
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'cpt');
      expect(reports.single['errors'], 0);
      expect(reports.single['score'], oracle.score);
      expect(
        reports.single['details'],
        allOf(
          containsPair('mean_rt', oracle.metrics.meanRtMs.round()),
          containsPair('n_trials', oracle.metrics.played),
          containsPair(
            'rt_variability',
            double.parse(oracle.metrics.cvRt.toStringAsFixed(3)),
          ),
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

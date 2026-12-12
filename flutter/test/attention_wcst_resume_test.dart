import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/wcst/model.dart';
import 'package:psygames_flutter/games/wcst/screen.dart';
import 'package:psygames_flutter/games/wcst/trail_replay.dart';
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
    'WCST restores its cards and hidden rule across a pending switch',
    (tester) async {
      const level = wcstMaxLevel;
      const route = '/games/wcst';
      const profile = 'wcst-trail';
      const personal = 'psygames_wcst_level_$profile';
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
        personal: '2',
        host: '${index + 1}',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final reports = <Map>[];
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => WcstScreen(state: s, rnd: Random(10 + launch++))
          : null;
      final screen = find.byType(WcstScreen);
      final target = find.byKey(const Key('wcst-target'));
      final shiftNote = find.byKey(const Key('wcst-shift-note'));

      Map<String, Object?> checkpoint() {
        final entry = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return ((jsonDecode(entry.value) as Map)['state'] as Map)
            .cast<String, Object?>();
      }

      Future<void> start({bool fast = false}) async {
        await tester.tap(find.text(L.t('start')).last);
        if (fast) {
          for (var i = 0; i < 15 && target.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        } else {
          await tester.pumpAndSettle();
        }
        expect(target, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        expect(screen, findsNothing);
        await tester.pump(const Duration(seconds: 9));
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
      }

      Future<void> tapCard(int choice) async {
        await tester.tap(find.byKey(Key('wcst-ref-$choice')));
        await tester.pump();
      }

      int match(WcstGame game, SortRule rule) => wcstRefCards.indexWhere(
        (ref) => matchByRule(game.target!, ref, rule),
      );

      void expectCard(WcstGame game) {
        final card = game.target!;
        final stem = 'wcst-target-glyph-${card.shape.name}-${card.color.name}';
        expect(find.byKey(Key('$stem-${card.count - 1}')), findsOneWidget);
        expect(find.byKey(Key('$stem-${card.count}')), findsNothing);
        final shell = tester.widget<GameShell>(
          find.descendant(of: screen, matching: find.byType(GameShell)),
        );
        String hud(String label) =>
            shell.hud.singleWhere((h) => h.label == L.t(label)).value;
        expect(hud('round'), '${game.round}/${game.trialsTotal}');
        expect(hud('hud_correct'), '${game.hits}');
        expect(hud('hud_repeats'), '${game.perseverative}');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final initial = checkpoint();
      final oracle = restoreWcst(initial, level, wcstFeedbackMs)!.game;
      final oldRule = oracle.rule;
      for (var i = 1; i < oracle.ruleStreak; i++) {
        final selected = match(oracle, oracle.rule);
        await tapCard(selected);
        oracle.pick(selected);
        oracle.closeTrial();
        oracle.nextTrial();
        await tester.pump(const Duration(milliseconds: wcstFeedbackMs + 10));
      }
      final last = match(oracle, oracle.rule);
      await tapCard(last);
      oracle.pick(last);
      await tester.pump(const Duration(milliseconds: 130));
      await leave();
      final saved = checkpoint();
      expect(saved['phase'], 'shown');
      final remaining = saved['remainingMs'] as int;
      expect(remaining, inInclusiveRange(440, 470));
      await start(fast: true);
      expectCard(oracle);
      expect(checkpoint()['cards'], initial['cards']);
      await tapCard((last + 1) % wcstRefCards.length);
      expect(checkpoint()['choices'], saved['choices']);
      await tester.pump(Duration(milliseconds: remaining - 75));
      expectCard(oracle);
      await tester.pump(const Duration(milliseconds: 105));
      expect(oracle.closeTrial(), isTrue);
      oracle.nextTrial();
      expect(oracle.rule, isNot(oldRule));
      expectCard(oracle);

      // At L12 all targets distinguish the rules. Selecting by the old
      // rule must be the same perseveration before and after restoring feedback.
      final stale = match(oracle, oldRule);
      expect(stale, isNot(match(oracle, oracle.rule)));
      await tapCard(stale);
      expect(oracle.pick(stale), WcstOutcome.miss);
      expect(oracle.perseverative, 1);
      expect(shiftNote, findsOneWidget);
      await leave();
      await start(fast: true);
      expectCard(oracle);
      expect(shiftNote, findsOneWidget);
      await tester.pump(const Duration(milliseconds: wcstFeedbackMs + 10));
      expect(shiftNote, findsNothing);
      oracle.closeTrial();
      oracle.nextTrial();
      for (var i = oracle.round; i <= oracle.trialsTotal; i++) {
        final selected = match(oracle, oracle.rule);
        await tapCard(selected);
        expect(oracle.pick(selected), WcstOutcome.hit);
        oracle.closeTrial();
        oracle.nextTrial();
        await tester.pump(const Duration(milliseconds: wcstFeedbackMs + 10));
      }
      expect(oracle.passed, isTrue);
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'wcst');
      expect(reports.single['errors'], 1);
      expect(reports.single['score'], oracle.hits * 10);
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '2');
      expect(
        state.snapshot().keys.where(
          (k) => k.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

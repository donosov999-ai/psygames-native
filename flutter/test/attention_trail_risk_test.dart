import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/attention_trail_assertions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/roll_and_bank/screen.dart';
import 'package:psygames_flutter/games/roll_and_bank/trail_replay.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

void main() {
  testWidgets(
    'the risk trail resumes the same die, bank and pending bot turn',
    (tester) async {
      GamePreset.clear();
      LevelRules.debugSetTable({});
      final oldDelay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() {
        GamePreset.clear();
        LevelRules.debugSetTable(null);
        LevelTransition.resolve = (_) => null;
        LevelTransition.closeDelay = oldDelay;
        SessionReport.sink = null;
      });
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere(
        (s) => s.key == '/games/roll-and-bank|regular|1',
      );
      expect(index, greaterThan(0));
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_attention_trail_level___shared__': '${index + 1}',
        'psygames_roll_and_bank_level___shared__': '8',
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final reports = <Map>[];
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      const botDelay = Duration(milliseconds: 2500);
      LevelTransition.resolve = (route) => route == '/games/roll-and-bank'
          ? (s) => RollAndBankScreen(state: s, seed: 2, botDelay: botDelay)
          : null;
      final screen = find.byType(RollAndBankScreen);
      final roll = find.byKey(const Key('rb-roll'));
      final bank = find.byKey(const Key('rb-bank'));
      final note = find.byKey(const Key('rb-note'));

      Map checkpoint() {
        final item = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(item.value) as Map)['state'] as Map;
      }

      Future<void> start({bool fast = false}) async {
        await tester.tap(find.text(L.t('start')).last);
        if (fast) {
          for (var i = 0; i < 15 && note.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        } else {
          await tester.pumpAndSettle();
        }
        expect(note, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        expect(screen, findsNothing);
      }

      String? bankLabel() => tester
          .widget<Text>(find.descendant(of: bank, matching: find.byType(Text)))
          .data;

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final field = find.byKey(const Key('attention-playfield-surface'));
      final dock = find.byKey(const Key('attention-response-dock'));
      final geometry = [for (final target in [field, dock, roll, bank]) tester.getRect(target)];
      void expectStableRound({bool routeEntering = false}) {
        // A fast reopen observes Navigator's horizontal slide, before the
        // pending bot timer has had a chance to fire. Compare local geometry
        // then; check absolute positions during play.
        final delta = routeEntering ? tester.getRect(field).left - geometry.first.left : 0.0;
        for (final (i, target) in [field, dock, roll, bank].indexed) {
          final actual = tester.getRect(target).translate(-delta, 0);
          expect((actual.topLeft - geometry[i].topLeft).distance, lessThan(.01));
          expect((actual.bottomRight - geometry[i].bottomRight).distance, lessThan(.01));
        }
      }
      await tester.tap(roll);
      await tester.pump();
      expect(bankLabel(), endsWith('+6'));
      expectStableRound();
      await tester.tap(bank);
      await tester.pump();
      expectStableRound();
      await tester.pump(const Duration(seconds: 1));
      await leave();
      final pending = checkpoint();
      expect(pending['moves'], [6, 0]);
      final remaining = pending['botRemainingMs'] as int;
      expect(remaining, inInclusiveRange(1450, 1500));
      await tester.pump(const Duration(seconds: 9));
      expect(checkpoint(), pending);
      await start(fast: true);
      expect(tester.widget<FilledButton>(roll).onPressed, isNull);
      expectStableRound(routeEntering: true);
      expect(checkpoint()['moves'], [6, 0]);
      await tester.pump(Duration(milliseconds: remaining - 80));
      expect(checkpoint()['moves'], [6, 0]);
      await tester.pump(const Duration(milliseconds: 115));
      final dice = TrailRollDice(pending['dice'] as int);
      final botFace = dice.next();
      expect(botFace, 6);
      expect(checkpoint()['moves'], [6, 0, botFace]);
      expect(checkpoint()['dice'], dice.state);
      await tester.pump(botDelay);
      expect(checkpoint()['moves'], [6, 0, 6, 0]);
      await tester.tap(roll);
      await tester.pump();
      expect(bankLabel(), endsWith('+2'));
      await leave();
      final held = checkpoint();
      await tester.pump(const Duration(seconds: 5));
      await start();
      expect(bankLabel(), endsWith('+2'));
      expect(checkpoint()['moves'], held['moves']);
      expect(checkpoint()['dice'], held['dice']);
      for (var i = 0; i < 20 &&
          screen.evaluate().isNotEmpty &&
          GamePreset.str('trailTask') == plan.steps[index].key; i++) {
        if (roll.evaluate().isNotEmpty &&
            tester.widget<FilledButton>(roll).onPressed != null) {
          await tester.tap(roll);
          await tester.pump();
        } else {
          await tester.pump(botDelay);
        }
      }
      await tester.pumpAndSettle();
      await expectAttentionAdvance(tester, screen, plan, index);
      expect(state.get('psygames_attention_trail_level___shared__'), '${index + 2}');
      expect(state.get('psygames_roll_and_bank_level___shared__'), '8');
      expect(reports.single['details']['winner'], 'player');
      expect(reports.single['details']['banks'], 1);
      expect(reports.single['details']['player_position'], 20);
      expectAttentionAttemptCleared(state, plan.steps[index].key);
    },
  );

  testWidgets('the risk game opens its real first level from the trail', (
    tester,
  ) async {
    GamePreset.clear();
    LevelRules.debugSetTable({});
    addTearDown(() {
      GamePreset.clear();
      LevelRules.debugSetTable(null);
      LevelTransition.resolve = (_) => null;
    });
    final plan = AttentionPlan.decode(
      File(AttentionPlan.asset).readAsStringSync(),
    );
    final pos =
        plan.steps.indexWhere(
          (s) => s.key == '/games/roll-and-bank|regular|1',
        ) +
        1;
    expect(pos, greaterThan(3));
    SharedPreferences.setMockInitialValues({
      'psygames_attention_trail_level___shared__': '$pos',
      'psygames_attention_trail_best___shared__': '$pos',
      'psygames_sound_enabled': 'false',
    });
    final state = await SharedState.open();
    await L.load('ru');
    LevelTransition.resolve = (route) => route == '/games/roll-and-bank'
        ? (s) => RollAndBankScreen(state: s, seed: 4)
        : null;
    await tester.pumpWidget(
      MaterialApp(
        home: AttentionTrailScreen(state: state, plan: plan),
      ),
    );
    await tester.pumpAndSettle();
    final map = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    expect(map.current, pos);
    expect(find.text(L.t('rollAndBank')), findsNothing);
    await tester.tap(find.text(L.t('start')).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(RollAndBankScreen), findsOneWidget);
    expect(find.byKey(const Key('rb-roll')), findsOneWidget);
    expect(GamePreset.num('lvl', 0), 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

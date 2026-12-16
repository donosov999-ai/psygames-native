import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/attention_trail_assertions.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/prl/model.dart';
import 'package:psygames_flutter/games/prl/screen.dart';
import 'package:psygames_flutter/games/prl/trail_replay.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('PRL resumes a pending reversal without replaying the reward', (
    tester,
  ) async {
    GamePreset.clear();
    LevelRules.debugSetTable({});
    final oldDelay = LevelTransition.closeDelay;
    LevelTransition.closeDelay = Duration.zero;
    addTearDown(() {
      LevelTransition.closeDelay = oldDelay;
      LevelTransition.resolve = (_) => null;
      LevelRules.debugSetTable(null);
      SessionReport.sink = null;
      GamePreset.clear();
    });
    const level = 7;
    const route = '/games/prl';
    const personal = 'psygames_prl_level___shared__';
    const host = 'psygames_attention_trail_level___shared__';
    final plan = AttentionPlan.decode(
      File(AttentionPlan.asset).readAsStringSync(),
    );
    final index = plan.steps.indexWhere(
      (s) => s.key == '$route|regular|$level',
    );
    expect(index, greaterThan(0));
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_sound_enabled': 'false',
      personal: '8',
      host: '${index + 1}',
    });
    final state = await SharedState.open();
    await L.load('ru');
    final reports = <Map>[];
    SessionReport.sink = (report) async =>
        reports.add(jsonDecode(report) as Map);
    LevelTransition.resolve = (path) =>
        path == route ? (s) => PrlScreen(state: s) : null;
    final screen = find.byType(PrlScreen);
    final bank = find.byKey(const Key('prl-live-bank'));
    final time = PrlLevel.of(level).feedbackDelayMs;

    Map<String, Object?> checkpoint() {
      final item = state.snapshot().entries.singleWhere(
        (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
      );
      return ((jsonDecode(item.value) as Map)['state'] as Map)
          .cast<String, Object?>();
    }

    Future<void> start({bool fast = false}) async {
      await tester.tap(find.text(L.t('start')).last);
      if (fast) {
        for (var i = 0; i < 15 && bank.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
      } else {
        await tester.pumpAndSettle();
      }
      expect(bank, findsOneWidget);
    }

    Future<void> leave() async {
      Navigator.of(tester.element(screen)).pop();
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
    }

    Future<void> choose(Choice choice) async {
      await tester.tap(find.byKey(Key('prl-choice-${choice.name}')));
      await tester.pump();
    }

    void expectBank(int value) =>
        expect(tester.widget<Text>(bank).data, endsWith(': $value'));

    await tester.pumpWidget(
      MaterialApp(
        home: AttentionTrailScreen(state: state, plan: plan),
      ),
    );
    await tester.pumpAndSettle();
    await start();
    final oracle = restorePrl(checkpoint(), level, prlFeedbackMs)!.game;
    final schedule = checkpoint()['schedule'] as List;
    final target = schedule
        .asMap()
        .entries
        .firstWhere((row) => row.key + 1 >= (row.value['threshold'] as int))
        .key;
    expect(target, greaterThan(0));
    for (var i = 0; i < target; i++) {
      await choose(oracle.good);
      oracle.choose(oracle.good);
      oracle.revealPending();
      expect(oracle.closeTrial(), isFalse);
      await tester.pump(Duration(milliseconds: time + 10));
      await tester.pump(const Duration(milliseconds: prlFeedbackMs + 10));
    }
    final before = oracle.bank;
    final selected = oracle.choose(oracle.good)!;
    final payout = find.byKey(
      Key(selected.rewarded ? 'prl-reward' : 'prl-punish'),
    );
    await choose(selected.choice);
    await tester.pump(const Duration(milliseconds: 120));
    expectBank(before);
    await leave();
    final waiting = checkpoint();
    final delay = waiting['remainingMs'] as int;
    expect(waiting['phase'], 'waiting');
    expect(delay, inInclusiveRange(time - 150, time - 120));
    expect(waiting['choices'], hasLength(target + 1));
    await tester.pump(const Duration(seconds: 9));
    await start(fast: true);
    expectBank(before);
    expect(checkpoint()['schedule'], schedule);
    await tester.pump(Duration(milliseconds: delay - 70));
    expect(payout, findsNothing);
    await tester.pump(const Duration(milliseconds: 105));
    oracle.revealPending();
    expect(payout, findsOneWidget);
    expectBank(oracle.bank);
    await tester.pump(const Duration(milliseconds: 170));
    await leave();
    final shown = checkpoint();
    final visible = shown['remainingMs'] as int;
    expect(shown['phase'], 'shown');
    expect(shown['choices'], waiting['choices']);
    await tester.pump(const Duration(seconds: 9));
    await start(fast: true);
    expect(payout, findsOneWidget);
    expectBank(oracle.bank);
    await tester.pump(Duration(milliseconds: visible - 70));
    expect(payout, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 105));
    expect(payout, findsNothing);
    expect(oracle.closeTrial(), isTrue);
    final restored = restorePrl(checkpoint(), level, prlFeedbackMs)!.game;
    expect(restored.good, oracle.good);
    expect(restored.blockIndex, oracle.blockIndex);
    expect(restored.bank, oracle.bank);
    expect(checkpoint()['schedule'], schedule);

    while (!oracle.finished) {
      final next = oracle.good;
      await choose(next);
      oracle.choose(next);
      oracle.revealPending();
      oracle.closeTrial();
      await tester.pump(Duration(milliseconds: time + 10));
      await tester.pump(const Duration(milliseconds: prlFeedbackMs + 10));
    }
    await tester.pumpAndSettle();
    await expectAttentionAdvance(tester, screen, plan, index);
    expect(reports.single['score'], oracle.bank);
    expect(reports.single['errors'], 0);
    expect(state.get(host), '${index + 2}');
    expect(state.get(personal), '8');
    expectAttentionAttemptCleared(state, plan.steps[index].key);
  });
}

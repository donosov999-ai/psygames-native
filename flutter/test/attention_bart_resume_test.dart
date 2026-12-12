import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/bart/model.dart';
import 'package:psygames_flutter/games/bart/screen.dart';
import 'package:psygames_flutter/games/bart/trail_replay.dart';
import 'package:psygames_flutter/shell/delayed_trial_flow.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('BART checkpoints reject impossible bets or duplicate cash-outs', () {
    const level = 4;
    final params = BartLevel.of(level);
    final schedule = List.filled(params.balloons, 16);
    final game = BartGame(level: level, burstSchedule: schedule)..begin();
    for (var n = 0; n < 5; n++) {
      game.pump();
    }
    game.cashOut();
    final raw = snapshotBart(
      game,
      DelayedTrialStage.shown,
      600,
      usedLesson: true,
    );
    final saved = restoreBart(raw, level, bartCashMs, bartPopMs)!;
    expect(saved.stage, DelayedTrialStage.shown);
    expect(saved.remaining, 600);
    expect(saved.usedLesson, isTrue);
    expect(saved.game.bank, 5);
    expect(saved.game.cashOut(), isFalse);
    expect(
      restoreBart({...raw, 'level': level + 1}, level, bartCashMs, bartPopMs),
      isNull,
    );
    expect(
      restoreBart({...raw, 'remainingMs': 1000}, level, bartCashMs, bartPopMs),
      isNull,
    );
    expect(
      restoreBart({...raw, 'activePumps': 1}, level, bartCashMs, bartPopMs),
      isNull,
    );
    expect(
      restoreBart(
        {
          ...raw,
          'history': [
            {'pumps': 16, 'popped': false},
          ],
        },
        level,
        bartCashMs,
        bartPopMs,
      ),
      isNull,
    );
  });

  testWidgets(
    'BART resumes hidden thresholds, cash and pop feedback from its trail',
    (tester) async {
      const level = 4;
      const route = '/games/bart';
      const profile = 'bart-trail';
      const personal = 'psygames_bart_level_$profile';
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
        personal: '9',
        host: '${index + 1}',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final reports = <Map>[];
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      final params = BartLevel.of(level);
      final initialSeed = List.generate(50, (i) => i + 1).firstWhere((seed) {
        final draws = bartSchedule(params, Random(seed));
        return draws.first > 13 &&
            draws[1] > 4 &&
            draws[1] <= 20 &&
            draws.skip(2).where((n) => n > 13).length >= 5;
      });
      var launch = 0;
      LevelTransition.resolve = (path) => path == route
          ? (s) => BartScreen(
              state: s,
              rnd: Random(launch++ == 0 ? initialSeed : 400 + launch),
            )
          : null;
      final screen = find.byType(BartScreen);
      final pumpCount = find.byKey(const Key('bart-pumps'));
      final popMark = find.byKey(const Key('bart-popped'));
      final cashMark = find.byKey(const Key('bart-cashed'));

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
          for (var i = 0; i < 15 && pumpCount.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        } else {
          await tester.pumpAndSettle();
        }
        expect(pumpCount, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        expect(screen, findsNothing);
        await tester.pump(const Duration(seconds: 9));
        expect(reports, isEmpty);
        expect(state.get(host), '${index + 1}');
      }

      Future<void> click(String action) async {
        await tester.tap(find.byKey(Key('bart-$action')));
        await tester.pump();
      }

      void expectPumps(int number) {
        expect(tester.widget<Text>(pumpCount).data, '$number');
      }

      void expectBank(int number) {
        final shell = tester.widget<GameShell>(
          find.descendant(of: screen, matching: find.byType(GameShell)),
        );
        expect(
          shell.hud.singleWhere((h) => h.label == L.t('hud_bank')).value,
          '$number',
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final thresholds = (checkpoint()['schedule'] as List).cast<int>();
      final oracle = BartGame(level: level, burstSchedule: thresholds)..begin();
      for (var i = 0; i < 3; i++) {
        await click('pump');
        oracle.pump();
      }
      await leave();
      expect(checkpoint()['activePumps'], 3);
      await start();
      expect(checkpoint()['schedule'], thresholds);
      expectPumps(3);
      while (oracle.pumps < 13) {
        await click('pump');
        oracle.pump();
      }
      await click('cash');
      oracle.cashOut();
      expectBank(13);
      expect(cashMark, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 170));
      await leave();
      final savedCash = checkpoint();
      final cashDelay = savedCash['remainingMs'] as int;
      expect(cashDelay, inInclusiveRange(600, 630));
      await start(fast: true);
      expect(cashMark, findsOneWidget);
      expectBank(13);
      await click('cash');
      expectBank(13);
      await tester.pump(Duration(milliseconds: cashDelay - 75));
      expect(cashMark, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 105));
      oracle.newBalloon();
      expectPumps(0);

      while (oracle.pumps < 2) {
        await click('pump');
        oracle.pump();
      }
      await leave();
      await start();
      expectPumps(2);
      while (!oracle.closed) {
        await click('pump');
        oracle.pump();
      }
      expect(popMark, findsOneWidget);
      expectPumps(thresholds[1]);
      expectBank(13);
      await tester.pump(const Duration(milliseconds: 200));
      await leave();
      final savedPop = checkpoint();
      final popDelay = savedPop['remainingMs'] as int;
      expect(popDelay, inInclusiveRange(970, 1000));
      expect(savedPop['history'], hasLength(2));
      await start(fast: true);
      expect(popMark, findsOneWidget);
      expectBank(13);
      await tester.pump(Duration(milliseconds: popDelay - 75));
      expect(popMark, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 105));
      oracle.newBalloon();
      expectPumps(0);
      while (!oracle.finished) {
        while (oracle.pumps < 13 && !oracle.closed) {
          await click('pump');
          oracle.pump();
        }
        if (!oracle.closed) {
          await click('cash');
          oracle.cashOut();
        }
        await tester.pump(
          Duration(milliseconds: (oracle.popped ? bartPopMs : bartCashMs) + 10),
        );
        if (!oracle.finished) oracle.newBalloon();
      }
      expect(oracle.passed, isTrue);
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'bart');
      expect(reports.single['score'], oracle.bank);
      expect(reports.single['errors'], oracle.metrics.popped);
      expect(
        reports.single['details'],
        containsPair('balloons', params.balloons),
      );
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '9');
      expect(
        state.snapshot().keys.where(
          (k) => k.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

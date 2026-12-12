import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/iowa/model.dart';
import 'package:psygames_flutter/games/iowa/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Iowa resumes both sides of feedback and credits each card once',
    (tester) async {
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
      const level = 10;
      const route = '/games/iowa';
      const personal = 'psygames_iowa_level_nzt48';
      const host = 'psygames_attention_trail_level_nzt48';
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere(
        (step) => step.key == '$route|regular|$level',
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
          path == route ? (s) => IowaScreen(state: s) : null;
      final screen = find.byType(IowaScreen);
      final bank = find.byKey(const Key('iowa-live-bank'));
      final feedback = find.byKey(const Key('iowa-feedback'));
      final delay = IowaLevel.of(level).feedbackDelayMs;

      Map checkpoint() {
        final item = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(item.value) as Map)['state'] as Map;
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

      Future<void> pick(Deck deck) async {
        await tester.tap(find.byKey(Key('iowa-deck-${deck.name}')));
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
      await pick(Deck.a);
      await tester.pump(const Duration(milliseconds: 160));
      expectBank(2000);
      expect(feedback, findsNothing);
      await leave();
      final waiting = checkpoint();
      final remaining = waiting['remainingMs'] as int;
      expect(waiting['phase'], 'waiting');
      expect(waiting['picks'], [
        {'deck': 'a', 'win': 100, 'loss': -150},
      ]);
      expect(remaining, inInclusiveRange(delay - 190, delay - 160));
      await tester.pump(const Duration(seconds: 9));
      await start(fast: true);
      expectBank(2000);
      await tester.pump(Duration(milliseconds: remaining - 70));
      expect(feedback, findsNothing);
      expectBank(2000);
      await tester.pump(const Duration(milliseconds: 105));
      expect(feedback, findsOneWidget);
      expectBank(1950);
      await tester.pump(const Duration(milliseconds: 390));
      await leave();
      final shown = checkpoint();
      final visibleFor = shown['remainingMs'] as int;
      expect(shown['phase'], 'shown');
      expect(visibleFor, inInclusiveRange(840, 910));
      await tester.pump(const Duration(seconds: 9));
      await start(fast: true);
      expectBank(1950);
      expect(feedback, findsOneWidget);
      await tester.pump(Duration(milliseconds: visibleFor - 70));
      expect(feedback, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 105));
      expect(feedback, findsNothing);
      expectBank(1950);
      expect(checkpoint()['phase'], 'ready');
      expect(checkpoint()['picks'], waiting['picks']);

      final model = IowaGame(level: level)..begin();
      model.pick(Deck.a);
      model.revealPending();
      model.closeTrial();
      for (var i = 1; i < 60; i++) {
        final deck = Deck.values[i % Deck.values.length];
        await pick(deck);
        await tester.pump(Duration(milliseconds: delay + 20));
        await tester.pump(const Duration(milliseconds: iowaFeedbackMs + 20));
        model.pick(deck);
        model.revealPending();
        model.closeTrial();
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(reports.single['score'], model.bank);
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '8');
      expect(
        state.snapshot().keys.where(
          (key) => key.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

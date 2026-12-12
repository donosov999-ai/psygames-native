import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/switching_task/model.dart';
import 'package:psygames_flutter/games/switching_task/screen.dart';
import 'package:psygames_flutter/games/switching_task/trail_replay.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Switching retains the active rule, distractors, deadline, and switch cost',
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
      const route = '/games/switching-task';
      const personal = 'psygames_switching_task_level_nzt48';
      const host = 'psygames_attention_trail_level_nzt48';
      const mode = StimMode.mix;
      String key(int level) => '$route|regular|$level';
      final level = Iterable<int>.generate(5, (i) => i + 4).firstWhere(
        (level) =>
            switchingSchedule(
              level,
              SwitchLevel.of(level).trials,
              mode,
              TrailCheckpoint.seedForTask(key(level)),
            ).where((prompt) => prompt.trial.isSwitch).length >=
            2,
      );
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere((step) => step.key == key(level));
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
          path == route ? (s) => SwitchingTaskScreen(state: s) : null;
      final screen = find.byType(SwitchingTaskScreen);
      final stimulus = find.byKey(const Key('switching-stimulus'));
      final cue = find.byKey(const Key('switching-cue'));
      final marker = find.byKey(const Key('switching-switch-mark'));
      Finder decoyIcon(String name) {
        const icons = {
          'ellipse-outline': Icons.circle_outlined,
          'square-outline': Icons.square_outlined,
          'triangle-outline': Icons.change_history,
          'diamond-outline': Icons.diamond_outlined,
          'cube-outline': Icons.view_in_ar_outlined,
          'prism-outline': Icons.hexagon_outlined,
        };
        return find.byWidgetPredicate(
          (w) => w is Icon && w.icon == icons[name] && w.size == 20,
        );
      }
      String shown() => tester.widget<Text>(stimulus).data!;

      Map checkpoint() {
        final item = state.snapshot().entries.singleWhere(
          (row) => row.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(item.value) as Map)['state'] as Map;
      }

      Future<void> start({bool fast = false}) async {
        await tester.tap(find.text(L.t('start')).last);
        if (fast) {
          for (var i = 0; i < 15 && cue.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        } else {
          await tester.pumpAndSettle();
        }
        expect(cue, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        expect(screen, findsNothing);
      }

      Future<void> waitStimulus() async {
        for (var i = 0; i < 35 && shown().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(shown(), isNotEmpty);
      }

      Future<void> answer(Map trial) async {
        await waitStimulus();
        expect(shown(), trial['full']);
        final changed = trial['isSwitch'] as bool;
        expect(marker, changed ? findsOneWidget : findsNothing);
        await tester.pump(Duration(milliseconds: changed ? 450 : 200));
        await tester.tap(
          find.byKey(
            Key(
              'switching-answer-${trial['correctLeft'] == true ? 'left' : 'right'}',
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final schedule = (checkpoint()['schedule'] as List).cast<Map>();
      final target = schedule.indexWhere((row) => row['isSwitch'] == true);
      expect(target, greaterThanOrEqualTo(1));
      for (var i = 0; i < target; i++) {
        await answer(schedule[i]);
      }
      expect(shown(), isEmpty);
      final rule = tester.widget<Text>(cue).data;
      final decoys = (schedule[target]['decoys'] as List).cast<String>();
      expect(decoys, hasLength(2));
      for (final decoy in decoys) {
        expect(decoyIcon(decoy), findsWidgets);
      }
      await tester.pump(const Duration(milliseconds: 150));
      await leave();
      final fixation = checkpoint();
      final fixationMs = fixation['phaseMs'] as int;
      expect(fixation['phase'], 'fixation');
      expect(fixationMs, inInclusiveRange(150, 195));
      expect(fixation['answers'], hasLength(target));
      await tester.pump(const Duration(seconds: 9));
      await start(fast: true);
      expect(shown(), isEmpty);
      expect(tester.widget<Text>(cue).data, rule);
      expect(checkpoint()['schedule'], schedule);
      await tester.pump(
        Duration(milliseconds: switchingPreDelayMs - fixationMs - 70),
      );
      expect(shown(), isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(), schedule[target]['full']);
      expect(marker, findsOneWidget);
      for (final decoy in decoys) {
        expect(decoyIcon(decoy), findsWidgets);
      }
      await tester.pump(const Duration(milliseconds: 320));
      await leave();
      final active = checkpoint();
      final activeMs = active['phaseMs'] as int;
      expect(active['phase'], 'stimulus');
      expect(activeMs, inInclusiveRange(320, 365));
      await tester.pump(const Duration(seconds: 9));
      await start(fast: true);
      expect(tester.widget<Text>(cue).data, rule);
      expect(shown(), schedule[target]['full']);
      expect(marker, findsOneWidget);
      expect(checkpoint()['answers'], active['answers']);
      final window = SwitchLevel.of(level).windowMs;
      await tester.pump(Duration(milliseconds: window - activeMs - 70));
      expect(checkpoint()['answers'], hasLength(target));
      await tester.pump(const Duration(milliseconds: 105));
      expect(checkpoint()['answers'], hasLength(target + 1));
      expect((checkpoint()['answers'] as List).last, {
        'choice': null,
        'elapsedMs': window,
      });
      await tester.pump(const Duration(milliseconds: 245));
      for (var i = target + 1; i < schedule.length; i++) {
        await answer(schedule[i]);
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(state.get(host), '${index + 2}');
      expect(state.get(personal), '8');
      expect(reports.single['details']['switch_cost_ms'], greaterThan(100));
      expect(
        state.snapshot().keys.where(
          (key) => key.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );
}

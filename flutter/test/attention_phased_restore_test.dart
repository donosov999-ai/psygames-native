import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/choice_rt/model.dart';
import 'package:psygames_flutter/games/choice_rt/screen.dart';
import 'package:psygames_flutter/games/choice_rt/trail_replay.dart';
import 'package:psygames_flutter/games/stroop_emotional/model.dart';
import 'package:psygames_flutter/games/stroop_emotional/screen.dart';
import 'package:psygames_flutter/games/stroop_emotional/words.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GamePreset.clear();
    LevelRules.debugSetTable({});
    final oldDelay = LevelTransition.closeDelay;
    LevelTransition.closeDelay = Duration.zero;
    addTearDown(() {
      LevelTransition.closeDelay = oldDelay;
      LevelTransition.resolve = (_) => null;
      LevelRules.debugSetTable(null);
      GamePreset.clear();
    });
  });

  for (final tag in ['choice-rt', 'stroop-emotional']) {
    testWidgets('$tag restores real stimuli, history and the response deadline', (
      tester,
    ) async {
      final choice = tag == 'choice-rt';
      final screenType = choice ? ChoiceRtScreen : EmoStroopScreen;
      final personal = 'psygames_${tag.replaceAll('-', '_')}_level_nzt48';
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final level = choice
          ? Iterable<int>.generate(5, (i) => i + 1).firstWhere(
              (level) => choiceRtSchedule(
                level,
                TrailCheckpoint.seedForTask('/games/$tag|regular|$level'),
              ).skip(1).any((prompt) => prompt.trial.stimulus == null),
            )
          : 1;
      final step = plan.steps.indexWhere(
        (s) => s.key == '/games/$tag|regular|$level',
      );
      expect(step, greaterThan(0));
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_attention_trail_level_nzt48': '${step + 1}',
        personal: '8',
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await L.load('ru');
      var words = choice
          ? null
          : await tester.runAsync(() => EmoWords.load('ru'));
      LevelTransition.resolve = (route) => route != '/games/$tag'
          ? null
          : (s) => choice
                ? ChoiceRtScreen(state: s)
                : EmoStroopScreen(state: s, words: words);

      final finder = choice
          ? find.byWidgetPredicate((w) {
              final key = w.key;
              return key is ValueKey<String> &&
                  (key.value.startsWith('choicert-stim-') ||
                      key.value == 'choicert-neutral');
            })
          : find.byKey(const Key('emostroop-word'));
      final screen = find.byType(screenType);
      final feedbackMs = choice ? choiceRtFeedbackMs : emoFeedbackMs;
      final windowMs = choice
          ? ChoiceRtLevel.of(level).windowMs
          : EmoLevel.of(level).answerWindowMs;

      Object visible() {
        final widget = tester.widget(finder);
        if (widget is Text) return (widget.data, widget.style?.color);
        return (widget.key as ValueKey<String>).value;
      }

      Map checkpoint() {
        final row = state.snapshot().entries.singleWhere(
          (entry) =>
              entry.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(row.value) as Map)['state'] as Map;
      }

      Future<void> start({bool fast = false}) async {
        await tester.tap(find.text(L.t('start')).last);
        if (fast) {
          for (var i = 0; i < 15 && finder.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
        } else {
          await tester.pumpAndSettle();
        }
        expect(screen, findsOneWidget);
      }

      Future<void> waitStimulus() async {
        for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(finder, findsOneWidget);
      }

      Future<void> answerCorrectly() async {
        await waitStimulus();
        final rendered = visible();
        if (rendered == 'choicert-neutral') {
          await tester.pump(Duration(milliseconds: windowMs));
          expect(find.byKey(const Key('choicert-held')), findsOneWidget);
        } else {
          final key = switch (rendered) {
            final String direction =>
              'choicert-answer-${direction.split('-').last}',
            (_, final Color ink) =>
              'emostroop-answer-${emoColors.firstWhere((name) => int.parse('ff${emoColorHex[name]!.substring(1)}', radix: 16) == ink.toARGB32())}',
            _ => throw StateError('No stimulus shown'),
          };
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tap(find.byKey(Key(key)));
          await tester.pump();
        }
        await tester.pump(Duration(milliseconds: feedbackMs + 30));
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      final schedule = (checkpoint()['schedule'] as List).cast<Map>();
      final target = choice
          ? schedule.indexWhere((trial) => trial['stimulus'] == null, 1)
          : 1;
      expect(target, greaterThanOrEqualTo(1));
      for (var i = 0; i < target; i++) {
        await answerCorrectly();
      }
      await waitStimulus();
      final shown = visible();
      await tester.pump(const Duration(milliseconds: 530));
      Navigator.of(tester.element(screen)).pop();
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      final saved = checkpoint();
      final elapsed = saved['phaseMs'] as int;
      expect(elapsed, inInclusiveRange(530, 560));
      expect(saved['answers'], hasLength(target));
      if (!choice) words = await tester.runAsync(() => EmoWords.load('en'));
      await tester.pump(const Duration(seconds: 9));
      await start(fast: true);
      expect(visible(), shown);
      expect(checkpoint()['answers'], saved['answers']);
      expect(checkpoint()['schedule'], saved['schedule']);
      await tester.pump(Duration(milliseconds: windowMs - elapsed - 70));
      expect(checkpoint()['answers'], hasLength(target));
      await tester.pump(const Duration(milliseconds: 105));
      expect(
        find.byKey(Key(choice ? 'choicert-held' : 'emostroop-miss')),
        findsOneWidget,
      );
      final timedOut = (checkpoint()['answers'] as List).last as Map;
      expect(timedOut['choice'], isNull);
      expect(timedOut['elapsedMs'], windowMs);
      await tester.pump(Duration(milliseconds: feedbackMs + 30));
      for (var i = target + 1; i < schedule.length; i++) {
        await answerCorrectly();
      }
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(state.get('psygames_attention_trail_level_nzt48'), '${step + 2}');
      expect(state.get(personal), '8');
      expect(
        state.snapshot().keys.where(
          (key) => key.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    });
  }
}

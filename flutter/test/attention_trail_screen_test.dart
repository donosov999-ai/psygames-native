import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/flanker/screen.dart';
import 'package:psygames_flutter/games/simon/model.dart' as simon;
import 'package:psygames_flutter/games/simon/screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/stroop/model.dart';
import 'package:psygames_flutter/games/stroop/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

void main() {
  setUp(() {
    GamePreset.clear();
    LevelRules.debugSetTable({});
  });
  tearDown(() {
    GamePreset.clear();
    LevelRules.debugSetTable(null);
    LevelTransition.resolve = (_) => null;
  });
  testWidgets(
    'clean profile completes untimed practice then wins a graded Stroop round',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      final reports = <Map>[];
      final oldSink = SessionReport.sink;
      SessionReport.sink = (report) async =>
          reports.add(jsonDecode(report) as Map);
      addTearDown(() => SessionReport.sink = oldSink);
      await L.load('ru');
      final count = AttentionPlan.decode(
        await rootBundle.loadString(AttentionPlan.asset),
      ).steps.length;
      var clock = 0;
      LevelTransition.resolve = (route) => route == '/games/stroop'
          ? (s) => StroopScreen(state: s, clock: () => clock)
          : null;
      final oldDelay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() => LevelTransition.closeDelay = oldDelay);
      await tester.pumpWidget(
        MaterialApp(
          home: StroopScreen(state: state, clock: () => clock),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('attention-trail-entry')),
      );
      await tester.tap(find.byKey(const Key('attention-trail-entry')));
      await tester.pumpAndSettle();
      expect(find.text('1 / $count'), findsOneWidget);
      expect(find.byKey(const Key('attention-trail-game')), findsOneWidget);
      await tester.tap(find.text(L.t('start')).last);
      await tester.pumpAndSettle();
      expect(GamePreset.isTransit, isTrue);
      expect(GamePreset.num('lvl', 0), 1);
      final step = find.byKey(const Key('stroop-intro-step'));
      expect(step, findsOneWidget);
      expect(find.byKey(const Key('stroop-stimulus')), findsNothing);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('1/6'), findsOneWidget);
      await tester.tap(
        find.byKey(Key('stroop-intro-${stroopColorsDefault[1].name}')),
      );
      await tester.pump();
      expect(find.byKey(const Key('stroop-intro-error')), findsOneWidget);
      expect(find.text('1/6'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(
          find.byKey(const Key('stroop-intro-color')),
          i < 3 ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const Key('stroop-intro-stimulus')),
          i < 3 ? findsNothing : findsOneWidget,
        );
        final ink = stroopColorsDefault[i % stroopColorsDefault.length];
        await tester.tap(find.byKey(Key('stroop-intro-${ink.name}')));
        await tester.pump();
      }
      expect(reports, isEmpty);
      expect(
        state.get('psygames_attention_trail_level_nzt48'),
        anyOf(isNull, '1'),
      );
      expect(state.get('psygames_attention_trail_stars_nzt48'), isNull);
      expect(state.get('psygames_stroop_level_nzt48'), isNull);
      await tester.tap(find.byKey(const Key('stroop-intro-begin')));
      await tester.pumpAndSettle();
      Future<void> win(int level) async {
        expect(GamePreset.num('lvl', 0), level);
        for (var i = 0; i < StroopLevel.of(level).trials; i++) {
          final stimulus = tester.widget<Text>(
            find.byKey(const Key('stroop-stimulus')),
          );
          final color = stimulus.style!.color!.toARGB32() & 0xFFFFFF;
          final ink = stroopColorsDefault.firstWhere(
            (c) => int.parse(c.hex.substring(1), radix: 16) == color,
          );
          clock += 300;
          await tester.tap(find.byKey(Key('stroop-answer-${ink.name}')));
          await tester.pump();
          await tester.pump(
            const Duration(milliseconds: stroopFeedbackMs + 30),
          );
        }
        await tester.pumpAndSettle();
      }

      await win(1);
      expect(find.text('2 / $count'), findsOneWidget);
      expect(state.get('psygames_attention_trail_level_nzt48'), '2');
      expect(state.get('psygames_stroop_level_nzt48'), isNull);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'stroop');
      await tester.tap(find.text(L.t('start')).last);
      await tester.pumpAndSettle();
      expect(step, findsNothing);
      await win(2);
      expect(find.text('3 / $count'), findsOneWidget);
      expect(state.get('psygames_attention_trail_level_nzt48'), '3');
      expect(reports, hasLength(2));
    },
  );

  testWidgets('closing practice leaves the trail untouched; skip is explicit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'psygames_sound_enabled': 'false'});
    final state = await SharedState.open();
    await L.load('ru');
    final plan = AttentionPlan.decode(
      File(AttentionPlan.asset).readAsStringSync(),
    );
    LevelTransition.resolve = (route) =>
        route == '/games/stroop' ? (state) => StroopScreen(state: state) : null;
    await tester.pumpWidget(
      MaterialApp(
        home: AttentionTrailScreen(state: state, plan: plan),
      ),
    );
    await tester.pumpAndSettle();
    final step = find.byKey(const Key('stroop-intro-step'));
    Future<void> offer() async {
      await tester.tap(find.text(L.t('start')).last);
      await tester.pumpAndSettle();
      expect(step, findsOneWidget);
    }

    await offer();
    await tester.tap(find.byKey(const Key('stroop-intro-close')));
    await tester.pumpAndSettle();
    expect(find.byType(StroopScreen), findsNothing);
    expect(
      state.get('psygames_attention_trail_level_nzt48'),
      anyOf(isNull, '1'),
    );
    expect(state.get('psygames_attention_trail_stars_nzt48'), isNull);
    expect(state.get('psygames_attention_trail_intro_v1_nzt48'), isNull);
    await offer();
    await tester.tap(find.byKey(const Key('stroop-intro-skip')));
    await tester.pumpAndSettle();
    expect(step, findsNothing);
    expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
    expect(GamePreset.num('lvl', 0), 1);
    expect(state.get('psygames_attention_trail_intro_v1_nzt48'), '1');
    expect(state.get('psygames_attention_trail_stars_nzt48'), isNull);
  });

  testWidgets(
    'a reopened Stroop task restores the stimulus and its original deadline',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_stroop_level_nzt48': '9',
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final oldDelay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() => LevelTransition.closeDelay = oldDelay);
      LevelTransition.resolve = (route) => route == '/games/stroop'
          ? (state) => StroopScreen(state: state)
          : null;
      final stimulus = find.byKey(const Key('stroop-stimulus'));
      final map = find.byType(AttentionTrailScreen);

      Map checkpoint() {
        final item = state.snapshot().entries.singleWhere(
          (entry) =>
              entry.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(item.value) as Map)['state'] as Map;
      }

      Future<void> start() async {
        await tester.tap(find.text(L.t('start')).last);
        for (var i = 0; i < 25 && stimulus.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(stimulus, findsOneWidget);
        expect(GamePreset.str('trailTask'), '/games/stroop|regular|1');
        await tester.pumpAndSettle();
      }

      Future<void> answer() async {
        final text = tester.widget<Text>(stimulus);
        final hex = text.style!.color!.toARGB32() & 0xFFFFFF;
        final ink = stroopColorsDefault.firstWhere(
          (color) => int.parse(color.hex.substring(1), radix: 16) == hex,
        );
        await tester.tap(find.byKey(Key('stroop-answer-${ink.name}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      }

      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start();
      await answer();
      await tester.pump(const Duration(milliseconds: 450));
      final before = tester.widget<Text>(stimulus);
      Navigator.of(tester.element(find.byType(StroopScreen))).pop();
      await tester.pumpAndSettle();
      expect(map, findsOneWidget);
      final saved = checkpoint();
      expect(saved['answers'], hasLength(1));
      final activeMs = saved['activeMs'] as int;
      expect(activeMs, inInclusiveRange(450, 650));
      final schedule = saved['schedule'];
      await tester.pump(const Duration(seconds: 9));
      await start();
      final after = tester.widget<Text>(stimulus);
      expect(after.data, before.data);
      expect(after.style?.color, before.style?.color);
      expect(checkpoint()['schedule'], schedule);
      expect(checkpoint()['answers'], saved['answers']);
      expect(find.text('2/20'), findsOneWidget);
      await tester.pump(
        Duration(milliseconds: StroopLevel.of(1).windowMs - activeMs + 25),
      );
      expect(
        (checkpoint()['answers'] as List)[1]['choice'],
        isNull,
        reason: 'time outside the task does not consume, or reset, the response window',
      );
      await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      for (var i = 2; i < 20; i++) {
        await answer();
      }
      await tester.pumpAndSettle();
      expect(state.get('psygames_attention_trail_level_nzt48'), '2');
      expect(state.get('psygames_stroop_level_nzt48'), '9');
      expect(
        state.snapshot().keys.where(
          (key) => key.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    },
  );

  for (final tag in ['flanker', 'simon']) {
    testWidgets('$tag restores fixation, the stimulus and recorded reaction', (
      tester,
    ) async {
      final isFlanker = tag == 'flanker';
      final route = '/games/$tag';
      final personalKey = 'psygames_${tag}_level_nzt48';
      final feedbackMs = isFlanker ? flankerFeedbackMs : simonFeedbackMs;
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere((s) => s.key == '$route|regular|1');
      expect(index, greaterThan(0));
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_attention_trail_level_nzt48': '${index + 1}',
        personalKey: '8',
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final oldDelay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() => LevelTransition.closeDelay = oldDelay);
      LevelTransition.resolve = (candidate) => candidate != route
          ? null
          : (s) => isFlanker ? FlankerScreen(state: s) : SimonScreen(state: s);
      final screen = find.byType(isFlanker ? FlankerScreen : SimonScreen);
      final stimulus = isFlanker
          ? find.byType(FlankerRow)
          : find.byWidgetPredicate(
              (widget) =>
                  widget is SimonStimulus && widget.shown && !widget.preview,
            );

      Object visibleTrial() {
        if (isFlanker) {
          final trial = tester.widget<FlankerRow>(stimulus).trial;
          return (
            trial.center,
            trial.kind,
            trial.flankers?.map((d) => d.name).join(),
          );
        }
        final trial = tester.widget<SimonStimulus>(stimulus).trial;
        return (trial.color, trial.position, trial.kind);
      }

      Map checkpoint() {
        final item = state.snapshot().entries.singleWhere(
          (entry) =>
              entry.key.startsWith('psygames_resume_trail_attention_trail_'),
        );
        return (jsonDecode(item.value) as Map)['state'] as Map;
      }

      Future<void> start({bool fast = false}) async {
        await tester.tap(find.text(L.t('start')).last);
        if (fast) {
          final controls = find.byKey(Key('$tag-answer-left'));
          for (var i = 0; i < 10 && controls.evaluate().isEmpty; i++) {
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(controls, findsOneWidget);
        } else {
          await tester.pumpAndSettle();
        }
        expect(screen, findsOneWidget);
      }

      Future<void> leave() async {
        Navigator.of(tester.element(screen)).pop();
        await tester.pumpAndSettle();
        expect(screen, findsNothing);
      }

      Future<void> waitForStimulus() async {
        for (var i = 0; i < 50 && stimulus.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(stimulus, findsOneWidget);
      }

      Future<void> answer() async {
        final side = isFlanker
            ? tester.widget<FlankerRow>(stimulus).trial.center.name
            : simon
                  .correctSide(
                    tester.widget<SimonStimulus>(stimulus).trial.color,
                  )
                  .name;
        await tester.tap(find.byKey(Key('$tag-answer-$side')));
        await tester.pump();
        await tester.pump(Duration(milliseconds: feedbackMs + 30));
      }

      await tester.pumpWidget(
        MaterialApp(
          home: AttentionTrailScreen(state: state, plan: plan),
        ),
      );
      await tester.pumpAndSettle();
      await start(fast: true);
      await tester.pump(const Duration(milliseconds: 80));
      expect(stimulus, findsNothing);
      await leave();
      final beforeFixation = checkpoint();
      expect(beforeFixation['phase'], 'fixation');
      final fixationMs = beforeFixation['phaseMs'] as int;
      expect(fixationMs, greaterThan(0));
      await tester.pump(const Duration(seconds: 9));
      await start();
      final reopened = checkpoint();
      expect(reopened['schedule'], beforeFixation['schedule']);
      if (reopened['phase'] == 'fixation') {
        expect(reopened['phaseMs'], fixationMs);
      } else {
        expect(reopened['phase'], 'stimulus');
        expect(reopened['elapsedMs'] as int, greaterThan(fixationMs));
        expect(stimulus, findsOneWidget);
      }
      await waitForStimulus();
      await tester.pump(const Duration(milliseconds: 200));
      await answer();
      await waitForStimulus();
      final before = visibleTrial();
      await tester.pump(const Duration(milliseconds: 500));
      await leave();
      final active = checkpoint();
      final activeMs = active['phaseMs'] as int;
      expect(active['phase'], 'stimulus');
      expect(activeMs, inInclusiveRange(500, 530));
      expect(active['answers'], hasLength(1));
      final firstAnswer = (active['answers'] as List).single as Map;
      expect(firstAnswer['elapsedMs'], inInclusiveRange(200, 700));
      await tester.pump(const Duration(seconds: 9));
      await start();
      expect(visibleTrial(), before);
      expect(checkpoint()['schedule'], active['schedule']);
      expect(checkpoint()['answers'], active['answers']);
      expect(find.text('${firstAnswer['elapsedMs']}'), findsOneWidget);
      final window = isFlanker
          ? FlankerLevel.of(1).windowMs
          : simon.SimonLevel.of(1).windowMs;
      await tester.pump(Duration(milliseconds: window - activeMs + 25));
      final answers = checkpoint()['answers'] as List;
      expect(answers, hasLength(2));
      expect(answers.last['choice'], isNull);
      await tester.pump(Duration(milliseconds: feedbackMs + 30));
      final total = (active['schedule'] as List).length;
      for (var i = 2; i < total; i++) {
        await waitForStimulus();
        await answer();
      }
      await tester.pumpAndSettle();
      expect(state.get('psygames_attention_trail_level_nzt48'), '${index + 2}');
      expect(state.get(personalKey), '8');
      expect(
        state.snapshot().keys.where(
          (key) => key.startsWith('psygames_resume_trail_attention_trail_'),
        ),
        isEmpty,
      );
    });
  }

  testWidgets('a completed old map offers no duplicate final task', (
    tester,
  ) async {
    final plan = AttentionPlan.decode(
      File(AttentionPlan.asset).readAsStringSync(),
    );
    final last = plan.steps.length;
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_attention_trail_level_nzt48': '$last',
      'psygames_attention_trail_best_nzt48': '$last',
      'psygames_attention_trail_stars_nzt48': '{"$last":3}',
      attentionTrailOrderKey('nzt48'): jsonEncode([
        for (final step in plan.steps) step.toJson(),
      ]),
    });
    final state = await SharedState.open();
    await L.load('ru');
    await tester.pumpWidget(
      MaterialApp(
        home: AttentionTrailScreen(state: state, plan: plan),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(L.t('done')), findsOneWidget);
    expect(find.byKey(const Key('game-start')), findsNothing);
    expect(state.get('psygames_attention_trail_level_nzt48'), '$last');
  });
}

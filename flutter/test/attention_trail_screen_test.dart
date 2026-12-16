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
import 'package:psygames_flutter/games/stroop_emotional/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';

String _attemptKey(String id) =>
    'psygames_resume_trail_attention_trail_${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}___shared__';

void main() {
  setUp(() {
    GamePreset.clear();
    LevelRules.debugSetTable({});
    rootBundle.evict(AttentionPlan.asset);
  });
  tearDown(() {
    GamePreset.clear();
    LevelRules.debugSetTable(null);
    LevelTransition.resolve = (_) => null;
  });
  testWidgets(
    'clean profile completes untimed practice then rotates after one graded round',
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
          : HybridApp.native[HybridApp.routeOf(route)];
      final oldDelay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() => LevelTransition.closeDelay = oldDelay);
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native['/games/attention-trail']!(state)),
      );
      await tester.pumpAndSettle();
      final map = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(map.current, 1);
      expect(map.last, count);
      expect(find.text(L.t('stroop')), findsNothing);
      await tester.tap(find.byKey(const Key('hub-trail-settings')));
      await tester.pumpAndSettle();
      final cadence = find.byKey(const Key('trail-settings-cadence'));
      final list = tester.widget<ListView>(
        find.ancestor(of: cadence, matching: find.byType(ListView)),
      );
      final games = (list.childrenDelegate as SliverChildListDelegate).children
          .whereType<CheckboxListTile>();
      expect(games, hasLength(8));
      expect(games.every((game) => game.value == true), isTrue);
      expect(
        games.map((game) => game.key),
        contains(const ValueKey('trail-settings-game-/games/roll-and-bank')),
      );
      await tester.tap(find.byKey(const Key('trail-settings-apply')));
      await tester.pumpAndSettle();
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
        state.get('psygames_attention_trail_level___shared__'),
        anyOf(isNull, '1'),
      );
      expect(state.get('psygames_attention_trail_stars___shared__'), isNull);
      expect(state.get('psygames_stroop_level___shared__'), isNull);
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
      expect(GamePreset.str('trailTask'), '/games/choice-rt|regular|1');
      expect(state.get('psygames_attention_trail_level___shared__'), '2');
      expect(state.get('psygames_stroop_level___shared__'), isNull);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'stroop');
      expect(step, findsNothing);
    },
  );

  testWidgets(
    'settings preserve a started Stroop round and change only the next game',
    (t) async {
      const host = 'attention_trail';
      const profile = 'nzt48';
      const current = '/games/stroop|regular|2';
      const first = '/games/stroop|regular|1';
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_attention_trail_level___shared__': '2',
        'psygames_attention_trail_stars___shared__': '{"1":3}',
        'psygames_stroop_level___shared__': '7',
        'psygames_sound_enabled': 'false',
        attentionTrailOrderKey(profile): jsonEncode([
          for (final step in plan.steps) step.toJson(),
        ]),
      });
      final state = await SharedState.open();
      final schedules = TrailProfileScheduleStore(state, hub: host);
      await schedules.save(
        profile,
        TrailProfileScheduleState(
          selectedGames: const ['/games/stroop', '/games/roll-and-bank'],
          protectedPrefix: const [first, current],
        ),
      );
      await L.load('ru');
      final delay = LevelTransition.closeDelay;
      LevelTransition.closeDelay = Duration.zero;
      addTearDown(() => LevelTransition.closeDelay = delay);
      var clock = 0;
      LevelTransition.resolve = (route) => route == '/games/stroop'
          ? (s) => StroopScreen(state: s, clock: () => clock)
          : HybridApp.native[HybridApp.routeOf(route)];
      final navigator = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: HybridApp.native['/games/attention-trail']!(state),
        ),
      );
      await t.pumpAndSettle();
      final gear = find.byKey(const Key('hub-trail-settings'));
      final start = find.byKey(const Key('attention-trail-start'));
      final stimulus = find.byKey(const Key('stroop-stimulus'));
      Future<void> answer() async {
        final frame = t.widget<Text>(stimulus);
        final hex = frame.style!.color!.toARGB32() & 0xFFFFFF;
        final ink = stroopColorsDefault.firstWhere(
          (color) => int.parse(color.hex.substring(1), radix: 16) == hex,
        );
        clock += 300;
        await t.tap(find.byKey(Key('stroop-answer-${ink.name}')));
        await t.pump();
        await t.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
      }

      await t.tap(start);
      await t.pumpAndSettle();
      expect(GamePreset.str('trailTask'), current);
      await answer();
      navigator.currentState!.pop();
      await t.pumpAndSettle();
      final saved = state.get(_attemptKey(current));
      expect(saved, isNotNull);

      await t.tap(gear);
      await t.pumpAndSettle();
      await t.tap(
        find.byKey(const ValueKey('trail-settings-game-/games/stroop')),
      );
      final pace = find.byKey(const Key('trail-settings-cadence'));
      await t.enterText(pace, '2');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('trail-settings-apply')));
      await t.pumpAndSettle();
      expect(schedules.read(profile)!.selectedGames, {'/games/roll-and-bank'});
      expect(schedules.read(profile)!.levelsPerGame, 2);
      expect(schedules.read(profile)!.protectedPrefix, [first, current]);
      expect(state.get(_attemptKey(current)), saved);
      expect(state.get('psygames_attention_trail_stars___shared__'), '{"1":3}');
      final map = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(map.current, 2);
      expect(
        map.last,
        2 +
            plan.steps
                .where((step) => step.route == '/games/roll-and-bank')
                .length,
      );

      await t.tap(start);
      await t.pumpAndSettle();
      expect(GamePreset.str('trailTask'), current);
      final resumed =
          (jsonDecode(state.get(_attemptKey(current))!) as Map)['state'] as Map;
      expect(resumed['answers'], hasLength(1));
      for (var i = 1; i < StroopLevel.of(2).trials; i++) {
        await answer();
      }
      await t.pumpAndSettle();
      expect(GamePreset.str('trailTask'), '/games/roll-and-bank|regular|1');
      expect(state.get('psygames_attention_trail_level___shared__'), '3');
      expect(state.get('psygames_stroop_level___shared__'), '7');
    },
  );

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Attention trail retries Stroop and goes from three wins to Emotional Stroop (returning=$returning)',
      (t) async {
        const hub = '/games/attention-conflict';
        const trail = '/games/attention-trail';
        const levelKey = 'psygames_attention_trail_level___shared__';
        const starsKey = 'psygames_attention_trail_stars___shared__';
        const personal = 'psygames_stroop_level___shared__';
        const personalStars = 'psygames_stroop_stars___shared__';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'psygames_sound_enabled': 'false',
          if (returning) personal: '6',
          if (returning) personalStars: '{"5":2}',
        });
        var state = await SharedState.open();
        // Legacy opening remains reachable for a profile that already owns
        // those positions; a fresh default is exercised separately above.
        final plan = AttentionPlan.decode(
          File(AttentionPlan.asset).readAsStringSync(),
        );
        await TrailProfileScheduleStore(state, hub: 'attention_trail').save(
          'nzt48',
          TrailProfileScheduleState(
            protectedPrefix: plan.steps.take(4).map((step) => step.key),
          ),
        );
        await L.load('ru');
        final delay = LevelTransition.closeDelay;
        final effects = LevelResult.effects;
        final resolve = LevelTransition.resolve;
        addTearDown(() {
          LevelTransition.closeDelay = delay;
          LevelResult.effects = effects;
          LevelTransition.resolve = resolve;
        });
        LevelTransition.closeDelay = const Duration(seconds: 2);
        LevelResult.effects = true;
        var clock = 0;
        LevelTransition.resolve = (path) => path == '/games/stroop'
            ? (state) => StroopScreen(state: state, clock: () => clock)
            : HybridApp.native[HybridApp.routeOf(path)];
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        final start = find.byKey(const Key('attention-trail-start'));
        final stimulus = find.byKey(const Key('stroop-stimulus'));
        final result = find.byType(LevelResult);
        final journey = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        Future<void> frames(bool Function() condition) async {
          for (var i = 0; i < 150 && !condition(); i++) {
            await t.pump(const Duration(milliseconds: 50));
          }
          expect(condition(), isTrue);
        }

        Future<void> ready(Finder f) async {
          await t.runAsync(() async {
            for (var i = 0; i < 85 && f.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 12));
              await t.pump(const Duration(milliseconds: 25));
            }
          });
          expect(f, findsOneWidget);
        }

        Future<void> open() async {
          final chosen = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(const Key('hub-card-$trail'));
          await ready(card);
          await t.pumpAndSettle();
          final cards = find.byWidgetPredicate(
            (v) =>
                v.key is ValueKey<String> &&
                (v.key! as ValueKey<String>).value.startsWith('hub-card-'),
          );
          expect(
            cards.evaluate().first.widget.key,
            const Key('hub-card-$trail'),
          );
          await t.tap(card);
          await t.pumpAndSettle();
          expect((await chosen)?.route, trail);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[trail]!(state)),
          );
          await ready(start);
          await t.pumpAndSettle();
        }

        ({String? word, int ink}) readStimulus() {
          final frame = t.widget<Text>(stimulus);
          return (
            word: frame.data,
            ink: frame.style!.color!.toARGB32() & 0xFFFFFF,
          );
        }

        Future<void> play(int level, {required bool correct}) async {
          expect(GamePreset.str('trailTask'), '/games/stroop|regular|$level');
          expect(GamePreset.num('lvl', 0), level);
          for (var i = 0; i < StroopLevel.of(level).trials; i++) {
            final ink = readStimulus().ink;
            final answer = stroopColorsDefault.firstWhere(
              (c) =>
                  (int.parse(c.hex.substring(1), radix: 16) == ink) == correct,
            );
            clock += 300;
            await t.tap(find.byKey(Key('stroop-answer-${answer.name}')));
            await t.pump();
            await t.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
          }
          await frames(() => result.evaluate().isNotEmpty);
          expect(t.widget<LevelResult>(result).report?.goalMet, correct);
        }

        await open();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(start);
        await t.pumpAndSettle();
        final skip = find.byKey(const Key('stroop-intro-skip'));
        if (returning) {
          expect(skip, findsNothing);
        } else {
          await t.tap(skip);
          await t.pumpAndSettle();
        }
        final opening = readStimulus();
        final attempt = GamePreset.str('ladderRun');
        await play(1, correct: false);
        expect(state.get(levelKey) ?? '1', '1');
        expect(state.get(starsKey), isNull);
        expect(journey, findsNothing);
        final retry = find.byKey(const Key('level-result-next'));
        await frames(() => retry.hitTestable().evaluate().isNotEmpty);
        await t.tap(retry);
        await t.pumpAndSettle();
        expect(GamePreset.str('ladderRun'), isNot(attempt));
        expect(readStimulus(), opening);

        final won = <String, int>{};
        for (var level = 1; level <= 3; level++) {
          await play(level, correct: true);
          await frames(() => journey.evaluate().isNotEmpty);
          final from = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(from));
          await frames(() => journey.evaluate().isEmpty);
          await t.pumpAndSettle();
          won['$level'] = 3;
          expect(jsonDecode(state.get(starsKey)!), won);
          expect(state.get(levelKey), '${level + 1}');
        }

        await ready(find.byType(EmoStroopScreen));
        expect(
          GamePreset.str('trailTask'),
          '/games/stroop-emotional|regular|1',
        );
        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await open();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expect(jsonDecode(state.get(starsKey)!), won);
        expect(state.get(personal), returning ? '6' : null);
        expect(state.get(personalStars), returning ? '{"5":2}' : null);
      },
    );
  }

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
      state.get('psygames_attention_trail_level___shared__'),
      anyOf(isNull, '1'),
    );
    expect(state.get('psygames_attention_trail_stars___shared__'), isNull);
    expect(state.get('psygames_attention_trail_intro_v1___shared__'), isNull);
    await offer();
    await tester.tap(find.byKey(const Key('stroop-intro-skip')));
    await tester.pumpAndSettle();
    expect(step, findsNothing);
    expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
    expect(GamePreset.num('lvl', 0), 1);
    expect(state.get('psygames_attention_trail_intro_v1___shared__'), '1');
    expect(state.get('psygames_attention_trail_stars___shared__'), isNull);
  });

  testWidgets(
    'a reopened Stroop task restores the stimulus and its original deadline',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_stroop_level___shared__': '9',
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
      expect(state.get('psygames_attention_trail_level___shared__'), '2');
      expect(state.get('psygames_stroop_level___shared__'), '9');
      expect(state.get(_attemptKey('/games/stroop|regular|1')), isNull);
      expect(GamePreset.str('trailTask'), plan.steps[1].key);
    },
  );

  for (final tag in ['flanker', 'simon']) {
    testWidgets('$tag restores fixation, the stimulus and recorded reaction', (
      tester,
    ) async {
      final isFlanker = tag == 'flanker';
      final route = '/games/$tag';
      final personalKey = 'psygames_${tag}_level___shared__';
      final feedbackMs = isFlanker ? flankerFeedbackMs : simonFeedbackMs;
      final plan = AttentionPlan.decode(
        File(AttentionPlan.asset).readAsStringSync(),
      );
      final index = plan.steps.indexWhere((s) => s.key == '$route|regular|1');
      expect(index, greaterThan(0));
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_attention_trail_level___shared__': '${index + 1}',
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
      expect(state.get('psygames_attention_trail_level___shared__'), '${index + 2}');
      expect(state.get(personalKey), '8');
      expect(state.get(_attemptKey(plan.steps[index].key)), isNull);
      expect(GamePreset.str('trailTask'), plan.steps[index + 1].key);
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
      'psygames_attention_trail_level___shared__': '$last',
      'psygames_attention_trail_best___shared__': '$last',
      'psygames_attention_trail_stars___shared__': '{"$last":3}',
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
    expect(find.text(L.t('outcomeAllLevelsComplete')), findsOneWidget);
    expect(find.byKey(const Key('attention-trail-start')), findsNothing);
    expect(state.get('psygames_attention_trail_level___shared__'), '$last');
  });
}

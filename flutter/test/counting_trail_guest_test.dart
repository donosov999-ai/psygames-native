import 'dart:io';

import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/counting_trail/guest.dart';
import 'package:psygames_flutter/games/counting_trail/plan.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

import 'package:psygames_flutter/games/pattern/model.dart' as pattern;

List<int> visibleCells(WidgetTester tester) => [
  for (var i = 0; i < 9; i++)
    int.parse(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(Key('cell$i')),
              matching: find.byType(Text),
            ),
          )
          .data!,
    ),
];

Future<void> solve(WidgetTester tester, Step step) async {
  if (step.route == '/games/counter') {
    for (var round = 0; round < step.rounds!; round++) {
      final target = int.parse(
        tester.widget<Text>(find.byKey(const Key('target'))).data!,
      );
      final cells = visibleCells(tester);
      final pairs = [
        for (var i = 0; i < cells.length; i++)
          for (var j = i + 1; j < cells.length; j++)
            if (cells[i] + cells[j] == target) [i, j],
      ];
      for (final i in pairs.first) {
        await tester.tap(find.byKey(Key('cell$i')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 805));
    }
  } else {
    final rng = pattern.createRng(step.taskId);
    for (var i = 0; i < step.rounds!; i++) {
      final sequence = pattern.makeSequence(step.gameLevel, rng);
      pattern.makeOptions(
        sequence.answer,
        rng,
        tail: pattern.tailLure(sequence.items),
      );
      await tester.tap(find.byKey(Key('ответ${sequence.answer}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 805));
    }
  }
}

Future<void> lose(WidgetTester tester, Step step) async {
  for (var i = 0; i < step.rounds!; i++) {
    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(milliseconds: 705));
  }
}

Object firstFrame(WidgetTester tester) => visibleCells(tester);

Future<void> ready(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 90 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await tester.pump(const Duration(milliseconds: 30));
    }
  });
  expect(finder, findsOneWidget);
}

void main() {
  for (final returning in [false, true]) {
    testWidgets(
      'pinned Counting card: three wins, retry and reopen (returning=$returning)',
      (tester) async {
        useFakeGameClock(tester);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final effects = LevelResult.effects;
        final delay = LevelTransition.closeDelay;
        LevelResult.effects = true;
        LevelTransition.closeDelay = const Duration(seconds: 2);
        addTearDown(() {
          LevelResult.effects = effects;
          LevelTransition.closeDelay = delay;
          GamePreset.clear();
        });
        const profile = 'nzt48';
        const kind = HubTrailKind.counting;
        const hub = '/games/counting-hub';
        const route = '/games/counting-trail';
        const levelKey = 'psygames_counter_level_$profile';
        const starsKey = 'psygames_counter_stars_$profile';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': profile,
          if (returning) levelKey: '12',
          if (returning) starsKey: '{"11":3}',
        });
        var state = await SharedState.open();
        GamePreset.set({CatalogOptions.orderParam: 'alphabet'});
        final steps = readTrail(File(trailAsset).readAsStringSync());
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          profile,
          TrailProfileScheduleState(
            protectedPrefix: steps.take(4).map((step) => step.taskId),
          ),
        );
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        final start = find.byKey(const Key('authored-trail-start'));
        Future<void> open() async {
          final selected = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(const Key('hub-card-$route'));
          await ready(tester, card);
          await tester.pumpAndSettle();
          final cards = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('hub-card-'),
          );
          expect(
            cards.evaluate().first.widget.key,
            const Key('hub-card-$route'),
          );
          await tester.tap(card);
          await tester.pumpAndSettle();
          expect((await selected)?.route, route);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await ready(tester, start);
          await tester.pumpAndSettle();
        }

        final journey = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        final progress = <String, int>{};
        Map<String, int> saved() =>
            AuthoredTrailProgress.read(state, profile, kind.host);
        Future<void> outcome(bool passed) async {
          final result = find.byType(LevelResult);
          await ready(tester, result);
          expect(tester.widget<LevelResult>(result).report?.goalMet, passed);
        }

        await open();
        expect(
          tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(GamePreset.str('trailTask'), steps.first.taskId);
        final frame = firstFrame(tester);
        final attempt = GamePreset.str('ladderRun');
        // Stop on the first rendered result; a single long timeout pump can
        // also expire the shell's result window before the retry is tappable.
        final end = find.byType(LevelResult);
        for (var tick = 0; tick < 420 && end.evaluate().isEmpty; tick++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await outcome(false);
        expect(saved(), isEmpty);
        expect(journey, findsNothing);
        final retry = find.byKey(const Key('level-result-next'));
        await tester.pump(const Duration(milliseconds: 320));
        await tester.ensureVisible(retry);
        await tester.pump();
        expect(retry.hitTestable(), findsOneWidget);
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(GamePreset.str('ladderRun'), isNot(attempt));
        expect(firstFrame(tester), frame);

        for (final step in steps.take(3)) {
          expect(GamePreset.str('trailTask'), step.taskId);
          await solve(tester, step);
          await outcome(true);
          await tester.pump(LevelTransition.closeDelay);
          await ready(tester, journey);
          final before = tester.getCenter(cat);
          await tester.pump(VictoryTrailTiming.departure);
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.getCenter(cat), isNot(before));
          for (
            var frame = 0;
            frame < 45 && journey.evaluate().isNotEmpty;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(journey, findsNothing);
          await tester.pumpAndSettle();
          progress[step.taskId] = 3;
          expect(saved(), progress);
        }

        expect(GamePreset.str('trailTask'), steps[3].taskId);
        nav.pop();
        await tester.pumpAndSettle();
        nav.pop();
        await tester.pumpAndSettle();
        state = await SharedState.open();
        await open();
        expect(
          tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expect(saved(), progress);
        expect(state.get(levelKey), returning ? '12' : null);
        expect(state.get(starsKey), returning ? '{"11":3}' : null);
      },
    );
  }

  testWidgets(
    'three authored guest wins, defeat, exit and deterministic reopen',
    (tester) async {
      await L.load('ru');
      final steps = readTrail(File(trailAsset).readAsStringSync());
      useFakeGameClock(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() {
        LevelResult.effects = effects;
        GamePreset.clear();
      });
      const guest = 'counter';
      SharedPreferences.setMockInitialValues({
        'psygames_${guest}_level_nzt48': '12',
        'psygames_${guest}_stars_nzt48': '{"11":3}',
      });
      final state = await SharedState.open();
      final navigator = GlobalKey<NavigatorState>();
      final host = LevelLadder(
        gameId: 'test_counting_trail',
        store: SharedLevelStore(state),
        failStreakThreshold: 999,
      );
      LevelLadder.newScreen();
      await host.load();
      TransitOutcome? result;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                key: const Key('open-test-step'),
                onPressed: () async {
                  do {
                    result = await playStep(
                      context,
                      state,
                      host,
                      steps[host.level - 1],
                    );
                  } while (context.mounted &&
                      result == TransitOutcome.passed &&
                      host.level <= 3);
                },
                child: const Text('Play'),
              ),
            ),
          ),
        ),
      );
      Future<void> launch() async {
        result = null;
        await tester.tap(find.byKey(const Key('open-test-step')));
        await tester.pumpAndSettle();
      }

      Future<void> finish() async {
        await tester.pump();
        await tester.pump(
          LevelTransition.closeDelay + const Duration(milliseconds: 100),
        );
        await tester.pumpAndSettle();
      }

      expect(host.level, 1);
      await launch();
      final frame = firstFrame(tester);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(result, TransitOutcome.left);
      expect(host.level, 1);

      await launch();
      expect(firstFrame(tester), frame);
      await lose(tester, steps.first);
      await finish();
      expect(result, TransitOutcome.failed);
      expect(host.level, 1);

      await launch();
      for (var step = 0; step < 3; step++) {
        expect(host.level, step + 1);
        await solve(tester, steps[step]);
        await finish();
        expect(result, TransitOutcome.passed);
        expect(host.level, step + 2);
      }
      expect((await host.stars()).keys, containsAll([1, 2, 3]));
      expect(state.get('psygames_${guest}_level_nzt48'), '12');
      expect(state.get('psygames_${guest}_stars_nzt48'), '{"11":3}');
      expect(
        state.snapshot().keys.where((key) => key.contains('_adaptive_')),
        isEmpty,
      );
    },
  );
}

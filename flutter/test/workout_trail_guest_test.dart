import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/workout_trail_guest.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/trail_step_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

const host = 'workout_test_trail';
const a = '/games/test-workout-a';
const b = '/games/test-workout-b';

void main() {
  Future<void> open(
    WidgetTester t,
    SharedState state,
    List<String> played,
    List<TransitOutcome> outcomes, {
    Set<String> nonDefaultGames = const {},
  }) async {
    AuthoredTrailStep step(String id, String route) =>
        AuthoredTrailStep(id, id, (_, _, ladder, {skipAction}) async {
          played.add(id);
          await ladder.win(report: false, emitOutcome: false, stars: 2);
          return TransitOutcome.passed;
        }, preview: TrailStepPreview(taskId: id, route: route));

    await t.pumpWidget(
      MaterialApp(
        home: AuthoredHubTrail(
          key: UniqueKey(),
          state: state,
          host: host,
          title: 'Trail',
          composition: AuthoredTrailComposition(
            hubRoute: '/games/test-workout-hub',
            trailRoute: '/games/test-workout-trail',
            rosterFromPlayable: true,
            defaultLevelsPerGame: null,
            nonDefaultGames: nonDefaultGames,
          ),
          load: () async => [step('a1', a), step('a2', a), step('b1', b)],
          workout: (
            route: a,
            fallback: const Text('Ordinary workout'),
            finish: (outcome) async => outcomes.add(outcome),
          ),
        ),
      ),
    );
    await t.runAsync(() async {
      for (var i = 0; i < 100 && outcomes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await t.pump(const Duration(milliseconds: 15));
      }
    });
    await t.pump();
  }

  testWidgets('two workouts advance real IDs, then respect saved exclusion', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final profile = state.activeProfile;
    final played = <String>[];
    final outcomes = <TransitOutcome>[];

    await open(t, state, played, outcomes);
    expect(played, ['a1']);
    expect(outcomes, [TransitOutcome.passed]);
    outcomes.clear();
    await open(t, state, played, outcomes);
    expect(played, ['a1', 'a2']);
    expect(outcomes, [TransitOutcome.passed]);
    expect(AuthoredTrailProgress.read(state, profile, host), {
      'a1': 2,
      'a2': 2,
    });

    final store = TrailProfileScheduleStore(state, hub: host);
    final saved = store.read(profile)!;
    expect(
      await store.save(
        profile,
        saved.withChoices(selectedGames: [b], levelsPerGame: null),
      ),
      isTrue,
    );
    outcomes.clear();
    await open(t, state, played, outcomes);
    expect(outcomes, [TransitOutcome.skipped]);
    expect(played, ['a1', 'a2']);
  });

  testWidgets('workout skips a game disabled by default', (t) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final played = <String>[];
    final outcomes = <TransitOutcome>[];
    await open(t, state, played, outcomes, nonDefaultGames: {a});
    expect(outcomes, [TransitOutcome.skipped]);
    expect(played, isEmpty);
  });

  testWidgets('the native workout opens and scores the actual Schulte table', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await t.runAsync(() => L.load('ru'));
    final store = TrailProfileScheduleStore(
      state,
      hub: HubTrailKind.search.host,
    );
    expect(
      await store.save(
        state.activeProfile,
        TrailProfileScheduleState(selectedGames: [SchulteTrailTable.route]),
      ),
      isTrue,
    );
    useFakeGameClock(t);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(430, 930);
    addTearDown(t.view.reset);

    GamePreset.set({
      'wu': '1',
      'progress': '1',
      'workoutTrail': '1',
      'quiet': '1',
      'wuRun': 'workout-run',
      'wuStep': '0',
      'wuAttempt': 'workout-attempt',
    });
    addTearDown(GamePreset.clear);
    final reports = <Map<String, dynamic>>[];
    SessionReport.sink = (raw) async =>
        reports.add(jsonDecode(raw) as Map<String, dynamic>);
    addTearDown(() => SessionReport.sink = null);

    final outcomes = <TransitOutcome>[];
    await t.pumpWidget(
      MaterialApp(
        home: WorkoutTrailGuest(
          state: state,
          route: SchulteTrailTable.route,
          fallback: () => const Text('Ordinary workout'),
          finish: (outcome) async => outcomes.add(outcome),
        ),
      ),
    );
    final firstCell = find.byKey(const Key('клетка0'));
    await t.runAsync(() async {
      for (var i = 0; i < 100 && firstCell.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump(const Duration(milliseconds: 25));
      }
    });
    expect(firstCell, findsOneWidget);
    await t.pump(const Duration(milliseconds: 350));
    final id = GamePreset.str('trailTask');
    expect(id, 'schulte/intro-3');
    final board = SchulteTrailTable.byId[id]!.deal();
    for (final value in board.sequence) {
      final index = board.items.indexOf(value);
      await t.tap(find.byKey(Key('клетка$index')));
      await t.pump(const Duration(milliseconds: 100));
    }
    final result = find.byType(LevelResult);
    expect(result, findsOneWidget);
    for (
      var i = 0;
      i < 20 && t.widget<LevelResult>(result).report?.goalMet == null;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(t.widget<LevelResult>(result).report?.goalMet, isTrue);
    expect(reports, hasLength(1));
    await t.pump(LevelTransition.closeDelay);
    await t.runAsync(() async {
      for (var i = 0; i < 100 && outcomes.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await t.pump(const Duration(milliseconds: 25));
      }
    });
    expect(outcomes, [TransitOutcome.passed]);
    expect(
      AuthoredTrailProgress.read(
        state,
        state.activeProfile,
        HubTrailKind.search.host,
      )[id],
      inInclusiveRange(1, 3),
    );
    expect(reports.single['details']['workout_trail_guest'], 'workout-attempt');
  });

  testWidgets(
    'night filter honors Sudoku defaults and explicit settings without stars',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final outcomes = <TransitOutcome>[];
      final store = TrailProfileScheduleStore(state, hub: '/games/sudoku');

      Future<void> tryLevel(String route) async {
        await t.pumpWidget(
          MaterialApp(
            home: WorkoutTrailGuest(
              key: UniqueKey(),
              state: state,
              route: route,
              selectionOnly: true,
              fallback: () => const Text('Quiet workout exercise'),
              finish: (outcome) async => outcomes.add(outcome),
            ),
          ),
        );
        await t.runAsync(() async {
          for (
            var i = 0;
            i < 100 &&
                outcomes.isEmpty &&
                find.text('Quiet workout exercise').evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
            await t.pump(const Duration(milliseconds: 20));
          }
        });
      }

      await tryLevel('/games/sudoku-samurai');
      expect(outcomes, [TransitOutcome.skipped]);
      expect(find.text('Quiet workout exercise'), findsNothing);

      outcomes.clear();
      await tryLevel('/games/sudoku');
      expect(find.text('Quiet workout exercise'), findsOneWidget);
      expect(outcomes, isEmpty);

      expect(
        await store.save(
          state.activeProfile,
          TrailProfileScheduleState(selectedGames: ['/games/sudoku-samurai']),
        ),
        isTrue,
      );
      await tryLevel('/games/sudoku');
      expect(outcomes, [TransitOutcome.skipped]);

      outcomes.clear();
      await tryLevel('/games/sudoku-samurai');
      expect(find.text('Quiet workout exercise'), findsOneWidget);
      expect(outcomes, isEmpty);
      expect(
        AuthoredTrailProgress.read(state, state.activeProfile, 'sudoku'),
        isEmpty,
      );
      expect(store.read(state.activeProfile)?.protectedPrefix, isEmpty);
    },
  );
}

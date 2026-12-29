import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_controller.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const original = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  List<String> schedule(TrailProfileScheduleState value) =>
      TrailProfileSchedule.build(
        catalog: original,
        idOf: (id) => id,
        gameOf: (id) => id[0],
        eligibleGames: const ['A', 'B', 'C'],
        defaultGames: const ['A', 'B', 'C'],
        selectedGames: value.selectedGames,
        levelsPerGame: value.levelsPerGame,
        protectedPrefix: value.protectedPrefix,
      );

  test(
    'keeps the exact current task and progress when settings are reopened',
    () async {
      const personalSave = '{"board":["unchanged"],"undo":[1]}';
      const trailStars = '{"A1":3}';
      SharedPreferences.setMockInitialValues({
        'psygames_personal_resume': personalSave,
        'psygames_search_tasks_v1_nzt48': trailStars,
      });
      final state = await SharedState.open();
      final store = TrailProfileScheduleStore(state, hub: 'search');
      final profile = state.activeProfile;
      expect(store.read(profile), isNull);
      final reached = TrailProfileScheduleState().protectThrough(original, 1);
      final updated = reached.withChoices(
        selectedGames: ['B', 'C'],
        levelsPerGame: 2,
      );
      expect(await store.save(profile, updated), isTrue);

      final reopened = await SharedState.open();
      final saved = TrailProfileScheduleStore(
        reopened,
        hub: 'search',
      ).read(profile)!;
      expect(saved.levelsPerGame, 2);
      expect(saved.selectedGames, {'B', 'C'});
      expect(saved.protectedPrefix, ['A1', 'A2']);
      final result = schedule(saved);
      expect(result, original);
      expect(result.firstWhere((task) => task != 'A1'), 'A2');
      expect(reopened.get('psygames_personal_resume'), personalSave);
      expect(reopened.get('psygames_search_tasks_v1_nzt48'), trailStars);
    },
  );

  test('a hub and profile have independent settings and stale surfaces cannot write', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    final search = TrailProfileScheduleStore(state, hub: 'search');
    final sorting = TrailProfileScheduleStore(state, hub: 'sorting');
    final old = TrailProfileScheduleState(
      selectedGames: ['A'],
      levelsPerGame: 3,
    );
    expect(await search.save('nzt48', old), isTrue);
    expect(sorting.read('nzt48'), isNull);
    await state.set('psygames_active_profile', 'kids');
    expect(search.read('kids'), isNull);
    final other = TrailProfileScheduleState(
      selectedGames: ['B'],
      levelsPerGame: 2,
    );
    expect(await search.save('kids', other), isTrue);
    expect(await search.save('nzt48', other), isFalse);
    expect(search.read('nzt48')!.selectedGames, {'A'});
    expect(search.read('kids')!.selectedGames, {'B'});
  });

  test('replay and stale progress cannot drop the anchored route', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final profile = state.activeProfile;
    final store = TrailProfileScheduleStore(state, hub: 'search');
    final reached = TrailProfileScheduleState().protectThrough(original, 2);
    expect(reached.protectThrough(original, 0), same(reached));
    expect(
      () => reached.protectThrough(['A1', 'B1', 'A2'], 1),
      throwsStateError,
    );
    await store.save(profile, reached);
    await expectLater(
      store.save(profile, TrailProfileScheduleState(protectedPrefix: ['A1'])),
      throwsStateError,
    );
    expect(store.read(profile)!.protectedPrefix, original.take(3));
    expect(
      () => TrailProfileScheduleState(selectedGames: []),
      throwsArgumentError,
    );
  });

  for (final (hub, positional) in [
    ('authored', false),
    ('spatial_rotation_trail', false),
    ('span_grid_trail', true),
    ('attention_trail', true),
  ]) {
    test('$hub drops unplayed disabled steps after Skip and restart', () async {
      const catalog = ['A1', 'B1', 'A2', 'B2', 'C1', 'B3', 'A3', 'C2', 'C3'];
      const stars = '{"B2":3}';
      const attempt = '{"id":"C1","moves":[1]}';
      SharedPreferences.setMockInitialValues({
        'trail_test_stars': stars,
        'trail_test_attempt': attempt,
      });
      var state = await SharedState.open();
      final profile = state.activeProfile;
      TrailProfileScheduleController<String> controller() =>
          TrailProfileScheduleController(
            store: TrailProfileScheduleStore(state, hub: hub),
            profile: profile,
            catalog: catalog,
            idOf: (id) => id,
            gameOf: (id) => id[0],
            games: [
              for (final id in ['A', 'B', 'C']) (id: id, label: id),
            ],
            defaultGames: ['A', 'B', 'C'],
            defaultLevelsPerGame: null,
            positionalProgress: positional,
            keepDisabledTask: (task, _) => const {'B2', 'C1'}.contains(task),
          );
      final first = controller();
      // Skip ahead; reaching A3 says nothing about an earlier B1 or B3.
      expect(await first.reach(first.route, 6), isTrue);
      final choice = TrailProfileScheduleState(selectedGames: ['A', 'C']);
      expect(await first.apply(choice), isTrue);
      final next = [for (final task in first.route) task];
      expect(next, isNot(contains('B1')));
      expect(next, isNot(contains('B3')));
      expect(next, containsAll(['A3', 'B2', 'C1']));
      if (positional) {
        expect(next[3], 'B2', reason: 'stars are stored at position 4');
        expect(next[4], 'C1', reason: 'the saved attempt is at position 5');
      }
      state = await SharedState.open();
      final reopened = controller();
      expect(await reopened.reconcileReached(), isTrue);
      expect(reopened.route, next);
      expect(
        await reopened.reach(reopened.route, reopened.route.length - 1),
        isTrue,
      );
      expect(state.get('trail_test_stars'), stars);
      expect(state.get('trail_test_attempt'), attempt);
    });
  }

  test(
    'first open repairs already-disabled slots saved by the old version',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final profile = state.activeProfile;
      final store = TrailProfileScheduleStore(state, hub: 'legacy');
      await store.save(
        profile,
        TrailProfileScheduleState(
          selectedGames: ['A'],
          protectedPrefix: ['A1', 'B1', 'B2'],
        ),
      );
      final controller = TrailProfileScheduleController(
        store: store,
        profile: profile,
        catalog: const ['A1', 'B1', 'B2', 'A2'],
        idOf: (String id) => id,
        gameOf: (id) => id[0],
        games: const [(id: 'A', label: 'A'), (id: 'B', label: 'B')],
        defaultGames: ['A', 'B'],
        keepDisabledTask: (task, _) => task == 'B2',
      );
      expect(await controller.reconcileReached(), isTrue);
      expect(controller.route, ['A1', 'B2', 'A2']);
      expect(store.read(profile)!.protectedPrefix, ['A1', 'B2']);
    },
  );
}

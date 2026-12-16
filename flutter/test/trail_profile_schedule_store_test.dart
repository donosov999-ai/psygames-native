import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';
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
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ПЕРЕНОС СТАРОГО ПРОГРЕССА ТРОП НИЧЕГО НЕ ОТНИМАЕТ (сведение троп на общий код, 2.75.28).
///
/// «Тропа памяти» и «Тропа внимания» хранили номер уровня и звёзды по номерам, «Пространство» —
/// свою запись, остальные тропы — запись у каждого профиля отдельно.
void main() {
  const host = 'span_grid_trail';
  String old(String what) => 'psygames_${host}_${what}___shared__';

  Future<SharedState> open(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'aurora', ...saved});
    return SharedState.open();
  }

  Future<void> adopt(SharedState state, List<String> order) => AuthoredTrailProgress.adoptNumbered(
    state, profile: state.activeProfile, host: host, order: order,
  );

  test('номер уровня и звёзды становятся заданиями, звёзд не прибавилось', () async {
    final state = await open({old('level'): '4', old('best'): '4', old('stars'): '{"2":3,"5":1}'});
    await adopt(state, ['a', 'b', 'c', 'd', 'e', 'f']);
    expect(AuthoredTrailProgress.read(state, 'aurora', host), {'b': 3, 'e': 1});
    expect(AuthoredTrailProgress.closed(state, 'aurora', host).keys, unorderedEquals(['a', 'b', 'c', 'e']));
    // Прежние записи целы: откат версии найдёт свой уровень.
    expect([state.get(old('level')), state.get(old('best')), state.get(old('stars'))], ['4', '4', '{"2":3,"5":1}']);
  });

  test('достигнутое больше текущего — берётся достигнутое', () async {
    final state = await open({old('level'): '2', old('best'): '5'});
    await adopt(state, ['a', 'b', 'c', 'd', 'e', 'f']);
    expect(AuthoredTrailProgress.closed(state, 'aurora', host).keys, ['a', 'b', 'c', 'd']);
  });

  test('перенос один раз: новые победы старыми номерами не затираются', () async {
    final state = await open({old('level'): '3', old('stars'): '{"1":1}'});
    await adopt(state, ['a', 'b', 'c']);
    await AuthoredTrailProgress.keep(state, 'aurora', host, {'a': 3, 'c': 2});
    await state.set(old('level'), '1');
    await adopt(state, ['x', 'y', 'z']);
    expect(AuthoredTrailProgress.read(state, 'aurora', host), {'a': 3, 'c': 2});
    expect(AuthoredTrailProgress.closed(state, 'aurora', host).keys, unorderedEquals(['a', 'b', 'c']));
  });

  test('новая победа не стирает пройденное без звезды', () async {
    final state = await open({old('level'): '3'});
    await adopt(state, ['a', 'b', 'c', 'd']);
    final progress = AuthoredTrailProgress(state, 'aurora', host, ['a', 'b', 'c', 'd'], 3);
    await progress.savePlayedStars(3, 2);
    expect(AuthoredTrailProgress.closed(state, 'aurora', host).keys, unorderedEquals(['a', 'b', 'c']));
    expect(AuthoredTrailProgress.read(state, 'aurora', host), {'c': 2});
    expect(progress.nextJourneyPosition(3), 4);
  });

  test('порядок заданий берётся у профиля, который прошёл дальше', () async {
    final state = await open(const {});
    final store = TrailProfileScheduleStore(state, hub: host);
    await store.save('aurora', TrailProfileScheduleState(protectedPrefix: ['a']));
    await TrailProfileScheduleStore(state, hub: 'other')
        .save('aurora', TrailProfileScheduleState(protectedPrefix: ['x', 'y', 'z']));
    await state.set('psygames_active_profile', 'nzt48');
    await store.save('nzt48', TrailProfileScheduleState(protectedPrefix: ['b', 'a']));
    await state.set('psygames_active_profile', 'aurora');
    expect(store.longestReached(), ['b', 'a']);
  });

  test('записи профилей сводятся в одну, лучшее остаётся', () async {
    final state = await open({
      'psygames_counting_hub_trail_tasks_v1_aurora': '{"a":1,"b":3}',
      'psygames_counting_hub_trail_tasks_v1_nzt48': '{"a":2,"c":1}',
      'psygames_search_hub_trail_tasks_v1_nzt48': '{"чужое":3}',
    });
    await AuthoredTrailProgress.unify(state, 'counting_hub_trail');
    for (final profile in ['aurora', 'nzt48', 'kids']) {
      expect(AuthoredTrailProgress.read(state, profile, 'counting_hub_trail'), {'a': 2, 'b': 3, 'c': 1});
    }
    // Второй раз старые записи уже не участвуют.
    await state.set('psygames_counting_hub_trail_tasks_v1_nzt48', '{"d":3}');
    await AuthoredTrailProgress.unify(state, 'counting_hub_trail');
    expect(AuthoredTrailProgress.read(state, 'aurora', 'counting_hub_trail').keys, isNot(contains('d')));
  });

  test('«Пространство»: звёзды и текущая ступень прежней тропы на месте', () async {
    final state = await open({
      SpatialTrailProgress.key('aurora'): jsonEncode({
        'current': 'c', 'done': ['a'], 'stars': {'a': 2, 'z': 3},
      }),
    });
    await TrailProfileScheduleStore(state, hub: spatialTrailSettingsHost)
        .save('aurora', TrailProfileScheduleState(protectedPrefix: ['a', 'b', 'c']));
    await SpatialTrailProgress.adopt(state, const ['z', 'c', 'b', 'a']);
    expect(AuthoredTrailProgress.read(state, 'aurora', spatialTrailSettingsHost), {'a': 2, 'z': 3});
    expect(AuthoredTrailProgress.closed(state, 'aurora', spatialTrailSettingsHost).keys,
        unorderedEquals(['a', 'b', 'z']));
  });

  test('«Пространство»: запись без закреплённого порядка держит свою ступень по каталогу', () async {
    final state = await open({
      SpatialTrailProgress.key('aurora'): jsonEncode({'current': 'c', 'stars': {'b': 2}}),
    });
    await SpatialTrailProgress.adopt(state, const ['a', 'b', 'c', 'd']);
    final ids = ['a', 'b', 'c', 'd'];
    expect(AuthoredTrailProgress(state, 'aurora', spatialTrailSettingsHost, ids, 1).nextJourneyPosition(1), 3);
  });

  test('карта «Ментальной ротации» и «Тропа пространства» видят победы друг друга', () async {
    final state = await open(const {});
    SpatialTrailProgress rotation(int level) => SpatialTrailProgress(
      state: state, profile: 'aurora', taskIds: const ['r1', 'r2', 'r3'], playedLevel: level,
    );
    // Сначала сыграли на карте, тропу ещё не открывали.
    await rotation(1).writeStars('', {1: 3});
    await rotation(3).markCurrent();
    await SpatialTrailProgress.adopt(state, const ['guest', 'r1', 'r2', 'r3']);
    // Выбор на карте — не пройденное в тропе: ничего, кроме победы, не закрыто.
    expect(AuthoredTrailProgress.closed(state, 'aurora', spatialTrailSettingsHost), {'r1': 3});
    // Потом ещё раз на карте — и в тропе.
    await rotation(3).markCurrent();
    await rotation(2).writeStars('', {2: 1});
    await AuthoredTrailProgress.keep(state, 'aurora', spatialTrailSettingsHost, {'guest': 2});
    expect(AuthoredTrailProgress.read(state, 'aurora', spatialTrailSettingsHost), {'r1': 3, 'r2': 1, 'guest': 2});
    expect(SpatialTrailProgress.read(state, 'aurora').stars, {'r1': 3, 'r2': 1, 'guest': 2});
    await rotation(3).markCurrent();
    await SpatialTrailProgress.adopt(state, const ['guest', 'r1', 'r2', 'r3']);
    expect(AuthoredTrailProgress.closed(state, 'aurora', spatialTrailSettingsHost).keys,
        unorderedEquals(['r1', 'r2', 'guest']));
  });
}

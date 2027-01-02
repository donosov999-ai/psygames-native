import 'dart:convert';
import 'dart:math' as math;

import '../../shell/authored_hub_trail.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/profile_schedule_store.dart';

const spatialTrailSettingsHost = 'spatial_rotation_trail';

/// Прогресс карты уровней «Ментальной ротации». Её задания входят и в «Тропу пространства»,
/// поэтому звёзды у них одни: запись тропы ведёт [AuthoredTrailProgress].
class SpatialTrailProgress
    implements LevelStore, StarsStore, TrailJourneyStore {
  SpatialTrailProgress({
    required this.state,
    required this.profile,
    required this.taskIds,
    required this.playedLevel,
  });

  final SharedState state;
  final String profile;
  final List<String> taskIds;
  final int playedLevel;

  static String key(String profile) =>
      SharedState.gamePreferenceKey('spatial_trail');

  static ({String? current, Map<String, int> stars}) read(
    SharedState state,
    String profile,
  ) {
    final own = _own(state, profile);
    return (
      current: own.current,
      stars: AuthoredTrailProgress.combine(
        own.stars, AuthoredTrailProgress.read(state, profile, spatialTrailSettingsHost),
      ),
    );
  }

  /// До 2.75.28 тропа вела свою запись. Один раз переносим её в общую: звёзды как есть, а
  /// пропущенное раньше текущей ступени закрыто без звезды — назад тропа не возвращается.
  static Future<void> adopt(SharedState state, List<String> catalog) async {
    final profile = state.activeProfile;
    final trail = AuthoredTrailProgress.key(profile, spatialTrailSettingsHost);
    if (state.get(trail) != null) return;
    final saved = _own(state, profile);
    final reached = TrailProfileScheduleStore(state, hub: spatialTrailSettingsHost).longestReached();
    // Закреплённого порядка нет только у самых давних записей: там шли по каталогу.
    final route = reached.isEmpty ? catalog : reached;
    final current = saved.map || saved.current == null ? -1 : route.indexOf(saved.current!);
    // Пишем и пустую запись: второй раз по старой ступени тропу двигать нельзя.
    await state.set(trail, jsonEncode({
      for (final id in route.take(math.max(0, current))) id: 0,
      ...saved.stars,
    }));
  }

  /// `map` — ступень выбрана на карте «Ментальной ротации», а не пройдена в тропе.
  static ({String? current, Map<String, int> stars, bool map}) _own(
    SharedState state,
    String profile,
  ) {
    final raw = state.get(key(profile));
    if (raw != null) {
      try {
        final value = jsonDecode(raw);
        if (value is Map) {
          final stars = <String, int>{};
          final stored = value['stars'];
          if (stored is Map) {
            for (final entry in stored.entries) {
              if (entry.key is String &&
                  entry.value is int &&
                  (entry.value as int) >= 1 &&
                  (entry.value as int) <= 3) {
                stars[entry.key as String] = entry.value as int;
              }
            }
          }
          // Keep completions from the prototype (which had no star count).
          if (value['done'] case final List done) {
            for (final id in done.whereType<String>()) {
              stars.putIfAbsent(id, () => 3);
            }
          }
          final current = value['current'];
          return (current: current is String ? current : null, stars: stars, map: value['map'] == true);
        }
      } on FormatException {
        // A bad local payload must not break opening the catalog.
      }
    }
    return (current: null, stars: {}, map: false);
  }

  Future<void> _write(Map<String, int> stars, String? current) async {
    if (state.activeProfile != profile) return;
    await state.set(
      key(profile),
      jsonEncode({
        'current': ?current,
        'map': true,
        'done': stars.keys.toList(),
        'stars': stars,
      }),
    );
    // Тропу ещё не открывали — её запись возьмёт эти звёзды сама ([adopt]).
    if (state.get(AuthoredTrailProgress.key(profile, spatialTrailSettingsHost)) != null) {
      await AuthoredTrailProgress.keep(state, profile, spatialTrailSettingsHost, stars);
    }
  }

  Future<void> markCurrent() async {
    await _write(read(state, profile).stars, taskIds[playedLevel - 1]);
  }

  Future<void> clearIfAlreadyCompleted() async {
    final saved = read(state, profile);
    final id = taskIds[playedLevel - 1];
    if (saved.current == id && saved.stars.containsKey(id)) {
      await _write(saved.stars, null);
    }
  }

  @override
  int? nextJourneyPosition(int playedLevel) =>
      playedLevel < taskIds.length ? playedLevel + 1 : null;

  @override
  Future<int?> readInt(String key) async {
    if (key.endsWith('.best') &&
        read(state, profile).stars.containsKey(taskIds[playedLevel - 1])) {
      return playedLevel + 1;
    }
    return playedLevel;
  }

  // The outcome is persisted by writeStars only. A preview, loss or quit must
  // not move the saved task even if the temporary ladder's cursor changes.
  @override
  Future<void> writeInt(String key, int value) async {}

  @override
  Future<Map<int, int>> readStars(String gameId) async {
    final stars = read(state, profile).stars;
    return {for (var i = 0; i < taskIds.length; i++) i + 1: ?stars[taskIds[i]]};
  }

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    final saved = read(state, profile);
    final id = taskIds[playedLevel - 1];
    final count = stars[playedLevel];
    if (count != null && count > (saved.stars[id] ?? 0)) {
      saved.stars[id] = count;
    }
    await _write(saved.stars, null);
  }
}

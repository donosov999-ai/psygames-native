import 'dart:convert';

import '../../shell/level_access.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_state.dart';

const spatialTrailSettingsHost = 'spatial_rotation_trail';

/// Projects the current map ordering into the shared ladder, but commits
/// progress and stars by stable task ID in one profile-scoped record.
class SpatialTrailProgress
    implements LevelStore, StarsStore, TrailJourneyStore {
  SpatialTrailProgress({
    required this.state,
    required this.profile,
    required this.taskIds,
    required this.playedLevel,
    this.replay = false,
    this.scored = false,
    this.isEnabled,
    this.hasUnfinishedAttempt,
  });

  final SharedState state;
  final String profile;
  final List<String> taskIds;
  final int playedLevel;
  final bool replay;
  final bool scored;
  final bool Function(String)? isEnabled;
  final bool Function(String)? hasUnfinishedAttempt;

  static String key(String profile) =>
      SharedState.gamePreferenceKey('spatial_trail');

  static ({String? current, Map<String, int> stars}) read(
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
          return (current: current is String ? current : null, stars: stars);
        }
      } on FormatException {
        // A bad local payload must not break opening the catalog.
      }
    }
    return (current: null, stars: {});
  }

  Future<void> _write(Map<String, int> stars, String? current) async {
    if (state.activeProfile != profile) return;
    await state.set(
      key(profile),
      jsonEncode({
        'current': ?current,
        'done': stars.keys.toList(),
        'stars': stars,
      }),
    );
  }

  Future<void> markCurrent() async {
    if (replay) return;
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
  int? nextJourneyPosition(int playedLevel) {
    if (!scored) return playedLevel < taskIds.length ? playedLevel + 1 : null;
    if (replay) return null;
    final saved = read(state, profile);
    final next = TrailStepAccess.nextIndex(
      taskIds,
      saved.stars,
      wonHere: saved.stars,
      activeId: saved.current,
      after: playedLevel - 1,
      isEnabled: isEnabled,
      hasUnfinishedAttempt: hasUnfinishedAttempt,
    );
    return next < 0 ? null : next + 1;
  }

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
    final next = scored && !replay
        ? TrailStepAccess.nextIndex(
            taskIds,
            saved.stars,
            wonHere: saved.stars,
            after: playedLevel - 1,
            isEnabled: isEnabled,
            hasUnfinishedAttempt: hasUnfinishedAttempt,
          )
        : -1;
    await _write(
      saved.stars,
      replay && saved.current != id
          ? saved.current
          : next < 0
          ? null
          : taskIds[next],
    );
  }
}

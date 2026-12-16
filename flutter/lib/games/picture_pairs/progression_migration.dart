import 'dart:convert';
import 'dart:math';

import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'model.dart';
import 'progression_map.g.dart';

/// Moves the positional ladder and its active snapshot together. Keep the
/// old standalone and free slots intact. A write interrupted after moving only
/// some keys is replayed with absolute values, not remapped a second time.
Future<void> ensurePairsProgressionCurrent(
  SharedState state, {
  required String profile,
  required int maxLevel,
  bool markCurrent = false,
}) async {
  final progress = SharedState.progressProfile(profile);
  final marker = 'psygames_picture_pairs_map_$progress';
  final journal = 'psygames_picture_pairs_map_pending_$progress';
  final current = jsonEncode(pairsProgressionMap);

  Future<void> applyPlan(Map<String, Object?> writes) async {
    // Restrict journal replay to this profile's migration keys.
    for (final key in [
      SharedState.levelKey(pairsGameId, profile),
      'psygames_${pairsGameId}_best_$progress',
      'psygames_${pairsGameId}_stars_$progress',
      'psygames_resume_${pairsProgressionResumeId}_$progress',
      marker,
    ]) {
      if (writes[key] case final String value) await state.set(key, value);
    }
    await state.remove(journal);
  }

  if (state.get(journal) case final String pending) {
    await applyPlan(_pairsMap(pending));
  }
  final previousMarker = state.get(marker);
  if (previousMarker == current) return;
  // The first published fixed map predated the marker and the stable key
  // inside saves. The generator keeps those first 45 positions immutable.
  final previous = previousMarker == null
      ? pairsProgressionMap.take(pairsCommonLevelCount).toList()
      : (jsonDecode(previousMarker) as List).cast<String>();

  int moved(int old) {
    if (old < 1) return old;
    final key = PairsCommonStep.keyAt(old, previous);
    // Do not collapse distinct stars or snapshots at the playable ceiling.
    return PairsCommonStep.levelForKey(key) ?? old;
  }

  final store = SharedLevelStore(state, profile: profile);
  final level = await store.readInt('$pairsGameId.level');
  final best = await store.readInt('$pairsGameId.best');
  final stars = await store.readStars(pairsGameId);
  final shifted = <int, int>{};
  for (final entry in stars.entries) {
    final dest = moved(entry.key);
    shifted[dest] = max(shifted[dest] ?? 0, entry.value);
  }
  final unlocked = [
    if (best != null) moved(best),
    if (level != null) moved(level),
    ...shifted.keys,
  ];
  final key = 'psygames_resume_${pairsProgressionResumeId}_$progress';
  final resume = _shiftRankedResume(state.get(key), previous);
  final newLevel = level == null ? null : moved(level).clamp(1, maxLevel);
  final newBest = unlocked.isEmpty
      ? null
      : unlocked.reduce(max).clamp(1, maxLevel);
  final levelChanged = newLevel != level;
  final starsChanged = stars.entries.any((e) => shifted[e.key] != e.value);
  final plan = <String, Object?>{
    if (levelChanged) SharedState.levelKey(pairsGameId, profile): '$newLevel',
    if (newBest != null &&
        newBest != best &&
        (best != null || levelChanged || starsChanged))
      'psygames_${pairsGameId}_best_$progress': '$newBest',
    if (starsChanged)
      'psygames_${pairsGameId}_stars_$progress': encodeLevelStars(shifted),
    key: ?resume,
    marker: current,
  };
  if (plan.length == 1) {
    if (markCurrent) await state.set(marker, current);
    return;
  }
  await state.set(journal, jsonEncode(plan));
  await applyPlan(plan);
}

Map<String, Object?> _pairsMap(String raw) =>
    (jsonDecode(raw) as Map).cast<String, Object?>();

String? _shiftRankedResume(String? raw, List<String> previous) {
  if (raw == null) return null;
  try {
    final env = _pairsMap(raw);
    final savedAt = env['savedAt'];
    if (env['v'] != pairsResumeVersion ||
        savedAt is! int ||
        ResumeStore.expired(savedAt)) {
      return null;
    }
    final attempt = (env['state'] as Map).cast<String, Object?>();
    final from = attempt['level'];
    if (attempt['mode'] != 'game' || from is! int || from < 1) return null;
    final id =
        attempt['boardKey'] as String? ?? PairsCommonStep.keyAt(from, previous);
    final to = PairsCommonStep.levelForKey(id);
    if (to == null || (to == from && id == attempt['boardKey'])) return null;
    return jsonEncode({
      ...env,
      'state': {...attempt, 'boardKey': id, 'level': to},
    });
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

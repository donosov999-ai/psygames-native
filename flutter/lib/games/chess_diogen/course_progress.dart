import '../../shell/level_ladder.dart';
import '../../shell/game_preset.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

/// Import the old per-board victory flags once. Board drafts retain their
/// original keys and never enter this migration.
Future<LevelLadder> loadChessDiogenLadder(
  SharedState state, {
  required String gameId,
  required int count,
  required bool Function(int level) alreadyWon,
}) async {
  final store = SharedLevelStore(state);
  if (!GamePreset.isTransit &&
      !GamePreset.isWarmup &&
      await store.readInt('$gameId.best') == null) {
    final stars = {
      for (var n = 1; n <= count; n++)
        if (alreadyWon(n)) n: 3,
    };
    final first = List.generate(
      count,
      (i) => i + 1,
    ).firstWhere((n) => !stars.containsKey(n), orElse: () => count);
    final best = stars.isEmpty
        ? first
        : (stars.keys.last + 1).clamp(first, count);
    await store.writeStars(gameId, stars);
    await store.writeInt('$gameId.level', first);
    await store.writeInt('$gameId.best', best);
  }
  final ladder = LevelLadder(gameId: gameId, store: store, maxLevel: count);
  await ladder.load();
  return ladder;
}

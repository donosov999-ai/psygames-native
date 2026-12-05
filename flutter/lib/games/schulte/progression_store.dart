import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import 'progression_levels.dart';

/// Existing levels below 19 continue to advance the original profile keys.
/// Once the legacy speed range has been reached its data stays in place.
class SchulteProgressionStore implements LevelStore, StarsStore {
  SchulteProgressionStore(this.store);

  final SharedLevelStore store;
  static const gameId = 'schulte_table';
  static const _new = 'schulte_table_progression';

  String _newKey(String key) => key.replaceFirst(gameId, _new);

  Future<bool>? _legacySpeedAtOpen;

  Future<bool> _legacyReachedSpeed() =>
      _legacySpeedAtOpen ??= _readLegacySpeed();

  Future<bool> _readLegacySpeed() async {
    final level = await store.readInt('$gameId.level') ?? 1;
    final best = await store.readInt('$gameId.best') ?? level;
    return level >= progressionFirstLevel || best >= progressionFirstLevel;
  }

  @override
  Future<int?> readInt(String key) async {
    final current = await store.readInt(_newKey(key));
    if (current != null) return current.clamp(1, progressionLastLevel);
    if (await _legacyReachedSpeed()) return progressionFirstLevel;
    return (await store.readInt(key))?.clamp(1, progressionFirstLevel);
  }

  @override
  Future<void> writeInt(String key, int value) async {
    final updateLegacy =
        value <= progressionFirstLevel && !await _legacyReachedSpeed();
    await store.writeInt(_newKey(key), value);
    if (updateLegacy) await store.writeInt(key, value);
  }

  @override
  Future<Map<int, int>> readStars(String game) async => {
    for (final entry in (await store.readStars(game)).entries)
      if (entry.key < progressionFirstLevel) entry.key: entry.value,
    ...await store.readStars(_new),
  };

  @override
  Future<void> writeStars(String game, Map<int, int> stars) async {
    await store.writeStars(_new, stars);
    // Bridge classic stars for players who have not yet entered the old timed range.
    if (!await _legacyReachedSpeed()) {
      final original = await store.readStars(game);
      final classic = {
        for (final entry in stars.entries)
          if (entry.key < progressionFirstLevel) entry.key: entry.value,
      };
      await store.writeStars(game, {...original, ...classic});
    }
  }
}

class SchulteSpeedStore implements LevelStore, StarsStore {
  SchulteSpeedStore(this.store);

  static const gameId = 'schulte_table_speed';
  final SharedLevelStore store;

  @override
  Future<int?> readInt(String key) async {
    final saved = await store.readInt(key);
    if (saved != null) return saved;
    final legacy = key.endsWith('.best') ? 'best' : 'level';
    final value = await store.readInt('schulte_table.$legacy');
    return value == null
        ? null
        : (value - progressionFirstLevel + 1).clamp(
            1,
            999 - progressionFirstLevel + 1,
          );
  }

  @override
  Future<void> writeInt(String key, int value) => store.writeInt(key, value);

  @override
  Future<Map<int, int>> readStars(String game) async {
    final old = await store.readStars('schulte_table');
    final current = await store.readStars(game);
    final combined = <int, int>{
      for (final entry in old.entries)
        if (entry.key >= progressionFirstLevel && entry.key <= 999)
          entry.key - progressionFirstLevel + 1: entry.value,
    };
    for (final entry in current.entries) {
      if (entry.value > (combined[entry.key] ?? 0)) {
        combined[entry.key] = entry.value;
      }
    }
    return combined;
  }

  @override
  Future<void> writeStars(String game, Map<int, int> stars) =>
      store.writeStars(game, stars);
}

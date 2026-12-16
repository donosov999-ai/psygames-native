import 'generator.dart';

typedef TrailSettingsGame = ({String id, String label});

/// Builds a profile's route from the published task catalog. Task IDs, rules,
/// and the source catalog stay unchanged; only the unreached route can move.
abstract final class TrailProfileSchedule {
  static const defaultLevelsPerGame = 1;

  /// [eligibleGames] comes from the hub's playable trail sources, not its
  /// translated labels. [defaultGames] and [selectedGames] use the same keys.
  ///
  /// [protectedPrefix] contains IDs from the previous route, in route order,
  /// through the last position that must not move (including a saved attempt).
  /// The caller must persist this prefix before applying a different schedule.
  ///
  /// A null [defaultLevelsPerGame] preserves the authored order (Sudoku).
  static List<T> build<T>({
    required List<T> catalog,
    required String Function(T) idOf,
    required String Function(T) gameOf,
    required Iterable<String> eligibleGames,
    required Iterable<String> defaultGames,
    Iterable<String>? selectedGames,
    List<String> protectedPrefix = const [],
    int? levelsPerGame,
    int? defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
  }) {
    final batch = levelsPerGame ?? defaultLevelsPerGame;
    if (batch != null && batch < 1) {
      throw ArgumentError.value(batch, 'levelsPerGame', 'Must be positive');
    }

    final tasksById = {for (final task in catalog) idOf(task): task};
    if (tasksById.length != catalog.length) {
      throw StateError('Published trail has duplicate task IDs');
    }
    final available = catalog.map(gameOf).toSet();
    final games = eligibleGames.where(available.contains).toSet();
    final defaults = games.where(defaultGames.toSet().contains).toSet();
    if (defaults.isEmpty) {
      throw StateError('Trail has no eligible default games');
    }
    final requested = selectedGames?.toSet();
    var selected = requested == null
        ? defaults
        : games.where(requested.contains).toSet();
    // Settings left stale by a catalog change must not strand the profile.
    // The editor separately prevents saving an empty selection.
    if (selected.isEmpty) selected = defaults;

    final prefix = <T>[];
    final pinned = <String>{};
    for (final id in protectedPrefix) {
      if (!tasksById.containsKey(id) || !pinned.add(id)) {
        throw StateError('Invalid reached trail task: $id');
      }
      prefix.add(tasksById[id] as T);
    }
    final tail = catalog
        .where(
          (task) =>
              !pinned.contains(idOf(task)) && selected.contains(gameOf(task)),
        )
        .toList();
    if (batch == null) return List.unmodifiable([...prefix, ...tail]);

    final queues = {for (final game in selected) game: <T>[]};
    for (final task in tail) {
      queues[gameOf(task)]!.add(task);
    }
    final order = selected.toList();
    final lastGame = prefix.isEmpty ? null : gameOf(prefix.last);
    final lastIndex = lastGame == null ? -1 : order.indexOf(lastGame);
    if (lastIndex >= 0) {
      final consecutive = prefix.reversed
          .takeWhile((task) => gameOf(task) == lastGame)
          .length;
      if (consecutive < batch) {
        final queue = queues[lastGame]!;
        final fill = queue.take(batch - consecutive).toList();
        prefix.addAll(fill);
        queue.removeRange(0, fill.length);
      }
      // Continue the rotation after the reached block, not from its start.
      order.addAll(order.sublist(0, lastIndex + 1));
      order.removeRange(0, lastIndex + 1);
    }
    return List.unmodifiable([
      ...prefix,
      ...TrailGenerator.interleave(
        order.map((game) => queues[game]!).toList(),
        List.filled(order.length, batch),
      ),
    ]);
  }
}

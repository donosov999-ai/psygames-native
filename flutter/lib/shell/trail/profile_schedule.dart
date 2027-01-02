import 'adaptive_trail_controller.dart' show GameMastery;
import 'generator.dart';

typedef TrailSettingsGame = ({String id, String label});

/// Builds a profile's route from the published task catalog. Task IDs, rules,
/// and the source catalog stay unchanged; only the unreached route can move.
abstract final class TrailProfileSchedule {
  static const defaultLevelsPerGame = 1;

  /// [eligibleGames] comes from the hub's playable trail sources, not its
  /// translated labels. [defaultGames] and [selectedGames] use the same keys.
  ///
  /// [isOff] drops a single mode the player switched off inside a selected
  /// game. The game keeps its place in the rotation.
  ///
  /// 🔴 [modeOf]: ОЧЕРЕДЬ У КАЖДОЙ ИГРЫ СВОЯ, А НЕ ОДНА НА СЕМЬЮ. Семья («Стрелки», пять игр)
  /// стояла в очереди одной строкой, и до второй игры дело доходило на 20–30-м уровне: «в тропу
  /// входит только родитель семьи» (Денис 02.01.2027, 2.75.27). Теперь за круг каждая включённая
  /// строка настроек встречается один раз, соседние шаги — из разных семей.
  ///
  /// [protectedPrefix] contains IDs from the previous route, in route order,
  /// through the last position that must not move (including a saved attempt).
  /// The caller must persist this prefix before applying a different schedule.
  ///
  /// A null [defaultLevelsPerGame] preserves the authored order (Sudoku).
  ///
  /// [mastery], [locomotive], [introLevelsPerGame] and [locomotiveBatch] enable
  /// adaptive ordering: each game starts with its soft-intro tasks, weak games
  /// are separated by the locomotive, and the rest continues in batches.
  static List<T> build<T>({
    required List<T> catalog,
    required String Function(T) idOf,
    required String Function(T) gameOf,
    required Iterable<String> eligibleGames,
    required Iterable<String> defaultGames,
    Iterable<String>? selectedGames,
    bool Function(T task)? isOff,
    String Function(T task)? modeOf,
    List<String> protectedPrefix = const [],
    int? levelsPerGame,
    int? defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
    GameMastery Function(String gameId)? mastery,
    String? locomotive,
    String? preferredFirst,
    int introLevelsPerGame = 1,
    int locomotiveBatch = 1,
  }) {
    final batch = levelsPerGame ?? defaultLevelsPerGame;
    if (batch != null && batch < 1) {
      throw ArgumentError.value(batch, 'levelsPerGame', 'Must be positive');
    }
    if (introLevelsPerGame < 1) {
      throw ArgumentError.value(
        introLevelsPerGame,
        'introLevelsPerGame',
        'Must be positive',
      );
    }
    if (locomotiveBatch < 1) {
      throw ArgumentError.value(
        locomotiveBatch,
        'locomotiveBatch',
        'Must be positive',
      );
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
              !pinned.contains(idOf(task)) &&
              selected.contains(gameOf(task)) &&
              !(isOff?.call(task) ?? false),
        )
        .toList();
    if (batch == null) return List.unmodifiable([...prefix, ...tail]);

    // Строка настроек: режим внутри игры, а без режимов — сама игра.
    String unitOf(T task) => '${gameOf(task)}\n${modeOf?.call(task) ?? ''}';
    final units = {for (final game in selected) game: <String>{}};
    for (final task in catalog) {
      if (!(isOff?.call(task) ?? false)) units[gameOf(task)]?.add(unitOf(task));
    }
    final queues = {
      for (final rows in units.values)
        for (final unit in rows) unit: <T>[],
    };
    for (final task in tail) {
      queues[unitOf(task)]!.add(task);
    }
    // Круг: по одной игре из каждой семьи, потом по второй — пока не встретятся все.
    final families = _adaptiveOrder(
      selected,
      mastery: mastery,
      locomotive: locomotive,
      preferredFirst: preferredFirst,
    );
    final order = <String>[
      ...TrailGenerator.interleave(
        [for (final game in families) units[game]!.toList()],
        List.filled(families.length, 1),
      ),
    ];
    // Continue the rotation after the last reached game that is still on.
    final last = prefix.reversed.map(unitOf).where(queues.containsKey).firstOrNull;
    if (last != null) {
      final consecutive = prefix.reversed
          .takeWhile((task) => unitOf(task) == last)
          .length;
      if (consecutive > 0 && consecutive < batch) {
        final queue = queues[last]!;
        final fill = queue.take(batch - consecutive).toList();
        prefix.addAll(fill);
        queue.removeRange(0, fill.length);
      }
      final at = order.indexOf(last) + 1;
      order.addAll(order.sublist(0, at));
      order.removeRange(0, at);
    }

    final locomotiveUnits = {...?units[locomotive]};
    final tailTasks = mastery != null
        ? _interleaveAdaptiveTail(
            queues: queues,
            order: order,
            batch: batch,
            introLevelsPerGame: introLevelsPerGame,
            locomotive: locomotiveUnits,
            locomotiveBatch: locomotiveBatch,
          )
        : TrailGenerator.interleave(
            order.map((unit) => queues[unit]!).toList(),
            List.filled(order.length, batch),
          );
    return List.unmodifiable([...prefix, ...tailTasks]);
  }

  /// Strongest games first, locomotive at the very front if known.
  ///
  /// Ties are broken by the original catalog order (so [preferredFirst]
  /// stays first while history is empty), and [preferredFirst] is kept
  /// at the front when no locomotive has been learned yet.
  static List<String> _adaptiveOrder(
    Set<String> selected, {
    required GameMastery Function(String gameId)? mastery,
    required String? locomotive,
    required String? preferredFirst,
  }) {
    final baseOrder = selected.toList();
    final order = baseOrder.toList();
    if (mastery != null) {
      order.sort((a, b) {
        final byMastery = mastery(b).index.compareTo(mastery(a).index);
        if (byMastery != 0) return byMastery;
        return baseOrder.indexOf(a).compareTo(baseOrder.indexOf(b));
      });
    }
    if (locomotive != null && order.remove(locomotive)) {
      order.insert(0, locomotive);
    }
    if (preferredFirst != null &&
        preferredFirst != locomotive &&
        order.remove(preferredFirst)) {
      order.insert(0, preferredFirst);
    }
    return order;
  }

  /// Soft-intro tasks are interleaved one-by-one, then the rest is interleaved
  /// in configured batches. The locomotive gets a larger batch if requested.
  static List<T> _interleaveAdaptiveTail<T>({
    required Map<String, List<T>> queues,
    required List<String> order,
    required int batch,
    required int introLevelsPerGame,
    required Set<String> locomotive,
    required int locomotiveBatch,
  }) {
    final intros = <String, List<T>>{};
    final rests = <String, List<T>>{};
    for (final game in order) {
      final q = queues[game]!;
      final introCount = introLevelsPerGame.clamp(0, q.length);
      intros[game] = q.take(introCount).toList();
      rests[game] = q.skip(introCount).toList();
      q.clear();
    }

    final introQueues = <List<T>>[
      for (final game in order)
        if (intros[game]!.isNotEmpty) intros[game]!,
    ];
    final result = <T>[
      if (introQueues.isNotEmpty)
        ...TrailGenerator.interleave(
          introQueues,
          List.filled(introQueues.length, introLevelsPerGame),
        ),
    ];

    final restQueues = <List<T>>[
      for (final game in order)
        if (rests[game]!.isNotEmpty) rests[game]!,
    ];
    if (restQueues.isNotEmpty) {
      final batches = <int>[
        for (final game in order)
          if (rests[game]!.isNotEmpty)
            (locomotive.contains(game) ? locomotiveBatch : batch),
      ];
      result.addAll(TrailGenerator.interleave(restQueues, batches));
    }
    return result;
  }
}

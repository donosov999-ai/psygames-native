/// Shared level visibility and manual choices. Games provide their data and
/// a way to open a task; the start screen, pause map and victory journey use
/// these same rules for what is shown and what can be picked.
abstract final class LevelAccess {
  static bool unlocked(int level, {required int best, required int last}) =>
      level >= 1 && level <= best && level <= last;

  static bool canPick(
    int level, {
    required int current,
    required int best,
    required int last,
    required bool readOnly,
  }) =>
      !readOnly && level != current && unlocked(level, best: best, last: last);

  static ({bool open, int last}) window({
    required int best,
    required int maxLevel,
    int? lastLevel,
    bool compact = false,
  }) {
    final open = lastLevel == null && maxLevel >= 999;
    return (
      open: open,
      last: lastLevel ?? (open ? best + (compact ? 4 : 3) : maxLevel),
    );
  }
}

/// A mixed-game trail is unlocked by its own verified results, not by the
/// guest game's level or by the filter currently shown on the screen.
abstract final class TrailStepAccess {
  /// Keep a saved attempt available even if the authored order changed.
  /// With no active attempt, continue at the first unfinished position.
  static int nextIndex(
    List<String> ids,
    Map<String, int> stars, {
    String? activeId,
    int after = -1,
    bool Function(String id)? hasUnfinishedAttempt,
    bool Function(String id)? isEnabled,
    Map<String, int> wonHere = const {},
  }) {
    // 🔴 ВЗЯТОЕ В САМОЙ ТРОПЕ ЗАКРЫТО. Начатая партия удерживает ступень, только если звезда
    // пришла со стороны (та же доска решена в обычной игре). Переиграл старый уровень и вышел
    // на середине — тропа стоит, где стояла, а не на нём (Денис 02.01.2027).
    bool holds(String id) =>
        !wonHere.containsKey(id) && (hasUnfinishedAttempt?.call(id) ?? false);
    bool available(String id) => (isEnabled?.call(id) ?? true) || holds(id);
    if (activeId != null) {
      final active = ids.indexOf(activeId);
      if (active >= 0 && available(activeId)) return active;
    }
    bool unfinished(String id) =>
        available(id) &&
        ((stars[id] ?? 0) == 0 || holds(id));
    final forward = ids.indexWhere(unfinished, after + 1);
    if (forward >= 0 || after < 0) return forward;
    return ids.indexWhere(unfinished);
  }

  static bool canOpen(
    String id, {
    required String? nextId,
    required Map<String, int> stars,
  }) => id == nextId || (stars[id] ?? 0) > 0;
}

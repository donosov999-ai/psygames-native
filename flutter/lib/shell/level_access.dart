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
  }) => !readOnly && level != current && unlocked(level, best: best, last: last);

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

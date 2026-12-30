typedef SignalCell = ({int row, int column});

enum FleetSignalKind { lighthouse, minesweeper }

/// Both types count segments. Only a lighthouse creates an exclusion zone.
class FleetSignalClues {
  const FleetSignalClues({
    this.lighthouses = const {},
    this.minesweeper = const {},
  });

  final Map<SignalCell, int> lighthouses;
  final Map<SignalCell, int> minesweeper;

  bool get isEmpty => lighthouses.isEmpty && minesweeper.isEmpty;

  bool locks(SignalCell cell) =>
      lighthouses.containsKey(cell) || minesweeper.containsKey(cell);

  static bool _withinOne(SignalCell a, SignalCell b) =>
      (a.row - b.row).abs() <= 1 && (a.column - b.column).abs() <= 1;

  int count(FleetSignalKind kind, SignalCell clue, Set<SignalCell> hull) => hull
      .where(
        (cell) =>
            cell != clue &&
            switch (kind) {
              FleetSignalKind.lighthouse =>
                cell.row == clue.row || cell.column == clue.column,
              FleetSignalKind.minesweeper => _withinOne(cell, clue),
            },
      )
      .length;

  bool conflicts(SignalCell clue, Set<SignalCell> hull) {
    if (lighthouses[clue] case final value?) {
      return hull.any((cell) => _withinOne(cell, clue)) ||
          count(FleetSignalKind.lighthouse, clue, hull) > value;
    }
    if (minesweeper[clue] case final value?) {
      return count(FleetSignalKind.minesweeper, clue, hull) > value;
    }
    return false;
  }

  bool matches(Set<SignalCell> hull) =>
      !hull.any(locks) &&
      lighthouses.entries.every(
        (clue) =>
            !hull.any((cell) => _withinOne(cell, clue.key)) &&
            count(FleetSignalKind.lighthouse, clue.key, hull) == clue.value,
      ) &&
      minesweeper.entries.every(
        (clue) =>
            count(FleetSignalKind.minesweeper, clue.key, hull) == clue.value,
      );
}

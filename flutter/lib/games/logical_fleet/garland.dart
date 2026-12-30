import 'model.dart';
import 'signal_clues.dart';

const fleetGarlandRoute = '/games/logical-fleet?mode=garland';

class FleetGarlandDeal {
  const FleetGarlandDeal({
    required this.side,
    required this.waves,
    required this.clues,
    required this.shape,
    required this.lighthouseShips,
    required this.minesweeperShips,
  });

  final int side;
  final Set<FleetCell> waves;
  final Map<FleetCell, int> clues;

  /// Fixed orientation. Unnumbered cells constrain placement but add no clue.
  final Map<FleetCell, int?> shape;
  final List<FleetShip> lighthouseShips;
  final List<FleetShip> minesweeperShips;

  Map<FleetCell, int?>? overlayAt(FleetCell origin) {
    final overlay = {
      for (final entry in shape.entries)
        (
          row: origin.row + entry.key.row,
          column: origin.column + entry.key.column,
        ): entry.value,
    };
    if (overlay.keys.any(
      (cell) =>
          cell.row < 0 ||
          cell.column < 0 ||
          cell.row >= side ||
          cell.column >= side ||
          waves.contains(cell) ||
          clues.containsKey(cell),
    )) {
      return null;
    }
    return overlay;
  }

  FleetPuzzle puzzle(
    FleetMode board, {
    Map<FleetCell, int?> overlay = const {},
  }) {
    final lamp = board == FleetMode.lighthouse;
    return FleetPuzzle(
      mode: board,
      side: side,
      authored: lamp ? lighthouseShips : minesweeperShips,
      given: {for (final cell in waves) cell: 0},
      signals: lamp
          ? FleetSignalClues(lighthouses: clues)
          : FleetSignalClues(
              minesweeper: {
                ...clues,
                for (final entry in overlay.entries)
                  if (entry.value case final int value) entry.key: value,
              },
            ),
    );
  }
}

class FleetGarlandRound {
  FleetGarlandRound(
    this.deal, {
    List<int>? lamp,
    List<int>? radar,
    FleetCell? origin,
    this.minesweeperActive = false,
  }) : lighthouse = FleetRound(deal.puzzle(FleetMode.lighthouse), saved: lamp),
       _minesweeper = FleetRound(
         deal.puzzle(FleetMode.minesweeper),
         saved: radar,
       ) {
    if (origin != null) place(origin);
  }

  final FleetGarlandDeal deal;
  final FleetRound lighthouse;
  FleetRound _minesweeper;
  bool minesweeperActive;
  FleetCell? _origin;

  FleetCell? get origin => _origin;
  Map<FleetCell, int?> get overlay =>
      _origin == null ? const {} : deal.overlayAt(_origin!)!;
  FleetRound get minesweeper => _minesweeper;
  FleetRound get active => minesweeperActive ? minesweeper : lighthouse;
  bool get solved => lighthouse.solved && origin != null && minesweeper.solved;

  /// Serialize only the player's marks. The clue water is rebuilt from origin.
  List<int> get radarMarks {
    final marks = [...minesweeper.cells];
    for (final entry in overlay.entries) {
      if (entry.value != null) marks[minesweeper.index(entry.key)] = 0;
    }
    return marks;
  }

  bool place(FleetCell cell) {
    final next = deal.overlayAt(cell);
    if (next == null ||
        next.entries.any(
          (entry) =>
              entry.value != null &&
              minesweeper.positions.containsKey(entry.key),
        )) {
      return false;
    }
    final marks = radarMarks;
    _origin = cell;
    _minesweeper = FleetRound(
      deal.puzzle(FleetMode.minesweeper, overlay: next),
      saved: marks,
    );
    return true;
  }

  void remove() {
    final marks = radarMarks;
    _origin = null;
    _minesweeper = FleetRound(deal.puzzle(FleetMode.minesweeper), saved: marks);
  }
}

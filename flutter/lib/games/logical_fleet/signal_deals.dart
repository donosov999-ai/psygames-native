import 'model.dart';
import 'signal_clues.dart';

List<FleetPuzzle> fleetSignalDeals(FleetSignalKind kind) => switch (kind) {
  FleetSignalKind.lighthouse => [
    FleetPuzzle(
      mode: FleetMode.lighthouse,
      side: 4,
      authored: [
        FleetShip(1, [(row: 2, column: 0), (row: 3, column: 0)]),
        FleetShip(1, [(row: 2, column: 2)]),
      ],
      given: const {
        (row: 3, column: 2): 0,
        (row: 1, column: 2): 0,
        (row: 2, column: 1): 0,
        (row: 0, column: 1): 0,
        (row: 1, column: 1): 0,
      },
      signals: const FleetSignalClues(
        lighthouses: {(row: 0, column: 0): 2, (row: 0, column: 2): 1},
      ),
    ),
    FleetPuzzle(
      mode: FleetMode.lighthouse,
      side: 5,
      authored: [
        FleetShip(1, [
          (row: 3, column: 2),
          (row: 3, column: 3),
          (row: 3, column: 4),
        ]),
        FleetShip(1, [(row: 0, column: 4), (row: 1, column: 4)]),
        FleetShip(1, [(row: 1, column: 2)]),
      ],
      given: const {
        (row: 1, column: 3): 0,
        (row: 4, column: 3): 0,
        (row: 2, column: 1): 0,
        (row: 2, column: 4): 0,
        (row: 2, column: 0): 0,
        (row: 0, column: 2): 0,
      },
      signals: const FleetSignalClues(
        lighthouses: {
          (row: 0, column: 0): 1,
          (row: 3, column: 0): 3,
          (row: 1, column: 0): 2,
        },
      ),
    ),
    FleetPuzzle(
      mode: FleetMode.lighthouse,
      side: 5,
      authored: [
        FleetShip(1, [
          (row: 0, column: 3),
          (row: 1, column: 3),
          (row: 2, column: 3),
        ]),
        FleetShip(1, [(row: 0, column: 0), (row: 0, column: 1)]),
        FleetShip(1, [(row: 4, column: 0)]),
      ],
      given: const {
        (row: 2, column: 2): 0,
        (row: 1, column: 4): 0,
        (row: 3, column: 3): 0,
        (row: 0, column: 4): 0,
        (row: 3, column: 1): 0,
        (row: 3, column: 0): 0,
      },
      signals: const FleetSignalClues(
        lighthouses: {
          (row: 2, column: 0): 3,
          (row: 4, column: 2): 1,
          (row: 2, column: 1): 2,
        },
      ),
    ),
  ],
  FleetSignalKind.minesweeper => [
    FleetPuzzle(
      mode: FleetMode.minesweeper,
      side: 4,
      authored: [
        FleetShip(1, [(row: 3, column: 2), (row: 3, column: 3)]),
        FleetShip(1, [(row: 1, column: 3)]),
      ],
      given: const {
        (row: 1, column: 0): 0,
        (row: 0, column: 3): 0,
        (row: 0, column: 2): 0,
        (row: 1, column: 2): 0,
        (row: 3, column: 1): 0,
      },
      signals: const FleetSignalClues(
        minesweeper: {(row: 2, column: 3): 3, (row: 2, column: 2): 3},
      ),
    ),
    FleetPuzzle(
      mode: FleetMode.minesweeper,
      side: 5,
      authored: [
        FleetShip(1, [
          (row: 1, column: 2),
          (row: 1, column: 3),
          (row: 1, column: 4),
        ]),
        FleetShip(1, [(row: 3, column: 3), (row: 3, column: 4)]),
        FleetShip(1, [(row: 2, column: 0)]),
      ],
      given: const {
        (row: 0, column: 1): 0,
        (row: 0, column: 4): 0,
        (row: 0, column: 2): 0,
        (row: 3, column: 2): 0,
        (row: 4, column: 4): 0,
        (row: 1, column: 1): 0,
      },
      signals: const FleetSignalClues(
        minesweeper: {
          (row: 3, column: 1): 1,
          (row: 4, column: 2): 1,
          (row: 1, column: 0): 1,
        },
      ),
    ),
    FleetPuzzle(
      mode: FleetMode.minesweeper,
      side: 5,
      authored: [
        FleetShip(1, [
          (row: 0, column: 0),
          (row: 1, column: 0),
          (row: 2, column: 0),
        ]),
        FleetShip(1, [(row: 0, column: 2), (row: 0, column: 3)]),
        FleetShip(1, [(row: 4, column: 0)]),
      ],
      given: const {
        (row: 2, column: 3): 0,
        (row: 3, column: 4): 0,
        (row: 4, column: 2): 0,
        (row: 4, column: 1): 0,
        (row: 0, column: 4): 0,
        (row: 2, column: 1): 0,
      },
      signals: const FleetSignalClues(
        minesweeper: {
          (row: 1, column: 2): 2,
          (row: 3, column: 0): 2,
          (row: 1, column: 3): 2,
        },
      ),
    ),
  ],
};

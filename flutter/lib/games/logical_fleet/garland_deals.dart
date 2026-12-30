import 'garland.dart';
import 'model.dart';

final fleetGarlandDeals = [
  FleetGarlandDeal(
    side: 5,
    waves: const {
      (row: 3, column: 0),
      (row: 2, column: 0),
      (row: 4, column: 4),
      (row: 0, column: 0),
    },
    clues: const {
      (row: 1, column: 2): 1,
      (row: 0, column: 4): 2,
      (row: 2, column: 2): 1,
    },
    shape: const {
      (row: 0, column: 0): 3,
      (row: 0, column: 1): null,
      (row: 1, column: 0): 1,
    },
    lighthouseShips: [
      FleetShip(1, [(row: 4, column: 0), (row: 4, column: 1)]),
      FleetShip(1, [(row: 2, column: 4), (row: 3, column: 4)]),
      FleetShip(1, [(row: 1, column: 0)]),
    ],
    minesweeperShips: [
      FleetShip(1, [(row: 4, column: 0), (row: 4, column: 1)]),
      FleetShip(1, [(row: 1, column: 3), (row: 1, column: 4)]),
      FleetShip(1, [(row: 3, column: 4)]),
    ],
  ),
  FleetGarlandDeal(
    side: 5,
    waves: const {
      (row: 0, column: 2),
      (row: 0, column: 1),
      (row: 2, column: 2),
      (row: 4, column: 3),
    },
    clues: const {
      (row: 0, column: 0): 1,
      (row: 1, column: 1): 2,
      (row: 3, column: 4): 2,
    },
    shape: const {
      (row: 0, column: 0): 1,
      (row: 0, column: 1): null,
      (row: 1, column: 0): 3,
    },
    lighthouseShips: [
      FleetShip(1, [(row: 3, column: 2), (row: 4, column: 2)]),
      FleetShip(1, [(row: 1, column: 3), (row: 1, column: 4)]),
      FleetShip(1, [(row: 4, column: 0)]),
    ],
    minesweeperShips: [
      FleetShip(1, [(row: 2, column: 3), (row: 2, column: 4)]),
      FleetShip(1, [(row: 1, column: 0), (row: 2, column: 0)]),
      FleetShip(1, [(row: 0, column: 4)]),
    ],
  ),
  FleetGarlandDeal(
    side: 6,
    waves: const {
      (row: 3, column: 5),
      (row: 4, column: 1),
      (row: 2, column: 5),
      (row: 5, column: 1),
    },
    clues: const {
      (row: 3, column: 4): 1,
      (row: 0, column: 2): 4,
      (row: 3, column: 0): 2,
    },
    shape: const {
      (row: 0, column: 0): 5,
      (row: 0, column: 1): null,
      (row: 1, column: 0): 4,
    },
    lighthouseShips: [
      FleetShip(1, [
        (row: 5, column: 2),
        (row: 5, column: 3),
        (row: 5, column: 4),
      ]),
      FleetShip(1, [(row: 0, column: 5), (row: 1, column: 5)]),
      FleetShip(1, [(row: 0, column: 0), (row: 1, column: 0)]),
      FleetShip(1, [(row: 2, column: 2)]),
    ],
    minesweeperShips: [
      FleetShip(1, [
        (row: 0, column: 1),
        (row: 1, column: 1),
        (row: 2, column: 1),
      ]),
      FleetShip(1, [(row: 4, column: 0), (row: 5, column: 0)]),
      FleetShip(1, [(row: 0, column: 3), (row: 1, column: 3)]),
      FleetShip(1, [(row: 3, column: 3)]),
    ],
  ),
];

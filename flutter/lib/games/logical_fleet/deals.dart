import 'retrograde_deals.dart';
import 'garland_deals.dart';
import 'model.dart';
import 'signal_clues.dart';
import 'signal_deals.dart';
import 'shape_deals.dart';

FleetShip _h(int color, int row, int column, int size) =>
    FleetShip.line(color, row, column, size);

FleetShip _v(int color, int row, int column, int size) =>
    FleetShip.line(color, row, column, size, dr: 1, dc: 0);

List<FleetPuzzle> fleetDeals(FleetMode mode) {
  final solo = [
    _h(1, 0, 0, 3),
    _v(1, 0, 5, 2),
    _v(1, 3, 1, 2),
    _h(1, 3, 4, 1),
    _h(1, 5, 5, 1),
  ];
  switch (mode) {
    case FleetMode.retrograde:
      return retrogradeFleetCourse
          .map(FleetPuzzle.retrograde)
          .toList(growable: false);
    case FleetMode.shapes:
      return fleetShapeDeals;
    case FleetMode.garland:
      return [
        for (final deal in fleetGarlandDeals) deal.puzzle(FleetMode.lighthouse),
      ];
    case FleetMode.lighthouse:
      return fleetSignalDeals(FleetSignalKind.lighthouse);
    case FleetMode.minesweeper:
      return fleetSignalDeals(FleetSignalKind.minesweeper);
    case FleetMode.observers:
      return [
        FleetPuzzle.observers(
          side: 5,
          lengths: const [1, 1, 2, 2, 3],
          observers: const [
            (row: 0, column: 4),
            (row: 2, column: 0),
            (row: 4, column: 3),
          ],
          target: 10,
        ),
        FleetPuzzle.observers(
          side: 8,
          lengths: const [1, 1, 1, 1, 2, 2, 2, 3, 3, 4],
          observers: const [
            (row: 0, column: 2),
            (row: 3, column: 7),
            (row: 7, column: 5),
          ],
          target: 11,
        ),
      ];
    case FleetMode.chess:
      return [
        for (final goal in FleetChessGoal.values) FleetPuzzle.chess(goal),
      ];
    case FleetMode.classic:
    case FleetMode.japanese:
      return [
        FleetPuzzle(
          mode: mode,
          side: 6,
          authored: solo,
          given: const {(row: 0, column: 1): 1, (row: 3, column: 3): 0},
        ),
        FleetPuzzle(
          mode: mode,
          side: 8,
          authored: [
            _h(1, 0, 0, 4),
            _v(1, 0, 7, 2),
            _v(1, 2, 1, 3),
            _h(1, 3, 4, 2),
            _h(1, 5, 5, 1),
            _h(1, 6, 1, 1),
            _h(1, 7, 7, 1),
          ],
          given: const {
            (row: 2, column: 1): 1,
            (row: 4, column: 4): 0,
            (row: 7, column: 7): 1,
          },
        ),
      ];
    case FleetMode.doubleFleet:
      return [
        FleetPuzzle(
          mode: mode,
          side: 7,
          authored: [
            _h(1, 0, 0, 3),
            _v(1, 2, 6, 2),
            _h(1, 5, 0, 1),
            _v(2, 0, 4, 3),
            _h(2, 3, 1, 2),
            _h(2, 6, 5, 1),
          ],
          given: const {(row: 0, column: 1): 1, (row: 1, column: 4): 2},
        ),
      ];
    case FleetMode.colored:
      return [
        FleetPuzzle(
          mode: mode,
          side: 7,
          authored: [
            FleetShip.line(1, 0, 0, 3, dr: 1),
            _h(1, 6, 4, 3),
            FleetShip.line(2, 0, 3, 3, dr: 1, dc: -1),
            _v(2, 3, 6, 3),
            _h(3, 4, 0, 3),
            FleetShip.line(3, 0, 5, 3, dr: 1, dc: -1),
          ],
          given: const {
            (row: 1, column: 1): 1,
            (row: 1, column: 2): 2,
            (row: 1, column: 4): 3,
          },
        ),
      ];
    case FleetMode.boarding:
      return [
        FleetPuzzle(
          mode: mode,
          side: 7,
          authored: [
            _h(1, 0, 0, 3),
            _h(1, 3, 0, 2),
            _h(1, 6, 5, 1),
            _v(2, 1, 2, 3),
            _v(2, 4, 0, 2),
            _h(2, 6, 6, 1),
          ],
          given: const {
            (row: 0, column: 2): 1,
            (row: 3, column: 0): 1,
            (row: 6, column: 5): 1,
          },
          crosses: const {
            (row: 0, column: 2),
            (row: 3, column: 0),
            (row: 6, column: 5),
          },
        ),
      ];
    case FleetMode.distance:
      return [
        FleetPuzzle(
          mode: mode,
          side: 6,
          authored: solo,
          distances: const {
            (row: 1, column: 0): 1,
            (row: 1, column: 2): 1,
            (row: 1, column: 3): 2,
            (row: 2, column: 1): 1,
            (row: 2, column: 5): 1,
            (row: 3, column: 2): 1,
            (row: 4, column: 3): 2,
            (row: 4, column: 5): 1,
            (row: 5, column: 1): 1,
          },
          given: const {(row: 0, column: 1): 1, (row: 3, column: 4): 1},
        ),
      ];
    case FleetMode.aiming:
      return [
        FleetPuzzle(
          mode: mode,
          side: 6,
          authored: [
            _h(1, 0, 0, 2),
            _h(1, 0, 4, 2),
            _h(1, 2, 0, 1),
            _h(1, 4, 0, 1),
            _h(1, 4, 2, 2),
            _h(1, 4, 5, 1),
          ],
          given: const {(row: 0, column: 0): 1},
        ),
        FleetPuzzle(
          mode: mode,
          side: 8,
          authored: [
            _h(1, 0, 0, 3),
            _h(1, 0, 5, 3),
            _h(1, 4, 0, 2),
            _h(1, 4, 5, 2),
            _v(1, 2, 3, 2),
            _v(1, 6, 3, 2),
          ],
          given: const {(row: 7, column: 3): 1},
        ),
      ];
    case FleetMode.reconstruction:
      return [
        FleetPuzzle(
          mode: mode,
          side: 6,
          authored: solo,
          given: const {(row: 1, column: 1): 0, (row: 5, column: 4): 0},
          photos: const [
            FleetPhoto('A', ['000', '010'], fixedOrientation: true),
            FleetPhoto('B', ['10', '10', '10']),
            FleetPhoto('C', ['01', '00', '00']),
            FleetPhoto('D', ['00', '10', '00']),
            FleetPhoto('E', ['00', '01', '00']),
            FleetPhoto('F', ['001', '001']),
          ],
        ),
      ];
  }
}

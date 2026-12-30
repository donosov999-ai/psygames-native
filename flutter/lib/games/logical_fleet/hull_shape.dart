part of 'model.dart';

const fleetShapesRoute = '/games/logical-fleet?mode=shapes';

/// Translation and rotation preserve a hull identity. A mirror operation does
/// not, unless the hull already has that symmetry.
String fleetHullShape(Iterable<FleetCell> cells) {
  final points = cells.toSet();
  if (points.isEmpty) throw ArgumentError('A hull needs at least one cell');
  final top = points.map((cell) => cell.row).reduce((a, b) => a < b ? a : b);
  final bottom = points.map((cell) => cell.row).reduce((a, b) => a > b ? a : b);
  final left = points
      .map((cell) => cell.column)
      .reduce((a, b) => a < b ? a : b);
  final right = points
      .map((cell) => cell.column)
      .reduce((a, b) => a > b ? a : b);
  final silhouette = FleetPhoto('', [
    for (var row = top; row <= bottom; row++)
      [
        for (var col = left; col <= right; col++)
          points.contains((row: row, column: col)) ? '1' : '0',
      ].join(),
  ]);
  final rotations = [
    for (var turn = 0; turn < 4; turn++) silhouette.atTurns(turn).join('/'),
  ]..sort();
  return rotations.first;
}

Map<String, int> fleetHullInventory(Iterable<FleetShip> ships) {
  final inventory = <String, int>{};
  for (final ship in ships) {
    inventory.update(
      fleetHullShape(ship.cells),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  return inventory;
}

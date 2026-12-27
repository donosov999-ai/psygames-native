part of 'model.dart';

class ObservedShip {
  ObservedShip(this.origin, this.heading, this.length)
    : cells = FleetShip.line(
        1,
        origin.row,
        origin.column,
        length,
        dr: heading.dr,
        dc: heading.dc,
      ).cells;

  final FleetCell origin;
  final FleetHeading heading;
  final int length;
  final Set<FleetCell> cells;

  FleetCell get tail => (
    row: origin.row + (length - 1) * heading.dr,
    column: origin.column + (length - 1) * heading.dc,
  );
}

class ObserverFleet {
  ObserverFleet(this.puzzle);

  final FleetPuzzle puzzle;
  final _ships = <ObservedShip>[];
  final _occupied = <FleetCell, ObservedShip>{};

  List<ObservedShip> get ships => List.unmodifiable(_ships);
  ObservedShip? shipAt(FleetCell cell) => _occupied[cell];

  int remaining(int length) =>
      puzzle.fleets.single.where((size) => size == length).length -
      _ships.where((ship) => ship.length == length).length;

  bool place(ObservedShip ship) {
    if (remaining(ship.length) <= 0 ||
        ship.cells.any(
          (cell) =>
              !puzzle.contains(cell) ||
              puzzle.observers.contains(cell) ||
              _occupied.containsKey(cell),
        )) {
      return false;
    }
    _ships.add(ship);
    for (final cell in ship.cells) {
      _occupied[cell] = ship;
    }
    return true;
  }

  void removeAt(FleetCell cell) {
    final ship = shipAt(cell);
    if (ship == null) return;
    _ships.remove(ship);
    for (final part in ship.cells) {
      _occupied.remove(part);
    }
  }

  /// A nearer point on the same ray or the segment linking two points can
  /// obscure a part of the fleet. Rays are compared with integer arithmetic.
  Set<FleetCell> visible(FleetCell observer) {
    final nearest = <(int, int), (FleetCell, int)>{};
    for (final cell in _occupied.keys) {
      final dr = cell.row - observer.row;
      final dc = cell.column - observer.column;
      if (dr == 0 && dc == 0) continue;
      final steps = dr.abs().gcd(dc.abs());
      final ray = (dr ~/ steps, dc ~/ steps);
      final current = nearest[ray];
      if (current == null || steps < current.$2) nearest[ray] = (cell, steps);
    }
    return {
      for (final (cell, _) in nearest.values)
        if (!_ships.any((ship) => _crossesSight(observer, cell, ship))) cell,
    };
  }

  bool _crossesSight(FleetCell observer, FleetCell point, ObservedShip ship) {
    if (ship.length == 1) return false;
    final horizontal = ship.heading.dr == 0;
    final normal = horizontal
        ? point.row - observer.row
        : point.column - observer.column;
    if (normal == 0) return false;
    final offset = horizontal
        ? ship.origin.row - observer.row
        : ship.origin.column - observer.column;
    final scaledDistance = offset * normal.sign;
    final denominator = normal.abs();
    if (scaledDistance <= 0 || scaledDistance >= denominator) return false;
    final base = horizontal ? observer.column : observer.row;
    final delta = horizontal ? point.column - base : point.row - base;
    final intersection = base * denominator + delta * scaledDistance;
    final start = horizontal ? ship.origin.column : ship.origin.row;
    final end = horizontal ? ship.tail.column : ship.tail.row;
    return intersection >= (start < end ? start : end) * denominator &&
        intersection <= (start > end ? start : end) * denominator;
  }

  int get score => puzzle.observers.fold(
    0,
    (total, observer) => total + visible(observer).length,
  );

  bool get solved =>
      _ships.length == puzzle.fleets.single.length &&
      score <= puzzle.observerTarget!;
}

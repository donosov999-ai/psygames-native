import '../logical_fleet/model.dart';
import '../logical_fleet/signal_clues.dart';

typedef FishCell = ({int part, FleetCell cell});

const fishSteps = [
  (row: -1, column: 0),
  (row: 0, column: 1),
  (row: 1, column: 0),
  (row: 0, column: -1),
];

FleetCell fishOffset(FleetCell cell, FleetCell delta) =>
    (row: cell.row + delta.row, column: cell.column + delta.column);

bool fishAdjacent(FleetCell a, FleetCell b) =>
    (a.row - b.row).abs() + (a.column - b.column).abs() == 1;

bool fishTouch(FleetCell a, FleetCell b) =>
    (a.row - b.row).abs() <= 1 && (a.column - b.column).abs() <= 1;

class FishShipsPart {
  FishShipsPart({
    required this.cells,
    required this.fleetLengths,
    required this.clue,
    required this.anglers,
    required this.fish,
  }) : fleet = FleetPuzzle(
         mode: FleetMode.minesweeper,
         side: cells.fold<int>(
           0,
           (n, p) =>
               [n, p.row + 1, p.column + 1].reduce((a, b) => a > b ? a : b),
         ),
         authored: [
           for (final length in fleetLengths) FleetShip.line(1, 0, 0, length),
         ],
         signals: FleetSignalClues(minesweeper: clue),
       ) {
    if (cells.isEmpty ||
        fleetLengths.isEmpty ||
        clue.isEmpty ||
        !cells.containsAll(clue.keys) ||
        !cells.containsAll(anglers.keys) ||
        !cells.containsAll(fish) ||
        anglers.values.any((n) => n < 1) ||
        clue.keys.any((c) => anglers.containsKey(c) || fish.contains(c)) ||
        fish.any(anglers.containsKey)) {
      throw ArgumentError('Invalid Fish & Ships part');
    }
  }

  final Set<FleetCell> cells;
  final List<int> fleetLengths;
  final Map<FleetCell, int> clue;
  final Map<FleetCell, int> anglers;
  final Set<FleetCell> fish;
  final FleetPuzzle fleet;

  bool mayHoldHull(FleetCell cell) =>
      cells.contains(cell) &&
      !clue.containsKey(cell) &&
      !anglers.containsKey(cell) &&
      !fish.contains(cell);

  bool fleetSolved(Set<FleetCell> hull) =>
      hull.every(mayHoldHull) && fleet.solved({for (final c in hull) c: 1});
}

class FishShipsDeal {
  FishShipsDeal({required this.parts}) {
    if (parts.length != 4 || _anglers.length != _fish.length || _fish.isEmpty) {
      throw ArgumentError(
        'Fish & Ships requires four parts and paired endpoints',
      );
    }
  }

  final List<FishShipsPart> parts;
  late final Map<FishCell, int> _anglers = {
    for (final (i, part) in parts.indexed)
      for (final entry in part.anglers.entries)
        (part: i, cell: entry.key): entry.value,
  };
  late final Set<FishCell> _fish = {
    for (final (i, part) in parts.indexed)
      for (final cell in part.fish) (part: i, cell: cell),
  };

  Map<FishCell, int> get anglers => Map.unmodifiable(_anglers);
  Set<FishCell> get fish => Set.unmodifiable(_fish);

  FleetCell global(FishCell cell, List<FleetCell> origins) =>
      fishOffset(origins[cell.part], cell.cell);

  bool inField(FishCell cell) =>
      cell.part >= 0 &&
      cell.part < parts.length &&
      parts[cell.part].cells.contains(cell.cell);

  Map<FleetCell, FishCell>? positions(List<FleetCell> origins) {
    if (origins.length != parts.length) return null;
    final layout = <FleetCell, FishCell>{};
    for (final (i, part) in parts.indexed) {
      for (final cell in part.cells) {
        final p = fishOffset(origins[i], cell);
        if (layout.containsKey(p)) return null;
        layout[p] = (part: i, cell: cell);
      }
    }
    return layout;
  }

  Set<(int, int)>? seams(List<FleetCell> origins) {
    final layout = positions(origins);
    if (layout == null) return null;
    final edges = <(int, int)>{};
    final points = <(int, int)>{};
    for (final entry in layout.entries) {
      final cell = entry.key;
      final i = entry.value.part;
      for (final step in fishSteps) {
        final j = layout[fishOffset(cell, step)]?.part;
        if (j != null && i < j) edges.add((i, j));
      }
      for (final dr in const [-1, 1]) {
        for (final dc in const [-1, 1]) {
          final j = layout[fishOffset(cell, (row: dr, column: dc))]?.part;
          if (j != null && i < j) points.add((i, j));
        }
      }
    }
    if (!edges.containsAll(points)) return null;
    final connected = {0};
    while (true) {
      final old = connected.length;
      for (final (a, b) in edges) {
        if (connected.contains(a) || connected.contains(b)) {
          connected.addAll([a, b]);
        }
      }
      if (old == connected.length) break;
    }
    return connected.length == parts.length ? edges : null;
  }

  bool canLayLine(
    List<FishCell> path,
    List<FleetCell> origins,
    Set<FishCell> hulls, {
    bool complete = false,
  }) {
    if (path.isEmpty) return false;
    final limit = _anglers[path.first];
    if (limit == null ||
        path.length > limit + 1 ||
        (complete && path.length != limit + 1)) {
      return false;
    }
    if (path.toSet().length != path.length ||
        path.any(
          (c) =>
              !inField(c) ||
              hulls.contains(c) ||
              parts[c.part].clue.containsKey(c.cell),
        )) {
      return false;
    }
    var crossings = 0;
    for (var i = 1; i < path.length; i++) {
      final from = path[i - 1];
      final to = path[i];
      if (_anglers.containsKey(to) ||
          !fishAdjacent(global(from, origins), global(to, origins))) {
        return false;
      }
      if (from.part != to.part && ++crossings > 1) return false;
      final endpoint = i == limit;
      if (_fish.contains(to) != endpoint) return false;
    }
    return true;
  }

  bool solved({
    required List<FleetCell> origins,
    required Set<FishCell> hulls,
    required List<List<FishCell>> lines,
  }) {
    final edges = seams(origins);
    if (edges == null ||
        lines.length != _anglers.length ||
        !hulls.every(inField)) {
      return false;
    }
    for (final (i, part) in parts.indexed) {
      if (!part.fleetSolved({
        for (final c in hulls)
          if (c.part == i) c.cell,
      })) {
        return false;
      }
    }
    final placed = {for (final c in hulls) global(c, origins): c.part};
    for (final entry in placed.entries) {
      final cell = entry.key;
      for (var r = -1; r <= 1; r++) {
        for (var c = -1; c <= 1; c++) {
          final other = placed[fishOffset(cell, (row: r, column: c))];
          if (other != null && other != entry.value) return false;
        }
      }
    }
    final used = <FishCell>{};
    final directions = <(int, int)>{};
    for (final line in lines) {
      if (!canLayLine(line, origins, hulls, complete: true) ||
          !line.every(used.add)) {
        return false;
      }
      final from = line.first.part;
      final to = line.last.part;
      if (from != to && !directions.add((from, to))) return false;
    }
    return directions.length == 2 * edges.length &&
        edges.every(
          (pair) =>
              directions.contains(pair) &&
              directions.contains((pair.$2, pair.$1)),
        );
  }
}

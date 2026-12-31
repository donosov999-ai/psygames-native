import 'model.dart';

typedef QuadEdgeClue = ({FleetHeading edge, int lane, int length});
typedef QuadSeamClue = ({int lane, int length});
typedef QuadSight = ({int distance, int length});

class QuadFleetPuzzle {
  QuadFleetPuzzle({
    required this.quadrants,
    required this.externalClues,
    required this.seamClues,
  }) {
    if (quadrants.length != 4 ||
        externalClues.length != 4 ||
        seamClues.length != 4 ||
        quadrants.any((puzzle) => puzzle.side != side)) {
      throw ArgumentError('A quad fleet needs four equally sized quadrants');
    }
  }

  final List<FleetPuzzle> quadrants;
  final List<List<QuadEdgeClue>> externalClues;
  final List<List<QuadSeamClue>> seamClues;
  int get side => quadrants.first.side;

  static const seams = [
    (a: 0, aEdge: FleetHeading.right, b: 1, bEdge: FleetHeading.left),
    (a: 2, aEdge: FleetHeading.right, b: 3, bEdge: FleetHeading.left),
    (a: 0, aEdge: FleetHeading.down, b: 2, bEdge: FleetHeading.up),
    (a: 1, aEdge: FleetHeading.down, b: 3, bEdge: FleetHeading.up),
  ];

  QuadSight? scan(Map<FleetCell, int> sizes, FleetHeading edge, int lane) {
    for (var distance = 0; distance < side; distance++) {
      final cell = switch (edge) {
        FleetHeading.up => (row: distance, column: lane),
        FleetHeading.right => (row: lane, column: side - 1 - distance),
        FleetHeading.down => (row: side - 1 - distance, column: lane),
        FleetHeading.left => (row: lane, column: distance),
      };
      if (sizes[cell] case final length?) {
        return (distance: distance, length: length);
      }
    }
    return null;
  }

  static int? nearestLength(QuadSight? a, QuadSight? b) {
    if (a == null) return b?.length;
    if (b == null || a.distance < b.distance) return a.length;
    if (b.distance < a.distance) return b.length;
    return a.length == b.length ? a.length : null;
  }

  Map<FleetCell, int>? solvedQuadrant(int index, Map<FleetCell, int> occupied) {
    final puzzle = quadrants[index];
    if (occupied.entries.any(
      (entry) =>
          !puzzle.contains(entry.key) ||
          entry.value != 1 ||
          puzzle.locked(entry.key),
    )) {
      return null;
    }
    final ships = puzzle.completeFleet(occupied);
    if (ships == null) return null;
    final sizes = {
      for (final ship in ships)
        for (final cell in ship.cells) cell: ship.length,
    };
    return externalClues[index].every(
          (clue) => scan(sizes, clue.edge, clue.lane)?.length == clue.length,
        )
        ? sizes
        : null;
  }

  bool won(List<Map<FleetCell, int>> boards) {
    if (boards.length != quadrants.length) return false;
    final sizes = <Map<FleetCell, int>>[];
    for (final (index, board) in boards.indexed) {
      final solved = solvedQuadrant(index, board);
      if (solved == null) return false;
      sizes.add(solved);
    }
    for (final (index, seam) in seams.indexed) {
      for (final clue in seamClues[index]) {
        if (nearestLength(
              scan(sizes[seam.a], seam.aEdge, clue.lane),
              scan(sizes[seam.b], seam.bEdge, clue.lane),
            ) !=
            clue.length) {
          return false;
        }
      }
    }
    return true;
  }
}

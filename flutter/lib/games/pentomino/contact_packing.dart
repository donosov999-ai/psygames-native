import 'model.dart';

typedef GridEdge = ({Cell vertex, bool horizontal});

enum PieceContact { corners, edges }

/// Contact clues describe the exact set of contacts between different pieces.
/// A clue can be unfulfilled while pieces remain in the tray.
class ContactPuzzle {
  const ContactPuzzle({
    required this.width,
    required this.height,
    required this.contact,
    this.blocked = const {},
    this.dots = const {},
    this.borders = const {},
  });

  final int width;
  final int height;
  final PieceContact contact;
  final Set<Cell> blocked;
  final Set<Cell> dots;
  final Set<GridEdge> borders;

  bool accepts(Map<int, Set<Cell>> placed, {bool complete = false}) {
    final occupied = <Cell, int>{
      for (final entry in placed.entries)
        for (final cell in entry.value) cell: entry.key,
    };
    final actualDots = <Cell>{};
    final actualBorders = <GridEdge>{};
    for (final MapEntry(key: cell, value: piece) in occupied.entries) {
      bool other(Cell offset) {
        final neighbor = occupied[cell + offset];
        return neighbor != null && neighbor != piece;
      }

      if (other(const Cell(1, 0))) {
        actualBorders.add((vertex: cell + const Cell(1, 0), horizontal: false));
      }
      if (other(const Cell(0, 1))) {
        actualBorders.add((vertex: cell + const Cell(0, 1), horizontal: true));
      }
      if (other(const Cell(1, 1))) actualDots.add(cell + const Cell(1, 1));
      if (other(const Cell(-1, 1))) actualDots.add(cell + const Cell(0, 1));
    }
    return switch (contact) {
      PieceContact.corners =>
        actualBorders.isEmpty &&
            dots.containsAll(actualDots) &&
            (!complete || actualDots.length == dots.length),
      PieceContact.edges =>
        borders.containsAll(actualBorders) &&
            (!complete || actualBorders.length == borders.length),
    };
  }
}

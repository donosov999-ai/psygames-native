import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/contact_packing.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';

void main() {
  const domino = [Cell(0, 0), Cell(1, 0)];

  PlacementPuzzle puzzle(
    int width,
    int height,
    List<Piece> pieces,
    PieceContact contact, {
    List<Cell> blocked = const [],
    Set<Cell> dots = const {},
    Set<GridEdge> borders = const {},
  }) => PlacementPuzzle(
    width,
    height,
    pieces,
    PlacementGoal.packing,
    blocked: blocked,
    contact: ContactPuzzle(
      width: width,
      height: height,
      contact: contact,
      blocked: blocked.toSet(),
      dots: dots,
      borders: borders,
    ),
  );

  test('corner clues are exact and never authorize an edge contact', () {
    final layout = puzzle(
      4,
      3,
      [domino, domino],
      PieceContact.corners,
      dots: {Cell(2, 1)},
    );
    final first = PlacementBoard(layout).place(0, const Cell(0, 0))!;
    expect(first.solved, isFalse);
    expect(first.place(1, const Cell(1, 1)), isNull);
    expect(first.place(1, const Cell(0, 2))!.solved, isFalse);
    final complete = first.place(1, const Cell(2, 1))!;
    expect(complete.solved, isTrue);
  });

  test('rotation and reflection apply before boundary and overlap checks', () {
    final layout = puzzle(4, 3, [
      [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)],
      domino,
    ], PieceContact.edges);
    final board = PlacementBoard(layout)
        .place(0, const Cell(0, 0), turns: 1, mirror: true)!;
    expect(board.placed[0], {
      const Cell(2, 1),
      const Cell(1, 1),
      const Cell(0, 1),
      const Cell(0, 0),
    });
    expect(board.place(1, const Cell(0, 1)), isNull);
    expect(PlacementBoard(layout).place(0, const Cell(2, 0), turns: 1), isNull);
  });

  test('shared edges must be marked and a dot contact alone is allowed', () {
    final layout = puzzle(
      4,
      4,
      [domino, domino],
      PieceContact.edges,
      blocked: [const Cell(3, 0)],
      borders: {(vertex: Cell(2, 0), horizontal: false)},
    );
    final first = PlacementBoard(layout).place(0, const Cell(0, 0))!;
    expect(first.place(1, const Cell(2, 0)), isNull);
    expect(first.place(1, const Cell(3, 3)), isNull);
    expect(first.place(1, const Cell(1, 1)), isNull);
    expect(first.place(1, const Cell(2, 1))!.solved, isFalse);
    expect(first.place(1, const Cell(2, 0), turns: 1)!.solved, isTrue);
  });
}

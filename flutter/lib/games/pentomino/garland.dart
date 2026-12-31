import 'model.dart';
import 'sight_packing.dart';

enum GarlandSide { penta, tetra }

class GarlandLevel {
  const GarlandLevel({
    required this.width,
    required this.height,
    required this.printed,
    required this.garland,
    required this.pieces,
    required this.needsGarland,
    required this.exampleAnchor,
    required this.solution,
  });

  final int width;
  final int height;
  final Map<Cell, int> printed;
  final Map<Cell, int> garland;
  final Map<GarlandSide, List<Piece>> pieces;
  final GarlandSide needsGarland;
  final Cell exampleAnchor;
  final Map<GarlandSide, List<Set<Cell>>> solution;

  Map<Cell, int>? extraClues(Cell anchor) {
    final translated = garland.map(
      (cell, clue) => MapEntry(cell + anchor, clue),
    );
    if (translated.keys.any(
      (cell) =>
          cell.x < 0 ||
          cell.y < 0 ||
          cell.x >= width ||
          cell.y >= height ||
          printed.containsKey(cell),
    )) {
      return null;
    }
    return translated;
  }

  PlacementPuzzle puzzle(GarlandSide side, {Map<Cell, int> extra = const {}}) =>
      PlacementPuzzle(
        width,
        height,
        pieces[side]!,
        PlacementGoal.packing,
        sight: SightPuzzle(width, height, {...printed, ...extra}),
      );
}

class GarlandRound {
  const GarlandRound(
    this.level, {
    this.boards = const {},
    this.target,
    this.anchor,
  });

  final GarlandLevel level;
  final Map<GarlandSide, List<PlacementMoveRecord>> boards;
  final GarlandSide? target;
  final Cell? anchor;

  Map<Cell, int> extraFor(GarlandSide side) =>
      target == side && anchor != null ? level.extraClues(anchor!)! : const {};

  PlacementBoard board(GarlandSide side) {
    var board = PlacementBoard(level.puzzle(side, extra: extraFor(side)));
    for (final move in boards[side] ?? const <PlacementMoveRecord>[]) {
      board = board.place(
        move.piece,
        move.anchor,
        turns: move.turns,
        mirror: move.mirror,
      )!;
    }
    return board;
  }

  GarlandRound? place(GarlandSide side, PlacementMoveRecord move) {
    final current = board(side);
    if (current.placed.containsKey(move.piece) ||
        current.place(
              move.piece,
              move.anchor,
              turns: move.turns,
              mirror: move.mirror,
            ) ==
            null) {
      return null;
    }
    return GarlandRound(
      level,
      boards: {
        ...boards,
        side: [...?boards[side], move],
      },
      target: target,
      anchor: anchor,
    );
  }

  GarlandRound? applyGarland(GarlandSide side, Cell position) {
    final extra = level.extraClues(position);
    if (extra == null ||
        board(side).placed.values
            .any((shape) => shape.any(extra.containsKey))) {
      return null;
    }
    return GarlandRound(level, boards: boards, target: side, anchor: position);
  }

  bool get filled => GarlandSide.values.every((side) => board(side).allPlaced);

  bool get solved =>
      target == level.needsGarland &&
      anchor != null &&
      GarlandSide.values.every((side) => board(side).solved);
}

typedef PlacementMoveRecord = ({
  int piece,
  Cell anchor,
  int turns,
  bool mirror,
});

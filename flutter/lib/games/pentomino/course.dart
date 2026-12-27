import 'model.dart';
import 'letter_tiles.dart';
import 'letter_shapes.dart';

typedef PlacementMove = ({Cell cell, int turns, bool mirror});
PlacementMove _move(int x, int y, [int turns = 0, bool mirror = false]) =>
    (cell: Cell(x, y), turns: turns, mirror: mirror);

class PlacementLevel {
  const PlacementLevel(this.puzzle, this.solution, {this.caption});
  final PlacementPuzzle puzzle;
  final List<PlacementMove> solution;
  final String? caption;
}

Map<PlacementGoal, List<PlacementLevel>>? _loadedCourse;
Map<PlacementGoal, List<PlacementLevel>> get placementCourse =>
    _loadedCourse ??= {
      for (final entry in placementLessons.entries)
        entry.key: List<PlacementLevel>.unmodifiable([
          PlacementLevel(entry.value, _opening[entry.key]!),
          for (var stage = 1; stage < 9; stage++) _level(entry.key, stage),
          if (entry.key == PlacementGoal.diogen) ...[
            for (final layout in letterShapeLayouts) _letterShapes(layout),
            for (final layout in letterShapeBonuses)
              _letterShapes(layout, caption: layout.$1),
          ] else
            _level(entry.key, 9),
        ]),
    };

final _opening = {
  PlacementGoal.maximal: [_move(0, 1)],
  PlacementGoal.sieve: [_move(0, 0)],
  PlacementGoal.snake: [_move(0, 0), _move(4, 1)],
  PlacementGoal.letters: [_move(1, 0)],
  PlacementGoal.packing: [_move(0, 0, 1), _move(1, 0, 3)],
  PlacementGoal.sums: [_move(1, 0)],
  PlacementGoal.diogen: [_move(0, 0, 1), _move(3, 0)],
  PlacementGoal.rhombi: [_move(0, 0), _move(2, 1)],
  PlacementGoal.drop: [_move(0, 0, 1)],
  PlacementGoal.halves: [_move(0, 0), _move(4, 0)],
};

PlacementLevel _level(PlacementGoal goal, int stage) {
  final stock = placementLessons[goal]!;
  final band = (stage - 1) ~/ 3;
  final variation = (stage - 1) % 3;
  switch (goal) {
    case PlacementGoal.alphabet:
      throw ArgumentError.value(goal, 'goal');
    case PlacementGoal.maximal:
      final bars = band + 1;
      final height = bars * 2 + 1;
      return _authored(
        PlacementPuzzle(
          5,
          height,
          [
            if (band == 2) ...stock.pieces.skip(1),
            for (var i = 0; i < bars; i++) stock.pieces.first,
            if (band != 2) ...stock.pieces.skip(1),
          ],
          goal,
          target: band == 2 ? 2 : bars,
          blocked: [
            for (var i = 0; i <= variation; i++)
              Cell((i * 2 + band) % 5, i.isEven ? 0 : height - 1),
          ],
        ),
        band == 2
            ? [_move(0, 1), variation == 0 ? _move(3, 3, 2) : _move(1, 4, 1)]
            : [for (var i = 0; i < bars; i++) _move(0, 2 * i + 1)],
      );
    case PlacementGoal.sieve:
      return _sieve(stage);
    case PlacementGoal.snake:
      final bars = band < 2 ? 1 : 2;
      final y = variation;
      final x = bars * 5 - 1;
      final tail = band == 0
          ? stock.pieces.last
          : placementLessons[PlacementGoal.maximal]!.pieces.first;
      final tailTurn = band == 0 ? 0 : 1;
      return _authored(
        PlacementPuzzle(
          x + 2,
          y + (band == 0 ? 5 : 6),
          [...List.filled(bars, stock.pieces.first), tail],
          goal,
          endpoints: [
            Cell(0, y),
            Cell(x + (band == 0 ? 1 : 0), y + (band == 0 ? 4 : 5)),
          ],
        ),
        [
          for (var i = 0; i < bars; i++) _move(i * 5, y),
          _move(x, y + 1, tailTurn),
        ],
      );
    case PlacementGoal.letters:
      final pieces = [
        stock.pieces.single,
        if (band >= 1) placementLessons[PlacementGoal.sums]!.pieces.single,
      ];
      final moves = [
        _move(variation, 0),
        if (band >= 1) _move(variation, 4, band - 1),
      ];
      final height = band == 0 ? 4 : 7;
      final width = 5 + band;
      final tiles = PentominoLetterTiles.data!;
      final grid = List.generate(height, (_) => List.filled(width, tiles.fill));
      final alphabet = tiles.sequence;
      for (final (i, move) in moves.indexed) {
        for (final (j, offset) in orient(
          pieces[i],
          turns: move.turns,
        ).indexed) {
          final cell = move.cell + offset;
          grid[cell.y][cell.x] =
              alphabet[(i * 5 + j + stage) % alphabet.length];
        }
      }
      return _authored(
        PlacementPuzzle(
          width,
          height,
          pieces,
          goal,
          letters: grid.map((row) => row.join()).toList(),
        ),
        moves,
      );
    case PlacementGoal.packing:
      final pairs = band + 1;
      const pocket = [
        Cell(0, 0),
        Cell(1, 0),
        Cell(0, 1),
        Cell(1, 1),
        Cell(0, 2),
      ];
      final shape = switch (variation) {
        0 => pocket,
        1 => stock.pieces.first,
        _ => placementLessons[PlacementGoal.maximal]!.pieces.first,
      };
      return _authored(
        PlacementPuzzle(
          5 + (band == 0 ? 1 : 0),
          2 * pairs + (band == 0 ? 2 : 1),
          List.filled(pairs * 2, shape),
          goal,
        ),
        [
          for (var i = 0; i < pairs; i++)
            ...switch (variation) {
              0 => [_move(2, i * 2, 1), _move(0, i * 2, 3)],
              1 => [_move(0, i * 2, 1), _move(1, i * 2, 3)],
              _ => [_move(0, i * 2), _move(0, i * 2 + 1)],
            },
        ],
      );
    case PlacementGoal.sums:
    case PlacementGoal.diogen:
      final pieces = [
        ...stock.pieces,
        if (band >= 1) placementLessons[PlacementGoal.maximal]!.pieces.last,
        if (band == 2) placementLessons[PlacementGoal.sieve]!.pieces.single,
      ];
      final moves = [
        if (goal == PlacementGoal.sums)
          _move(variation, 0, band)
        else ...[
          _move(0, 0, 1),
          _move(3, variation),
        ],
        if (band >= 1) _move(0, 6, 1),
        if (band == 2) _move(5, 6, variation),
      ];
      return _authored(
        PlacementPuzzle(
          8,
          band == 0 ? 5 : 9,
          pieces,
          goal,
          weights: goal == PlacementGoal.sums
              ? [
                  for (final (i, piece) in pieces.indexed)
                    [
                      for (var j = 0; j < piece.length; j++)
                        1 + (stage * 2 + i * 3 + j * 7) % 9,
                    ],
                ]
              : const [],
        ),
        moves,
      );
    case PlacementGoal.rhombi:
      return _authored(
        PlacementPuzzle(
          5 + variation,
          4 + band * 2,
          List.filled(2 + band, stock.pieces.first),
          goal,
        ),
        [
          _move(variation, 0),
          _move(variation + 2, 1),
          if (band >= 1) _move(0, 3, variation),
          if (band == 2) _move(variation + 2, 5, 0),
        ],
      );
    case PlacementGoal.drop:
      return _drop(stage, stock.pieces);
    case PlacementGoal.halves:
      const halfShapes = [
        [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2), Cell(2, 2)],
        [Cell(0, 0), Cell(0, 1), Cell(1, 1), Cell(1, 2), Cell(2, 2)],
        [Cell(1, 0), Cell(2, 0), Cell(0, 1), Cell(1, 1), Cell(1, 2)],
      ];
      return _authored(
        PlacementPuzzle(
          7,
          3,
          [halfShapes[band], halfShapes[(band + 1) % 3]],
          goal,
          halfDistances: const [[], [], [], []],
        ),
        [_move(0, 0, variation), _move(4, 0, stage % 4, band == 2)],
      );
  }
}

PlacementLevel _letterShapes(
  (String, List<(int, int, int)>) layout, {
  String? caption,
}) {
  final (word, anchors) = layout;
  final pieces = wordPieces(word);
  final bounds = letterShapeBounds(pieces, anchors);
  final level = _authored(
    PlacementPuzzle(bounds.width, bounds.height, pieces, PlacementGoal.diogen),
    [for (final (x, y, turns) in anchors) _move(x, y, turns)],
  );
  return PlacementLevel(level.puzzle, level.solution, caption: caption);
}

PlacementLevel _sieve(int stage) {
  final cross = placementLessons[PlacementGoal.sieve]!.pieces.single;
  final elbow = placementLessons[PlacementGoal.snake]!.pieces.last;
  final upsilon = placementLessons[PlacementGoal.drop]!.pieces.first;
  final tee = placementLessons[PlacementGoal.sums]!.pieces.single;
  const cup = [Cell(0, 0), Cell(2, 0), Cell(0, 1), Cell(1, 1), Cell(2, 1)];
  const pocket = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1), Cell(0, 2)];
  const notch = [Cell(1, 0), Cell(2, 0), Cell(0, 1), Cell(1, 1), Cell(1, 2)];
  const zigzag = [Cell(0, 0), Cell(1, 0), Cell(1, 1), Cell(2, 1), Cell(3, 1)];
  final (pieces, moves) = [
    ([elbow, cup], [_move(0, 0), _move(1, 0, 1)]),
    ([elbow, pocket], [_move(0, 0), _move(1, 0, 2)]),
    ([tee, cup], [_move(0, 0), _move(0, 2)]),
    ([elbow, upsilon], [_move(0, 2), _move(0, 0)]),
    ([upsilon, pocket], [_move(0, 0), _move(0, 3, 2, true)]),
    ([upsilon, zigzag], [_move(0, 0), _move(0, 3, 1, true)]),
    ([cross, cup], [_move(0, 2), _move(0, 0)]),
    ([cross, pocket], [_move(0, 0), _move(3, 0)]),
    ([cross, notch], [_move(2, 0), _move(0, 0)]),
  ][stage - 1];

  return _authored(PlacementPuzzle(7, 7, pieces, PlacementGoal.sieve), moves);
}

PlacementLevel _drop(int stage, List<Piece> stock) {
  // The tray can supply alternating Y and X until no drop fits.
  // Each recorded solution attains the exact maximum for this grid.
  final boards = [
    (3, 6, [_move(1, 0), _move(0, 0)]),
    (3, 7, [_move(0, 0), _move(0, 0)]),
    (4, 5, [_move(0, 0, 1), _move(0, 0), _move(2, 0)]),
    (4, 6, [_move(2, 0), _move(0, 0), _move(0, 0, 1, true)]),
    (5, 6, [_move(0, 0, 1), _move(0, 0), _move(3, 0)]),
    (
      5,
      7,
      [
        _move(0, 0, 1),
        _move(0, 0),
        _move(3, 0),
        _move(0, 0),
        _move(3, 0, 0, true),
      ],
    ),
    (
      5,
      8,
      [
        _move(3, 0, 2),
        _move(0, 0),
        _move(0, 0, 2),
        _move(1, 0),
        _move(3, 0),
        _move(0, 0),
      ],
    ),
    (
      4,
      7,
      [_move(0, 0, 1), _move(0, 0), _move(2, 0), _move(1, 0), _move(0, 0, 2)],
    ),
    (
      4,
      8,
      [
        _move(0, 0, 1),
        _move(1, 0),
        _move(0, 0, 0, true),
        _move(0, 0),
        _move(2, 0, 2, true),
      ],
    ),
  ];
  final (width, height, moves) = boards[stage - 1];
  return _authored(
    PlacementPuzzle(width, height, [
      for (var i = 0; i < width * height ~/ 5; i++) stock[i % 2],
    ], PlacementGoal.drop),
    moves,
  );
}

PlacementLevel _authored(PlacementPuzzle setup, List<PlacementMove> moves) {
  var board = PlacementBoard(setup);
  for (final (piece, move) in moves.indexed) {
    final next = board.place(
      piece,
      move.cell,
      turns: move.turns,
      mirror: move.mirror,
    );
    if (next == null) {
      throw StateError(
        'Illegal authored move: ${setup.goal.name} ${setup.width}x${setup.height}, piece $piece',
      );
    }
    board = next;
  }
  final projections = board.projections;
  final hasClues = switch (setup.goal) {
    PlacementGoal.snake ||
    PlacementGoal.sums ||
    PlacementGoal.diogen ||
    PlacementGoal.rhombi => true,
    _ => false,
  };
  final puzzle = PlacementPuzzle(
    setup.width,
    setup.height,
    setup.pieces,
    setup.goal,
    target: setup.goal == PlacementGoal.maximal ? setup.target : board.score,
    blocked: setup.blocked,
    endpoints: setup.endpoints,
    letters: setup.letters,
    weights: setup.weights,
    rowTargets: hasClues ? projections.rows : const [],
    columnTargets: hasClues ? projections.columns : const [],
    diagonalTargets: setup.hex || setup.hasWeights
        ? projections.diagonals
        : const [],
    antiDiagonalTargets: setup.hasWeights
        ? projections.antiDiagonals
        : const [],
    halfDistances: setup.split ? board.edgeDistances! : const [],
  );
  return PlacementLevel(puzzle, List.unmodifiable(moves));
}

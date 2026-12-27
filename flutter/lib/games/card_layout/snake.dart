import 'dart:math';

import 'model.dart';

typedef SnakeCell = Point<int>;
typedef SnakeMove = ({SnakeCell cell, LayoutCard card, bool vertical});
typedef SnakeLine = ({int cells, int weight});

const snakeJoker = (rank: 0, suit: 0);
const _directions = [
  SnakeCell(0, -1),
  SnakeCell(1, 0),
  SnakeCell(0, 1),
  SnakeCell(-1, 0),
];

int snakeWeight(LayoutCard card) => card == snakeJoker
    ? 14
    : (card.rank - 10) * const [0, 1, 3, 2, 4][card.suit];

class CardSnakeLevel {
  const CardSnakeLevel(
    this.width,
    this.height,
    this.rows,
    this.columns,
    this.solution,
    this.givens,
  );
  final int width;
  final int height;
  final List<SnakeLine> rows;
  final List<SnakeLine> columns;
  final List<SnakeMove> solution;
  final int givens;

  CardSnakeBoard start() =>
      CardSnakeBoard(this, List.unmodifiable(solution.take(givens)));
}

class CardSnakeBoard {
  const CardSnakeBoard(this.level, [this.moves = const []]);
  final CardSnakeLevel level;
  final List<SnakeMove> moves;

  static SnakeCell end(SnakeMove move) =>
      move.cell +
      (move.vertical ? const SnakeCell(0, 1) : const SnakeCell(1, 0));

  Map<SnakeCell, int> get owners => {
    for (final (index, move) in moves.indexed) ...{
      move.cell: index,
      end(move): index,
    },
  };

  CardSnakeBoard? place(SnakeMove move) {
    final card = move.card;
    final validCard = card == snakeJoker
        ? !moves.any((move) => move.card == snakeJoker)
        : card.rank >= 11 &&
              card.rank <= 14 &&
              card.suit >= 1 &&
              card.suit <= 4;
    if (!validCard) return null;
    final used = owners;
    for (final cell in [move.cell, end(move)]) {
      if (cell.x < 0 ||
          cell.y < 0 ||
          cell.x >= level.width ||
          cell.y >= level.height ||
          used.containsKey(cell)) {
        return null;
      }
    }
    return CardSnakeBoard(level, List.unmodifiable([...moves, move]));
  }

  CardSnakeBoard? remove(SnakeCell cell) {
    final index = owners[cell];
    if (index == null || index < level.givens) return null;
    return CardSnakeBoard(
      level,
      List.unmodifiable([...moves]..removeAt(index)),
    );
  }

  SnakeLine line(int index, {required bool row}) {
    final cards = <int>{};
    var cells = 0;
    for (final entry in owners.entries) {
      if ((row ? entry.key.y : entry.key.x) != index) continue;
      cells++;
      cards.add(entry.value);
    }
    return (
      cells: cells,
      weight: cards.fold(0, (sum, id) => sum + snakeWeight(moves[id].card)),
    );
  }

  bool get solved {
    final occupied = owners;
    if (!moves.any((move) => move.card == snakeJoker) ||
        !level.rows.indexed.every(
          (entry) => line(entry.$1, row: true) == entry.$2,
        ) ||
        !level.columns.indexed.every(
          (entry) => line(entry.$1, row: false) == entry.$2,
        )) {
      return false;
    }
    final graph = {
      for (final cell in occupied.keys)
        cell: [
          for (final step in _directions)
            if (occupied.containsKey(cell + step)) cell + step,
        ],
    };
    if (graph.isEmpty ||
        graph.values.any((neighbors) => neighbors.length != 2)) {
      return false;
    }

    final path = <SnakeCell>[];
    final start = graph.keys.first;
    var cell = start;
    SnakeCell? previous;
    do {
      path.add(cell);
      final next = graph[cell]!.firstWhere((neighbor) => neighbor != previous);
      previous = cell;
      cell = next;
    } while (cell != start);
    if (path.length != graph.length) return false;

    // Diagonal neighbors at a single bend are part of the same local path.
    // A diagonal contact between nonconsecutive turns touches the loop itself.
    final positions = {for (final (i, point) in path.indexed) point: i};
    for (final (i, point) in path.indexed) {
      for (final dx in [-1, 1]) {
        for (final dy in [-1, 1]) {
          final j = positions[point + SnakeCell(dx, dy)];
          if (j != null &&
              min((i - j).abs(), path.length - (i - j).abs()) > 2) {
            return false;
          }
        }
      }
    }

    final cards = <int>[];
    for (final point in path) {
      final card = occupied[point]!;
      if (cards.isEmpty || cards.last != card) cards.add(card);
    }
    if (cards.last == cards.first) cards.removeLast();
    if (cards.length != moves.length) return false;
    for (final (i, id) in cards.indexed) {
      final current = moves[id].card;
      final next = moves[cards[(i + 1) % cards.length]].card;
      if (current == snakeJoker) {
        final before = moves[cards[(i + cards.length - 1) % cards.length]].card;
        if (before.suit != next.suit) return false;
      } else if (next != snakeJoker &&
          (current.rank == next.rank || current.suit == next.suit)) {
        return false;
      }
    }
    return true;
  }
}

// Original perimeters and card sequences. All cells of a card share its
// value, and a card spanning two cells on one line is counted once there.
final cardSnakeCourse = List<CardSnakeLevel>.unmodifiable([
  _level(4, 4, 3, 3, 1, 0, 0, 2),
  _level(5, 4, 4, 3, 0, 1, 1, 2),
  _level(4, 5, 3, 4, 1, 0, 2, 1),
  _level(5, 5, 4, 4, 1, 0, 3, 1),
  _level(6, 5, 5, 4, 0, 1, 4, 1),
  _level(5, 6, 4, 5, 0, 1, 5, 0),
  _level(6, 6, 5, 5, 1, 1, 6, 0),
  _level(7, 6, 6, 5, 1, 0, 7, 0),
  _level(6, 7, 5, 6, 0, 1, 8, 0),
  _level(8, 7, 7, 6, 1, 1, 9, 0, notch: true),
]);

CardSnakeLevel _level(
  int width,
  int height,
  int loopWidth,
  int loopHeight,
  int x,
  int y,
  int seed,
  int givens, {
  bool notch = false,
}) {
  final perimeter = [
    for (var col = 0; col < loopWidth; col++)
      if (notch && col == 3) ...[
        SnakeCell(x + 2, y + 1),
        SnakeCell(x + 3, y + 1),
        SnakeCell(x + 4, y + 1),
      ] else
        SnakeCell(x + col, y),
    for (var row = 1; row < loopHeight; row++)
      SnakeCell(x + loopWidth - 1, y + row),
    for (var col = loopWidth - 2; col >= 0; col--)
      SnakeCell(x + col, y + loopHeight - 1),
    for (var row = loopHeight - 2; row > 0; row--) SnakeCell(x, y + row),
  ];
  final count = perimeter.length ~/ 2;
  final moves = <SnakeMove>[];
  for (var i = 0; i < count; i++) {
    final first = perimeter[(i * 2 + seed) % perimeter.length];
    final second = perimeter[(i * 2 + seed + 1) % perimeter.length];
    final suit = i == 1 || i == count - 1
        ? 1 + seed % 4
        : 1 + (seed + (i.isEven ? 1 : 2)) % 4;
    moves.add((
      cell: SnakeCell(min(first.x, second.x), min(first.y, second.y)),
      vertical: first.x == second.x,
      card: i == 0 ? snakeJoker : (rank: 11 + (i + seed) % 4, suit: suit),
    ));
  }
  final solution = List<SnakeMove>.unmodifiable(moves);
  final scratch = CardSnakeBoard(
    CardSnakeLevel(width, height, [], [], solution, givens),
    solution,
  );
  return CardSnakeLevel(
    width,
    height,
    List.unmodifiable([
      for (var row = 0; row < height; row++) scratch.line(row, row: true),
    ]),
    List.unmodifiable([
      for (var col = 0; col < width; col++) scratch.line(col, row: false),
    ]),
    solution,
    givens,
  );
}

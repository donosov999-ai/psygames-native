import 'dart:convert';

import 'model.dart';

typedef GoodsPickMove = ({int from, int index, int to});

enum GoodsSearchStatus { won, impossible, exhausted }

typedef GoodsSearchResult = ({
  GoodsSearchStatus status,
  List<GoodsPickMove> path,
  int nodes,
});

String _key(GoodsPlay play, {required bool interchangeable}) {
  final board = play.board;
  if (interchangeable) {
    final shelves = [
      for (final (index, cell) in board.cells.indexed)
        jsonEncode([board.capOf(index), cell.toList()..sort()]),
    ]..sort();
    return shelves.join('|');
  }
  return jsonEncode([
    board.cells,
    board.caps,
    board.jokers,
    board.ids,
    board.col,
    board.back,
    [
      for (final shelf in board.queue) [shelf.cell, shelf.cap, shelf.joker],
    ],
    [
      for (final o in play.obstacles)
        if (o == null) null else [o.kind, o.movesLeft],
    ],
    play.frozenRow,
    play.frozenType,
  ]);
}

/// Favor clearing items, then colocating matches. Ordering never prunes a move.
int _priority(GoodsPlay play) {
  var score = 0;
  for (final shelf in [...play.board.cells, ...?play.board.back]) {
    score += shelf.length * 16;
    final counts = <int, int>{};
    for (final item in shelf) {
      counts[item] = (counts[item] ?? 0) + 1;
    }
    for (final count in counts.values) {
      score -= count * (count - 1);
    }
  }
  for (final shelf in play.board.queue) {
    score += shelf.cell.length * 16;
  }
  return score;
}

/// Bound for boards where each type occurs exactly three times and must clear.
int _plainLowerBound(GoodsPlay play) {
  final largest = <int, int>{};
  for (final shelf in play.board.cells) {
    final counts = <int, int>{};
    for (final item in shelf) {
      final count = counts[item] = (counts[item] ?? 0) + 1;
      if (count > (largest[item] ?? 0)) largest[item] = count;
    }
  }
  return largest.values.fold(0, (sum, count) => sum + kTriple - count);
}

/// Searches indexed player moves within a fixed depth. A complete traversal
/// proves no path within that limit. A cutoff conveys no solvability verdict.
GoodsSearchResult searchGoodsPlayerMoves(
  GoodsPlay start, {
  required int maxMoves,
  required int nodeBudget,
  Duration? deadline,
}) {
  final clock = Stopwatch()..start();
  final interchangeable =
      !start.level.strict &&
      start.level.goal.kind != 'free' &&
      start.board.col == null &&
      start.board.queue.isEmpty &&
      (start.board.back?.every((row) => row.isEmpty) ?? true) &&
      start.obstacles.every((obstacle) => obstacle == null) &&
      start.frozenRow == null;
  final counts = <int, int>{};
  for (final shelf in start.board.cells) {
    for (final item in shelf) {
      counts[item] = (counts[item] ?? 0) + 1;
    }
  }
  final useLowerBound =
      interchangeable &&
      start.level.goal.kind != 'pick' &&
      counts.values.every((count) => count == kTriple);
  final seen = <String, int>{};
  final path = <GoodsPickMove>[];
  var nodes = 0;
  bool late() => deadline != null && clock.elapsed >= deadline;

  GoodsSearchStatus visit(GoodsPlay play, int remaining) {
    if (play.won) return GoodsSearchStatus.won;
    if (remaining <= 0) return GoodsSearchStatus.impossible;
    if (nodes >= nodeBudget || late()) return GoodsSearchStatus.exhausted;
    nodes++;
    if (useLowerBound && _plainLowerBound(play) > remaining) {
      return GoodsSearchStatus.impossible;
    }
    // Covers are display-only. The actual player can move a covered item.
    final key = _key(play, interchangeable: interchangeable);
    if ((seen[key] ?? -1) >= remaining) return GoodsSearchStatus.impossible;
    seen[key] = remaining;
    final children = <({GoodsPlay play, GoodsPickMove move, int priority})>[];
    final unique = <String>{};
    final cells = play.board.cells;
    for (var from = 0; from < cells.length; from++) {
      if (!play.usable(from)) continue;
      for (var index = 0; index < cells[from].length; index++) {
        for (var to = 0; to < cells.length; to++) {
          if (late()) return GoodsSearchStatus.exhausted;
          final next = play.move(from, index, to);
          if (next == null) continue;
          final move = (from: from, index: index, to: to);
          if (next.won) {
            path.add(move);
            return GoodsSearchStatus.won;
          }
          if (remaining == 1) continue;
          final childKey = _key(next, interchangeable: interchangeable);
          if ((seen[childKey] ?? -1) < remaining - 1 && unique.add(childKey)) {
            children.add((play: next, move: move, priority: _priority(next)));
          }
        }
      }
    }
    children.sort((a, b) => a.priority.compareTo(b.priority));
    for (final child in children) {
      path.add(child.move);
      final status = visit(child.play, remaining - 1);
      if (status == GoodsSearchStatus.won) return status;
      path.removeLast();
      if (status == GoodsSearchStatus.exhausted) return status;
    }
    return GoodsSearchStatus.impossible;
  }

  final status = visit(start, maxMoves);
  return (status: status, path: path, nodes: nodes);
}

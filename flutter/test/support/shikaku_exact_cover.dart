import 'package:psygames_flutter/games/puzzles/shikaku.dart';

/// An independent exact-cover probe. Each candidate covers one clue and all
/// its cells; a solution has exactly one chosen candidate for every cell.
({int count, int candidates, List<ShikakuRect> solution}) shikakuExactCover(
  ShikakuPuzzle puzzle,
) {
  final byCell = <int, List<({ShikakuRect rect, Set<int> cells})>>{};
  var candidates = 0;
  for (var top = 0; top < puzzle.height; top++) {
    for (var left = 0; left < puzzle.width; left++) {
      for (var bottom = top; bottom < puzzle.height; bottom++) {
        for (var right = left; right < puzzle.width; right++) {
          final cells = {
            for (var y = top; y <= bottom; y++)
              for (var x = left; x <= right; x++) y * puzzle.width + x,
          };
          if (cells.any(puzzle.cutouts.contains)) continue;
          final clues = cells.map((cell) => puzzle.clues[cell]).nonNulls;
          if (clues.length != 1 || clues.single != cells.length) continue;
          candidates++;
          final pick = (
            rect: ShikakuRect(left, top, right, bottom),
            cells: cells,
          );
          for (final cell in cells) {
            byCell.putIfAbsent(cell, () => []).add(pick);
          }
        }
      }
    }
  }
  var count = 0;
  var solution = <ShikakuRect>[];
  void visit(Set<int> remaining, List<ShikakuRect> path) {
    if (remaining.isEmpty) {
      count++;
      if (count == 1) solution = [...path];
      return;
    }
    List<({ShikakuRect rect, Set<int> cells})>? best;
    for (final cell in remaining) {
      final options =
          byCell[cell]
              ?.where((pick) => remaining.containsAll(pick.cells))
              .toList() ??
          [];
      if (options.isEmpty) return;
      if (best == null || options.length < best.length) best = options;
    }
    for (final pick in best!) {
      visit(remaining.difference(pick.cells), [...path, pick.rect]);
      if (count >= 2) break;
    }
  }

  visit(puzzle.cells, []);
  return (count: count, candidates: candidates, solution: solution);
}

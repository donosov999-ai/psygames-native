import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/letter_tiles.dart';

Iterable<Set<Cell>> orientations(Piece piece) sync* {
  final seen = <String>{};
  for (final mirror in [false, true]) {
    for (var turns = 0; turns < 4; turns++) {
      final cells = orient(piece, turns: turns, mirror: mirror);
      if (seen.add(
        (cells.map((c) => '${c.x},${c.y}').toList()..sort()).join(';'),
      )) {
        yield cells.toSet();
      }
    }
  }
}

// A spacer column or row containing no cell of either piece would contain
// adjacent holes. Hence the two bounding projections must meet or touch.
int maximumSieveHoles(List<Piece> pieces) {
  final first = orientations(pieces.first).toList();
  final second = pieces.length == 1
      ? [<Cell>{}]
      : orientations(pieces[1]).toList();
  var best = -1;
  for (final a in first) {
    for (final b in second) {
      for (var dx = -5; dx <= 5; dx++) {
        for (var dy = -5; dy <= 5; dy++) {
          final translated = b.map((c) => c + Cell(dx, dy)).toSet();
          if (translated.intersection(a).isNotEmpty) continue;
          final filled = {...a, ...translated};
          final left = filled.map((c) => c.x).reduce(min);
          final right = filled.map((c) => c.x).reduce(max);
          final top = filled.map((c) => c.y).reduce(min);
          final bottom = filled.map((c) => c.y).reduce(max);
          final holes = [
            for (var x = left; x <= right; x++)
              for (var y = top; y <= bottom; y++)
                if (!filled.contains(Cell(x, y))) Cell(x, y),
          ];
          final touching = holes.indexed.any(
            (entry) => holes
                .skip(entry.$1 + 1)
                .any(
                  (other) =>
                      (entry.$2.x - other.x).abs() <= 1 &&
                      (entry.$2.y - other.y).abs() <= 1,
                ),
          );
          if (!touching) best = max(best, holes.length);
        }
      }
    }
  }
  return best;
}

int maximumPentisRows(PlacementPuzzle puzzle) {
  var states = [PlacementBoard(puzzle)];
  var best = 0;
  for (var piece = 0; piece < puzzle.pieces.length; piece++) {
    final next = <int, PlacementBoard>{};
    for (final board in states) {
      for (var x = 0; x < puzzle.width; x++) {
        for (var turn = 0; turn < 4; turn++) {
          for (final mirror in [false, true]) {
            final after = board.place(
              piece,
              Cell(x, 0),
              turns: turn,
              mirror: mirror,
            );
            if (after == null) continue;
            final mask = after.occupied.fold<int>(
              0,
              (value, cell) => value | (1 << (cell.y * puzzle.width + cell.x)),
            );
            next[mask] = after;
            best = max(best, after.score);
          }
        }
      }
    }
    states = next.values.toList();
  }
  return best;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PentominoLetterTiles.load);
  test(
    '009: no terminal packing exists with fewer pieces on any of ten boards',
    () {
      for (final level in placementCourse[PlacementGoal.maximal]!) {
        final puzzle = level.puzzle;
        final seen = <String>{};
        void verify(PlacementBoard board) {
          if (board.placed.length >= puzzle.target) return;
          final signature = board.placed.entries.map((e) {
            final cells = e.value.map((c) => '${c.x},${c.y}').toList()..sort();
            return '${e.key}:${cells.join(';')}';
          }).toList()..sort();
          if (!seen.add(signature.join('/'))) return;
          var found = false;
          for (var piece = 0; piece < puzzle.pieces.length; piece++) {
            if (board.placed.containsKey(piece)) continue;
            for (final shape in orientations(puzzle.pieces[piece])) {
              for (final origin in puzzle.cells) {
                final candidate = shape.map((cell) => origin + cell).toSet();
                if (!candidate.every(puzzle.contains) ||
                    candidate.any(board.occupied.contains)) {
                  continue;
                }
                found = true;
                verify(
                  PlacementBoard(puzzle, {...board.placed, piece: candidate}),
                );
              }
            }
          }
          expect(found, isTrue, reason: 'found a better terminal packing');
        }

        verify(PlacementBoard(puzzle));
      }
    },
  );

  test(
    '032: each target maximizes holes across rectangles and forbids touching',
    () {
      final levels = placementCourse[PlacementGoal.sieve]!;
      for (final (index, level) in levels.indexed) {
        expect(
          maximumSieveHoles(level.puzzle.pieces),
          level.puzzle.target,
          reason: 'sieve level ${index + 1}',
        );
      }

      final puzzle = levels[1].puzzle;
      final first = PlacementBoard(puzzle).place(0, const Cell(0, 0))!;
      final touching = first.place(1, const Cell(4, 0))!;
      expect(touching.allPlaced, isTrue);
      expect(touching.sieveHoles.length, greaterThan(touching.score));
      expect(touching.solved, isFalse);
    },
  );

  test('114: all ten targets are exact for alternating Y/X vertical drops', () {
    for (final (index, level) in placementCourse[PlacementGoal.drop]!.indexed) {
      expect(
        maximumPentisRows(level.puzzle),
        level.puzzle.target,
        reason: 'Pentis level ${index + 1}',
      );
    }
  });

  test(
    '127: one homograph scores once, two score twice, and extras never score',
    () {
      expect(PlacementBoard.coveredLetterScore(['A']), 1);
      expect(PlacementBoard.coveredLetterScore(['A', 'А']), 2);
      expect(PlacementBoard.coveredLetterScore(['A', 'A', 'А']), 2);
      expect(PlacementBoard.coveredLetterScore(['K', 'К', 'Ж', 'Ж', 'G']), 4);
      for (final level in placementCourse[PlacementGoal.letters]!) {
        final maxCovered = level.puzzle.pieces.fold(
          0,
          (n, piece) => n + piece.length,
        );
        expect(level.puzzle.target, maxCovered);
      }
    },
  );

  test(
    '040: disconnected pentominoes fail even when all projections match',
    () {
      const bar = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0), Cell(4, 0)];
      const puzzle = PlacementPuzzle(
        5,
        3,
        [bar, bar],
        PlacementGoal.snake,
        endpoints: [Cell(0, 0), Cell(4, 2)],
        rowTargets: [5, 0, 5],
        columnTargets: [2, 2, 2, 2, 2],
      );
      final board = PlacementBoard(puzzle)
          .place(0, const Cell(0, 0))!
          .place(1, const Cell(0, 2))!;
      expect(board.projections.rows, puzzle.rowTargets);
      expect(board.projections.columns, puzzle.columnTargets);
      expect(board.solved, isFalse);
    },
  );

  test('129 rejects touching along a corner and reflected silhouettes', () {
    const letter = [Cell(0, 0)];
    const puzzle = PlacementPuzzle(
      3,
      3,
      [letter, letter],
      PlacementGoal.diogen,
      rowTargets: [1, 0, 1],
      columnTargets: [1, 0, 1],
    );
    final first = PlacementBoard(puzzle).place(0, const Cell(0, 0))!;
    expect(first.place(1, const Cell(1, 1)), isNull);
    expect(first.place(1, const Cell(2, 2), mirror: true), isNull);
    expect(first.place(1, const Cell(2, 2))!.solved, isTrue);
  });

  test('123: matching rows, columns and rising diagonals is insufficient', () {
    final puzzle = placementLessons[PlacementGoal.sums]!;
    final invalid = PlacementPuzzle(
      puzzle.width,
      puzzle.height,
      puzzle.pieces,
      puzzle.goal,
      rowTargets: puzzle.rowTargets,
      columnTargets: puzzle.columnTargets,
      diagonalTargets: puzzle.diagonalTargets,
      antiDiagonalTargets: [...puzzle.antiDiagonalTargets]..[2] += 1,
      weights: puzzle.weights,
    );
    final solution = PlacementBoard(puzzle).place(0, const Cell(1, 0))!;
    final wrongDiagonal = PlacementBoard(invalid).place(0, const Cell(1, 0))!;
    expect(solution.solved, isTrue);
    expect(wrongDiagonal.solved, isFalse);
  });

  test('128: every optimal rectangle reaches the area lower bound', () {
    for (final level in placementCourse[PlacementGoal.packing]!) {
      final minimumArea = level.puzzle.pieces.fold(
        0,
        (n, piece) => n + piece.length,
      );
      expect(level.puzzle.target, minimumArea);
    }
  });
}

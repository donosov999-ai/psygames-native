import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/games/spatial_prime_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_pyramid/screen.dart';
import 'package:psygames_flutter/games/spatial_cuboid_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/games/spatial_rings/screen.dart';
import 'package:psygames_flutter/games/spatial_symmetry/screen.dart';
import 'package:psygames_flutter/games/spatial_vanes/screen.dart';
import 'package:psygames_flutter/games/spatial_pinball/screen.dart';

void main() {
  test(
    '118 the three non-touching paths count square faces across all seams',
    () {
      const solutions = <Set<int>>[
        {27, 26, 15, 8, 9, 1, 20, 21, 17},
        {16, 17, 21, 7, 6, 10, 37, 34, 23},
        {14, 19, 18, 17, 29, 36, 37, 35, 6, 7, 8, 9},
        {30, 15, 19, 18, 0, 4, 5, 6, 12, 16, 20, 24},
        {32, 33, 28, 29, 4, 19, 18, 17, 13, 12, 7, 6},
        {40, 39, 38, 35, 19, 2, 1, 0, 12, 16, 31, 30, 29, 25, 24},
        {30, 31, 32, 27, 22, 42, 40, 39, 37, 19, 10, 11, 12, 2, 7},
        {42, 45, 44, 43, 46, 29, 10, 5, 6, 1, 2, 3, 27, 26, 25, 30, 35, 36},
        {
          7,
          8,
          14,
          15,
          16,
          10,
          11,
          41,
          35,
          54,
          55,
          58,
          59,
          62,
          37,
          38,
          39,
          33,
          27,
          21,
          20,
        },
        {
          45,
          46,
          52,
          53,
          69,
          70,
          71,
          68,
          33,
          32,
          31,
          30,
          36,
          42,
          48,
          49,
          35,
          29,
          23,
          22,
          4,
          3,
          2,
          20,
        },
      ];
      for (final (i, board) in cuboidSnakeBoards.indexed) {
        final marked = solutions[i];
        expect(cuboidSnakesSolved(board, marked), isTrue, reason: 'board $i');
        expect(
          cuboidSnakesSolved(board, {...marked}..remove(marked.first)),
          isFalse,
        );
        final badX = [...board.x];
        badX[0]++;
        expect(
          cuboidSnakesSolved((
            w: board.w,
            h: board.h,
            d: board.d,
            length: board.length,
            x: badX,
            y: board.y,
            z: board.z,
          ), marked),
          isFalse,
        );
      }
    },
  );

  test(
    '024 distinct prime chains fill the field and match first visible snakes',
    () {
      const witnesses = [
        [5, 5, 5, 5, 3, 5, 2, 2, 3, 3],
        [2, 3, 3, 3, 5, 2, 5, 5, 5, 5],
        [2, 2, 5, 5, 3, 5, 5, 5, 3, 3],
        [7, 7, 7, 7, 7, 7, 7, 5, 5, 5, 5, 5],
        [5, 5, 5, 5, 5, 7, 7, 7, 7, 7, 7, 7],
        [
          5,
          5,
          13,
          13,
          13,
          13,
          5,
          13,
          2,
          13,
          13,
          5,
          5,
          2,
          13,
          13,
          13,
          13,
          13,
          13,
        ],
        [
          2,
          2,
          13,
          13,
          13,
          13,
          13,
          13,
          5,
          13,
          5,
          5,
          5,
          5,
          13,
          13,
          13,
          13,
          13,
          13,
        ],
        [
          13,
          13,
          13,
          13,
          13,
          13,
          5,
          5,
          5,
          13,
          13,
          5,
          2,
          5,
          13,
          13,
          13,
          2,
          13,
          13,
        ],
        [13, 13, 13, 13, 13, 13, 13, 2, 2, 3, 3, 3, 13, 13, 13, 13, 13, 13],
        [13, 13, 13, 13, 13, 13, 13, 3, 3, 2, 2, 13, 13, 13, 3, 13, 13, 13],
      ];
      for (final (i, board) in primeSnakeBoards.indexed) {
        final cells = witnesses[i];
        expect(primeSnakesSolved(board, cells), isTrue, reason: 'board $i');
        expect(primeSnakesSolved(board, [4, ...cells.skip(1)]), isFalse);
        final wrongEdge = [...board.clues];
        wrongEdge[0]++;
        expect(
          primeSnakesSolved((
            width: board.width,
            height: board.height,
            clues: wrongEdge,
          ), cells),
          isFalse,
        );
      }
    },
  );

  test(
    '089 a wrong turn and an incorrect digit are rejected independently',
    () {
      const routes = [
        [0, 3, 4, 5, 2, 1],
        [0, 1, 2, 5, 4, 3],
        [8, 4, 0, 1, 2, 3, 7, 11, 10, 6, 5, 9],
        [4, 0, 1, 2, 3, 7, 11, 10, 6, 5, 9, 8],
        [7, 3, 2, 6, 5, 1, 0, 4, 8, 9, 10, 11],
        [11, 15, 14, 13, 12, 8, 4, 0, 1, 2, 3, 7, 6, 5, 9, 10],
        [0, 1, 5, 9, 10, 6, 2, 3, 7, 11, 15, 14, 13, 12, 8, 4],
        [12, 8, 4, 0, 1, 5, 6, 2, 3, 7, 11, 15, 14, 10, 9, 13],
        [6, 1, 0, 5, 10, 15, 16, 11, 12, 17, 18, 19, 14, 13, 8, 9, 4, 3, 2, 7],
        [9, 14, 19, 18, 13, 8, 7, 12, 17, 16, 15, 10, 11, 6, 5, 0, 1, 2, 3, 4],
      ];
      const digits = [
        [1, 0, 2, 2, 0, 1],
        [1, 1, 1, 1, 0, 2],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [2, 2, 0, 2, 1, 1, 1, 1, 2, 1, 2, 2],
        [2, 1, 2, 2, 3, 1, 2, 0, 2, 2, 1, 2],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        [3, 0, 1, 3, 3, 1, 1, 1, 1, 1, 3, 2, 1, 2, 0, 2, 2, 1, 3, 3],
      ];
      for (final (i, board) in arrowLoopBoards.indexed) {
        expect(
          arrowLoopSolved(board, routes[i], digits[i]),
          isTrue,
          reason: 'board $i',
        );
        expect(
          arrowLoopSolved(board, routes[i].reversed.toList(), digits[i]),
          isFalse,
        );
        final wrong = [...digits[i]];
        wrong[0]++;
        expect(arrowLoopSolved(board, routes[i], wrong), isFalse);
      }
    },
  );

  test(
    '107 rods are constrained in 3D and adjacent-pair degree sums must match',
    () {
      const witnesses = <Set<Rod>>[
        {(0, 1), (0, 3), (0, 2), (2, 3), (1, 2)},
        {(1, 3), (1, 2), (0, 2), (0, 1), (0, 3)},
        {
          (2, 4),
          (1, 2),
          (1, 4),
          (3, 4),
          (0, 1),
          (3, 6),
          (0, 5),
          (5, 6),
          (4, 5),
          (0, 3),
          (1, 3),
          (2, 5),
          (3, 5),
        },
        {
          (1, 4),
          (5, 6),
          (0, 4),
          (2, 3),
          (2, 5),
          (1, 2),
          (3, 5),
          (3, 6),
          (2, 4),
          (4, 6),
          (0, 2),
          (4, 5),
        },
        {
          (1, 4),
          (3, 6),
          (1, 5),
          (4, 6),
          (2, 3),
          (3, 5),
          (0, 2),
          (4, 5),
          (5, 6),
          (3, 4),
          (0, 4),
          (2, 5),
        },
        {
          (1, 3),
          (0, 1),
          (5, 7),
          (4, 7),
          (6, 9),
          (7, 8),
          (8, 9),
          (2, 5),
          (3, 5),
          (4, 6),
          (3, 6),
          (5, 8),
          (2, 3),
          (1, 2),
          (6, 8),
          (4, 5),
          (1, 5),
          (3, 4),
          (5, 6),
          (0, 2),
          (6, 7),
        },
        {
          (2, 4),
          (5, 8),
          (2, 3),
          (5, 7),
          (3, 6),
          (7, 9),
          (8, 9),
          (3, 7),
          (6, 8),
          (2, 5),
          (1, 3),
          (7, 8),
          (4, 5),
          (1, 2),
          (3, 8),
          (3, 5),
          (0, 2),
          (4, 7),
          (6, 7),
        },
        {
          (1, 5),
          (3, 6),
          (6, 9),
          (1, 4),
          (8, 9),
          (3, 5),
          (4, 5),
          (2, 5),
          (0, 2),
          (5, 7),
          (6, 8),
          (3, 7),
          (1, 2),
          (0, 4),
          (2, 3),
          (3, 8),
          (6, 7),
          (4, 7),
          (3, 4),
        },
        {
          (3, 5),
          (2, 4),
          (7, 8),
          (2, 3),
          (7, 9),
          (8, 9),
          (4, 7),
          (0, 3),
          (3, 7),
          (6, 8),
          (4, 5),
          (3, 8),
          (3, 4),
          (5, 7),
          (1, 2),
          (3, 6),
          (0, 2),
          (6, 9),
          (1, 3),
        },
        {
          (6, 7),
          (1, 3),
          (5, 8),
          (0, 2),
          (3, 4),
          (4, 6),
          (5, 6),
          (4, 7),
          (2, 3),
          (5, 7),
          (6, 8),
          (7, 8),
          (2, 4),
          (6, 9),
          (4, 5),
          (8, 9),
          (3, 6),
          (1, 2),
          (3, 5),
          (0, 1),
        },
      ];
      for (final (i, board) in pyramidBoards.indexed) {
        expect(pyramidSolved(board, witnesses[i]), isTrue, reason: 'board $i');
        expect(
          pyramidSolved(board, {...witnesses[i]}..remove(witnesses[i].first)),
          isFalse,
        );
      }
      expect(rodsCross((-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0)), isTrue);
      expect(rodsCross((-1, 0, 0), (1, 0, 0), (0, -1, 1), (0, 1, 1)), isFalse);
    },
  );

  test('045 every line has one section of the specified length', () {
    const paths = [
      [0, 1, 2, 3, 8, 9, 14, 19, 24, 23, 22, 17, 16, 11, 10, 5],
      [0, 1, 2, 7, 8, 13, 14, 19, 24, 23, 22, 21, 16, 15, 10, 5],
      [1, 2, 3, 4, 9, 14, 13, 18, 17, 22, 21, 20, 15, 10, 5, 6],
      [2, 3, 4, 9, 14, 19, 18, 23, 22, 21, 20, 15, 10, 11, 6, 7],
      [
        0,
        1,
        2,
        3,
        4,
        10,
        11,
        17,
        23,
        29,
        35,
        34,
        33,
        27,
        26,
        20,
        19,
        13,
        12,
        6,
      ],
      [
        0,
        1,
        2,
        3,
        9,
        10,
        11,
        17,
        23,
        22,
        28,
        34,
        33,
        32,
        26,
        25,
        19,
        13,
        12,
        6,
      ],
      [
        0,
        1,
        2,
        3,
        9,
        10,
        11,
        17,
        23,
        29,
        28,
        34,
        33,
        32,
        26,
        20,
        19,
        13,
        12,
        6,
      ],
      [
        0,
        1,
        2,
        3,
        9,
        10,
        16,
        17,
        23,
        29,
        35,
        34,
        33,
        32,
        26,
        25,
        19,
        18,
        12,
        6,
      ],
      [
        0,
        1,
        2,
        3,
        9,
        10,
        16,
        22,
        23,
        29,
        35,
        34,
        33,
        32,
        26,
        25,
        19,
        13,
        12,
        6,
      ],
      [
        0,
        1,
        2,
        8,
        9,
        10,
        16,
        17,
        23,
        29,
        28,
        27,
        33,
        32,
        31,
        25,
        19,
        18,
        12,
        6,
      ],
    ];
    for (final (i, board) in sectionSnakeBoards.indexed) {
      expect(
        solvedLoopEditor(LoopEditorMode.sections, board, paths[i]),
        isTrue,
        reason: 'board $i',
      );
      expect(
        solvedLoopEditor(
          LoopEditorMode.sections,
          board,
          paths[i].skip(1).toList(),
        ),
        isFalse,
      );
    }
    expect(nontrivialSections([true, true, false, true, false, true, true]), [
      2,
      2,
    ]);
  });

  test('033 matching lengths and joints are insufficient without geometric symmetry', () {
    const paths = [
      [0, 1, 17, 20, 55, 87, 86, 70, 67, 32],
      [0, 1, 19, 23, 62, 89, 88, 70, 66, 27],
      [0, 1, 28, 32, 71, 89, 88, 61, 57, 18],
      [0, 2, 11, 14, 53, 89, 87, 78, 75, 36],
      [0, 2, 12, 16, 59, 89, 87, 77, 73, 30],
      [0, 2, 32, 36, 79, 89, 87, 57, 53, 10],
      [0, 3, 12, 14, 53, 89, 86, 77, 75, 36],
      [0, 3, 14, 18, 65, 87, 84, 73, 69, 22],
      [0, 3, 19, 20, 55, 87, 84, 68, 67, 32],
      [0, 3, 25, 29, 76, 87, 84, 62, 58, 11],
    ];
    for (final (i, board) in symmetryBoards.indexed) {
      expect(
        symmetricLineSolved(board, [...paths[i], paths[i].first]),
        isTrue,
        reason: 'board $i',
      );
      expect(symmetricLineSolved(board, paths[i].skip(1).toList()), isFalse);
    }
    final board = symmetryBoards.first;
    expect(
      symmetricLineSolved((
        width: board.width,
        height: board.height,
        joints: {...board.joints, board.width + 1},
      ), paths.first),
      isFalse,
    );
  });

  test('042 exact stride and unique stops reach the independent optimum on every board', () {
    for (final rings in ringBoards) {
      final graph = RingGraph(rings);
      final points = graph.neighbors.keys.toList();
      var maximum = 0;
      for (var stride = 1; stride <= graph.stepLimit; stride++) {
        final edges = [
          for (final a in points)
            [
              for (final (j, b) in points.indexed)
                if (a != b && graph.walk(a, b, stride) != null) j,
            ],
        ];
        final visited = <(int, int)>{};
        void search(int p, int mask, int count) {
          if (!visited.add((p, mask))) return;
          if (count > maximum) maximum = count;
          for (final q in edges[p]) {
            if (mask & (1 << q) == 0) search(q, mask | (1 << q), count + 1);
          }
        }

        for (var i = 0; i < points.length; i++) {
          search(i, 1 << i, 1);
        }
      }
      expect(maximum, graph.maxStops);
      expect(graph.validStops([points.first, points.first], 2), isFalse);
      expect(
        graph.validStops([
          points.first,
          graph.neighbors[points.first]!.first,
        ], 2),
        isFalse,
      );
    }
  });

  test('020 exact maximum over every launch column and all three-reflector placements', () {
    const columns = [2, 0, 0, 4, 2, 3, 1, 0, 2, 2];
    const winners = <Map<int, int>>[
      {2: 2, 5: 2, 7: 2},
      {4: 1, 5: 2, 9: 1},
      {3: 2, 4: 1, 7: 1},
      {1: 1, 10: 2, 11: 1},
      {7: 2, 11: 2, 13: 2},
      {2: 1, 5: 1, 10: 2},
      {7: 2, 12: 2, 14: 2},
      {2: 1, 10: 1, 12: 1},
      {9: 2, 10: 2, 14: 1},
      {2: 2, 10: 2, 11: 1},
    ];
    for (final (i, board) in pinballBoards.indexed) {
      final open = [
        for (final (cell, value) in board.points.indexed)
          if (value == 0 && !board.fixed.containsKey(cell)) cell,
      ];
      var best = 0;
      var slower = false;
      for (var a = 0; a < open.length; a++) {
        for (var b = a + 1; b < open.length; b++) {
          for (var c = b + 1; c < open.length; c++) {
            for (var bits = 0; bits < 8; bits++) {
              final mirrors = {
                open[a]: 1 + (bits & 1),
                open[b]: 1 + ((bits >> 1) & 1),
                open[c]: 1 + (bits >> 2),
              };
              for (var column = 0; column < board.width; column++) {
                final score = tracePinball(board, mirrors, column).score;
                if (score == null) continue;
                if (score > best) best = score;
                if (score < board.target) slower = true;
              }
            }
          }
        }
      }
      expect(best, board.target);
      expect(slower, isTrue);
      expect(tracePinball(board, winners[i], columns[i]).score, board.target);
      expect(tracePinball(board, const {}, columns[i]).score, isNull);
    }
  });

  test(
    '025 directional votes and tie clues agree with authored fan placements',
    () {
      const witnesses = [
        [3, 3, 4, 6, 7, 6, 1, 7, 7, 3, 2, 2],
        [3, 5, 4, 5, 7, 6, 1, 7, 7, 3, 2, 1],
        [3, 5, 4, 6, 7, 7, 0, 1, 0, 3, 2, 1],
        [4, 4, 4, 6, 6, 6, 1, 0, 0, 2, 1, 1],
        [3, 3, 5, 6, 5, 7, 1, 1, 7, 3, 2, 2],
        [3, 5, 4, 5, 6, 5, 7, 0, 7, 1, 0, 2, 3, 2],
        [4, 3, 3, 5, 5, 5, 6, 1, 7, 1, 7, 2, 3, 2],
        [3, 5, 3, 5, 5, 6, 6, 0, 0, 7, 0, 3, 1, 2],
        [3, 4, 3, 5, 5, 6, 6, 0, 0, 0, 0, 2, 3, 2],
        [4, 4, 4, 5, 5, 7, 6, 0, 1, 0, 7, 2, 1, 2],
      ];
      for (final (i, board) in vaneBoards.indexed) {
        expect(vaneReadings(board, witnesses[i]), board.clues);
        expect(vaneReadings(board, [0, ...witnesses[i].skip(1)]), isEmpty);
        final choices = fanDirections(board, vaneFans(board).first);
        final changed = choices.firstWhere((d) => d != witnesses[i].first);
        expect(
          vaneReadings(board, [changed, ...witnesses[i].skip(1)]),
          isNot(board.clues),
        );
      }
    },
  );
}

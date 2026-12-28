import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/block_puzzles/challenges.dart';

void main() {
  test(
    'new Classic hands include a line, a bent piece and a filled rectangle',
    () {
      const mode = BlockMode.classic;
      final all = <int>{};
      for (var seed = 1; seed <= 100; seed++) {
        final board = BlockBoard.endless(mode, seed);
        final shapes = board.tray.map((id) => blockShapes[id!]).toList();
        expect(board.occupied, isEmpty);
        expect(board.variedClassic, isTrue);
        expect(
          shapes[0].map((p) => p.x).toSet().length == 1 ||
              shapes[0].map((p) => p.y).toSet().length == 1,
          isTrue,
        );
        expect(
          shapes[1].length,
          lessThan(
            shapes[1].map((p) => p.x).toSet().length *
                shapes[1].map((p) => p.y).toSet().length,
          ),
        );
        all.addAll(board.tray.whereType<int>());
      }
      expect(all.any((id) => blockShapes[id].length == 9), isTrue);
      expect(all.length, greaterThan(12));
    },
  );

  test(
    'Classic colors survive save and refill and follow disappearing cells',
    () {
      const mode = BlockMode.classic;
      final board = BlockBoard(
        mode: mode,
        occupied: {for (var x = 0; x < 7; x++) Point(x, 0)},
        painted: {for (var x = 0; x < 7; x++) Point(x, 0): 1},
        tray: [0, 0, 0],
        seed: 7,
      );
      final first = board.play(1, const Point(0, 1))!;
      final firstColor = board.colorForSlot(1);
      final afterClear = first.play(0, const Point(7, 0))!;
      expect(afterClear.painted, {const Point(0, 1): firstColor});
      final refilled = afterClear.play(2, const Point(1, 1))!;
      expect(refilled.painted, {
        const Point(0, 1): firstColor,
        const Point(1, 1): board.colorForSlot(2),
      });
      final json = jsonDecode(jsonEncode(refilled.toJson()));
      final saved = BlockBoard.restore(mode, json)!;
      expect(saved.painted, refilled.painted);
      expect(saved.tray, refilled.tray);
      expect(saved.variedClassic, isFalse);
      final older = BlockBoard.restore(mode, json..remove('painted'))!;
      expect(older.occupied, saved.occupied);
      expect(older.painted, isEmpty);
    },
  );

  for (final (index, challenge) in blockChallenges.indexed) {
    test('challenge ${index + 1} has a legal witness within its limit', () {
      var board = challenge.start();
      for (final move in challenge.solution) {
        expect(challenge.won(board), isFalse);
        final next = challenge.play(board, move.slot, move.anchor);
        expect(next, isNotNull, reason: 'move ${board.moves + 1} $move');
        board = next!;
      }
      expect(challenge.won(board), isTrue);
      expect(board.moves, lessThanOrEqualTo(challenge.limit));
    });
  }

  test(
    'same move clears a row, column, and zone without double-counting cells',
    () {
      const missing = Point(1, 1);
      final filled = {
        for (var i = 0; i < 9; i++) ...{
          Point(i, 1),
          Point(1, i),
          Point(i % 3, i ~/ 3),
        },
      }..remove(missing);
      final board = BlockBoard(
        mode: BlockMode.squares,
        occupied: filled,
        seed: 7,
        tray: [0, 2, 3],
        series: 2,
      );
      expect(board.footprint(1, const Point(8, 8)), isNull);
      expect(board.play(0, const Point(0, 0)), isNull);
      final clear = board.clearing({missing});
      expect(clear.groups, 3);
      expect(clear.cells, hasLength(21));
      final next = board.play(0, missing)!;
      expect(next.score, 79);
      expect(next.series, 3);
      expect(next.occupied, isEmpty);
      expect(next.tray, [null, 2, 3]);
      expect(next.play(1, const Point(0, 0))!.series, 0);
    },
  );

  test('a round ends only if every remaining piece is blocked', () {
    final occupied = {
      for (var y = 0; y < 8; y++)
        for (var x = 0; x < 8; x++)
          if (x != 0 || y != 0) Point(x, y),
    };
    expect(
      BlockBoard(
        mode: BlockMode.classic,
        occupied: occupied,
        seed: 0,
        tray: [1, 0, 5],
      ).hasMove,
      isTrue,
    );
    expect(
      BlockBoard(
        mode: BlockMode.classic,
        occupied: occupied,
        seed: 0,
        tray: [1, null, 5],
      ).hasMove,
      isFalse,
    );
  });

  test(
    'only the last spent piece deals a deterministic new tray after restore',
    () {
      final board = BlockBoard(
        mode: BlockMode.classic,
        occupied: {},
        seed: 9835,
        tray: [0, 0, 0],
      );
      final partial = board
          .play(1, const Point(1, 1))!
          .play(0, const Point(2, 1))!;
      expect(partial.seed, board.seed);
      expect(partial.tray, [null, null, 0]);
      final stored = jsonDecode(jsonEncode(partial.toJson()));
      final restored = BlockBoard.restore(BlockMode.classic, stored)!;
      expect(BlockBoard.restore(BlockMode.squares, stored), isNull);
      final next = partial.play(2, const Point(3, 1))!;
      expect(next.tray.every((piece) => piece != null), isTrue);
      expect(next.seed, isNot(board.seed));
      expect(restored.play(2, const Point(3, 1))!.toJson(), next.toJson());
    },
  );
}

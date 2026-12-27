import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/grid_puzzles.dart';
import 'package:psygames_flutter/games/puzzles/gardens.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ten tent boards admit exactly one set of non-touching tents', () {
    expect(tentCourse.first, same(tentPairs));
    expect(tentCourse, hasLength(10));
    for (final (index, puzzle) in tentCourse.indexed) {
      final solutions = _tents(puzzle);
      expect(solutions, hasLength(1), reason: 'level ${index + 1}');
      final accepted = solutions.single;
      expect(puzzle.won(accepted), isTrue);
      final tent = accepted.indexOf(1);
      expect(puzzle.won([...accepted]..[tent] = 0), isFalse);
    }
  });

  test('ten magnet boards have one layout and polarity assignment', () {
    expect(magnetCourse.first, same(stripMagnets));
    expect(magnetCourse, hasLength(10));
    for (final (index, puzzle) in magnetCourse.indexed) {
      final solutions = _magnets(puzzle);
      expect(solutions, hasLength(1), reason: 'level ${index + 1}');
      final (poles, mates) = solutions.single;
      expect(puzzle.won(poles, mates), isTrue);
      expect(puzzle.won(poles, [...mates]..[0] = -1), isFalse);
      expect(puzzle.won([...poles]..[puzzle.givenNeutral] = 1, mates), isFalse);
    }
  });

  test('ten Gardens have an exact square cover and reject the wrong shape', () {
    expect(gardensCourse.first, same(gardensBoard));
    expect(gardensCourse, hasLength(10));
    for (final (index, puzzle) in gardensCourse.indexed) {
      final solutions = _squares(puzzle);
      expect(solutions, hasLength(1), reason: 'level ${index + 1}');
      final solution = solutions.single;
      final snapshot = _snapshot(puzzle, solution);
      expect(puzzle.matchesSnapshot(snapshot), isTrue);
      expect(puzzle.acceptsFinished(snapshot), isTrue);
      final square = solution.firstWhere((part) => part.side > 1);
      final falseBoundary = (x: square.x, y: square.y, side: 1, mask: 0);
      expect(
        puzzle.acceptsFinished(_snapshot(puzzle, [...solution, falseBoundary])),
        isFalse,
      );
    }
    expect(gardensCourse[1].matchesSnapshot(gardensBoard.snapshot), isFalse);
  });
  final library = 'build/tatham/${TathamEngine.libraryName}';
  testWidgets(
    'Gardens restore a cut on levels 1, 5 and 10 and accept a real drag',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'free',
      });
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final resume = ResumeStore(state, 'puzzles_native_$gardensGameId', 1);
      await t.runAsync(() async {
        await L.load('ru');
        await PuzzleModes.load();
      });
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() {
        LevelResult.effects = effects;
        GamePreset.clear();
        LevelLadder.newScreen();
        t.view.reset();
      });
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      for (final level in [1, 5, 10]) {
        final model = gardensCourse[level - 1];
        final boundaries = _squares(model).single;
        final square = boundaries.firstWhere(
          (c) => c.side > 1 && c.side < model.size,
        );
        final edgeX = square.x > 0 ? square.x : square.x + square.side;
        final draft = _snapshot(
          model,
          boundaries,
          extra: 'V$edgeX,${square.y}',
        );
        expect(model.acceptsFinished(draft), isFalse);
        await store.writeInt('$gardensGameId.level', level);
        await store.writeInt('$gardensGameId.best', level);
        await store.writeStars(gardensGameId, {});
        await resume.save({
          'scope': 'level:$level',
          'snapshot': draft,
          'elapsedMs': 100,
        });
        GamePreset.set({'auto': '1'});
        LevelLadder.newScreen();
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: PuzzlesScreen(
              state: state,
              mode: 'Rectangles',
              gardens: gardensBoard,
              libraryPath: library,
            ),
          ),
        );
        final field = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PuzzlePainter,
        );
        for (var tick = 0; tick < 25; tick++) {
          await t.pump(const Duration(milliseconds: 60));
          if (field.evaluate().isNotEmpty) break;
        }
        expect(field, findsOneWidget);
        expect(find.byKey(const Key('diogen-check')), findsNothing);
        expect(resume.peek()?['snapshot'], draft);
        expect(await store.readStars(gardensGameId), isEmpty);
        final painter = t.widget<CustomPaint>(field).painter! as PuzzlePainter;
        final frame = painter.frame.ops.whereType<OpRect>().firstWhere(
          (r) => r.x > 0 && r.y > 0 && r.w == r.h && r.w > model.size * 10,
        );
        final unit = (frame.w - 3) / model.size;
        final viewport = PuzzleViewport.fit(
          t.getSize(field),
          painter.engineSize,
          painter.viewport,
        );
        Offset point(int x, int y) =>
            t.getTopLeft(field) +
            viewport.origin +
            Offset(
                  frame.x + 1 + (x + .5) * unit,
                  frame.y + 1 + (y + .5) * unit,
                ) *
                viewport.scale;
        final start = point(square.x, square.y);
        final end = point(
          square.x + square.side - 1,
          square.y + square.side - 1,
        );
        await t.dragFrom(start, end - start);
        for (var tick = 0; tick < 30; tick++) {
          await t.pump(const Duration(milliseconds: 60));
          if ((await store.readStars(gardensGameId))[level] != null) break;
        }
        expect((await store.readStars(gardensGameId))[level], isPositive);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      }
    },
    skip: !File(library).existsSync(),
  );
}

List<List<int>> _tents(TentPuzzle puzzle) {
  final n = puzzle.n;
  final options = [
    for (final tree in puzzle.trees)
      [
        for (final a in adjacent(tree, n, diagonal: true))
          for (final b in adjacent(tree, n, diagonal: true))
            if (a < b &&
                !puzzle.trees.contains(a) &&
                !puzzle.trees.contains(b) &&
                !adjacent(a, n, diagonal: true).contains(b))
              (a, b),
      ],
  ]..sort((a, b) => a.length.compareTo(b.length));
  final accepted = <String, List<int>>{};
  final board = List.filled(n * n, 0);
  void visit(int tree) {
    if (accepted.length >= 2) return;
    if (tree == options.length) {
      if (puzzle.won(board)) accepted[board.join()] = [...board];
      return;
    }
    for (final (a, b) in options[tree]) {
      bool allowed(int i) =>
          board[i] == 0 &&
          adjacent(i, n, diagonal: true).every((j) => board[j] == 0);
      if (!allowed(a) || !allowed(b)) continue;
      board[a] = board[b] = 1;
      final counts = axisCounts(board, n, 1);
      if (List.generate(
        n,
        (i) =>
            counts.rows[i] <= puzzle.clues.rows[i] &&
            counts.cols[i] <= puzzle.clues.cols[i],
      ).every((fits) => fits)) {
        visit(tree + 1);
      }
      board[a] = board[b] = 0;
    }
  }

  visit(0);
  return accepted.values.toList();
}

List<(List<int>, List<int>)> _magnets(MagnetPuzzle puzzle) {
  final n = puzzle.n;
  final count = n * n;
  final answer = <(List<int>, List<int>)>[];
  final poles = List.filled(count, -1), mates = List.filled(count, -1);
  final free = List.filled(2 * n, n);
  final left = [
    const <int>[],
    [...puzzle.plus.rows, ...puzzle.plus.cols],
    [...puzzle.minus.rows, ...puzzle.minus.cols],
  ];
  Iterable<int> lines(int cell) => [cell ~/ n, n + cell % n];
  bool canUse(int cell, int pole) =>
      pole == 0 ||
      (cell != puzzle.givenNeutral &&
          !adjacent(cell, n).any((other) => poles[other] == pole));
  void visit() {
    if (answer.length >= 2) return;
    final a = poles.indexOf(-1);
    if (a < 0) {
      if (puzzle.won(poles, mates)) answer.add(([...poles], [...mates]));
      return;
    }
    for (final b in adjacent(
      a,
      n,
    ).where((b) => poles[b] == -1 && puzzle.canPair(a, b))) {
      final changed = [...lines(a), ...lines(b)];
      for (final i in changed) {
        free[i]--;
      }
      for (final (x, y) in const [(0, 0), (1, 2), (2, 1)]) {
        if (!canUse(a, x) || !canUse(b, y)) continue;
        for (final (cell, pole) in [(a, x), (b, y)]) {
          if (pole == 0) continue;
          for (final i in lines(cell)) {
            left[pole][i]--;
          }
        }
        if ([1, 2].every(
          (pole) => changed.every(
            (i) => left[pole][i] >= 0 && left[pole][i] <= free[i],
          ),
        )) {
          poles[a] = x;
          poles[b] = y;
          mates[a] = b;
          mates[b] = a;
          visit();
          poles[a] = poles[b] = mates[a] = mates[b] = -1;
        }
        for (final (cell, pole) in [(a, x), (b, y)]) {
          if (pole == 0) continue;
          for (final i in lines(cell)) {
            left[pole][i]++;
          }
        }
      }
      for (final i in changed) {
        free[i]++;
      }
    }
  }

  visit();
  return answer;
}

typedef _Placement = ({int x, int y, int side, int mask});

List<List<_Placement>> _squares(GardensBoard board) {
  final n = board.size;
  final answer = <List<_Placement>>[];
  final sections = [
    for (final clue in board.clues.entries)
      [
        for (var y = 0; y + math.sqrt(clue.value) <= n; y++)
          for (var x = 0; x + math.sqrt(clue.value) <= n; x++)
            ?_squareAt(board, clue, x, y),
      ],
  ]..sort((a, b) => a.length.compareTo(b.length));

  void visit(List<_Placement> path, int used) {
    if (answer.length >= 2) return;
    if (path.length == sections.length) {
      if (used == (1 << (n * n)) - 1) answer.add([...path]);
      return;
    }
    for (final square in sections[path.length]) {
      if ((square.mask & used) != 0) continue;
      path.add(square);
      visit(path, used | square.mask);
      path.removeLast();
    }
  }

  visit([], 0);
  return answer;
}

_Placement? _squareAt(
  GardensBoard board,
  MapEntry<int, int> clue,
  int x,
  int y,
) {
  final side = math.sqrt(clue.value).toInt();
  final fields = [
    for (var row = y; row < y + side; row++)
      for (var col = x; col < x + side; col++) row * board.size + col,
  ];
  if (!fields.contains(clue.key) ||
      fields.where(board.clues.containsKey).length != 1) {
    return null;
  }
  return (
    x: x,
    y: y,
    side: side,
    mask: fields.fold(0, (mask, i) => mask | (1 << i)),
  );
}

String _snapshot(
  GardensBoard board,
  Iterable<_Placement> rectangles, {
  String? extra,
}) {
  String record(String key, String value) =>
      '${key.padRight(8)}:${value.length}:$value\n';
  final moves = [
    for (final rect in rectangles)
      'R${rect.x},${rect.y},${rect.side},${rect.side}',
    ?extra,
  ];
  return board.snapshot
          .replaceAll(
            'NSTATES :1:1\n',
            record('NSTATES', '${moves.length + 1}'),
          )
          .replaceAll(
            'STATEPOS:1:1\n',
            record('STATEPOS', '${moves.length + 1}'),
          ) +
      moves.map((move) => record('MOVE', move)).join();
}

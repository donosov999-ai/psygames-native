import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/hex_routes.dart';
import 'package:psygames_flutter/games/navigator/jump_sums.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

int maxJumpSum(JumpSumsBoard board, int cell, int length) {
  var continuation = 0;
  for (final next in jumpSumsDestinations(board.size, cell, length)) {
    final score = maxJumpSum(board, next, length + 1);
    if (score > continuation) continuation = score;
  }
  return int.parse(board.values[cell]) + continuation;
}

int longestHexRoute(HexRoutePuzzle puzzle, HexStep step) {
  var best = step.visited.length;
  for (final next in puzzle.options(step)) {
    final candidate = longestHexRoute(puzzle, next);
    if (candidate > best) best = candidate;
  }
  return best;
}

int? shortestRally(HexRoutePuzzle puzzle) {
  final queue = [puzzle.start(puzzle.board.start)];
  final seen = <(int, int, int, int)>{};
  for (var i = 0; i < queue.length; i++) {
    final step = queue[i];
    if (puzzle.finished(step)) return step.moves;
    for (final next in puzzle.options(step)) {
      if (seen.add((next.cell, next.direction, next.speed, next.gates))) {
        queue.add(next);
      }
    }
  }
  return null;
}

void main() {
  test('090 uses exact growing jumps and all target sums are maximal', () {
    expect(jumpSumsBoards, hasLength(20));
    expect(jumpSumsBoards.map((board) => board.values).toSet(), hasLength(20));
    expect(jumpSumsDestinations(4, 5, 2), unorderedEquals([7, 13]));
    expect(jumpSumsDestinations(4, 7, 2), contains(5));
    for (final board in jumpSumsBoards) {
      final scores = [
        for (var cell = 0; cell < board.values.length; cell++)
          maxJumpSum(board, cell, 1),
      ]..sort();
      expect(scores.last, board.target);
    }
  });

  test('067 targets are reachable and all segments respect occupied hexes', () {
    expect(hexCycleBoards, hasLength(20));
    expect(
      hexCycleBoards
          .map((board) => (board.width, board.height, board.walls.join(',')))
          .toSet(),
      hasLength(20),
    );
    for (final board in hexCycleBoards) {
      final puzzle = HexRoutePuzzle(HexRouteMode.cycle, board);
      final scores = [
        for (var cell = 0; cell < board.width * board.height; cell++)
          if (!board.walls.contains(cell))
            longestHexRoute(puzzle, puzzle.start(cell)),
      ]..sort();
      expect(scores.last, board.target);
    }
    // A direct two-tile segment may neither cross the wall nor revisit a tile.
    const board = (
      width: 4,
      height: 3,
      target: 12,
      walls: {5},
      start: -1,
      end: -1,
      gates: <int>[],
    );
    const puzzle = HexRoutePuzzle(HexRouteMode.cycle, board);
    final step = (
      cell: 4,
      visited: {4, 8},
      moves: 1,
      direction: 4,
      speed: 1,
      gates: 0,
    );
    expect(puzzle.options(step).map((next) => next.cell), isNot(contains(6)));
    expect(puzzle.options(step).map((next) => next.cell), isNot(contains(8)));
  });

  test('104 gate order, turns, and optimal segment counts', () {
    expect(hexRallyBoards, hasLength(20));
    expect(
      hexRallyBoards
          .map(
            (board) => (
              board.width,
              board.height,
              board.start,
              board.end,
              board.gates.join(','),
            ),
          )
          .toSet(),
      hasLength(20),
    );
    for (final board in hexRallyBoards) {
      expect(
        shortestRally(HexRoutePuzzle(HexRouteMode.rally, board)),
        board.target,
      );
    }
    const puzzle = HexRoutePuzzle(HexRouteMode.rally, (
      width: 5,
      height: 5,
      target: 3,
      walls: <int>{},
      start: 0,
      end: 4,
      gates: [7, 2],
    ));
    final first = puzzle
        .options(puzzle.start(0))
        .singleWhere((s) => s.cell == 3);
    expect(first.gates, 0, reason: 'gate 2 was crossed before gate 1');
    expect(
      puzzle.options(first).map((s) => s.speed),
      everyElement(isIn([2, 3, 4])),
    );
    expect(puzzle.options(first).map((s) => s.direction), isNot(contains(3)));
  });

  test('067 cycle rejects a bend and visited intermediate hex on old and expanded boards', () {
    for (final board in [hexCycleBoards.first, hexCycleBoards[5]]) {
      final puzzle = HexRoutePuzzle(HexRouteMode.cycle, board);
      final width = board.width;
      for (var cell = 0; cell < width * board.height; cell++) {
        if (cell % width + 2 >= width ||
            cell ~/ width + 1 >= board.height ||
            [
              cell,
              cell + 1,
              cell + 2,
              cell + width + 1,
            ].any(board.walls.contains)) {
          continue;
        }
        final two = (
          cell: cell,
          visited: {cell},
          moves: 1,
          direction: 0,
          speed: 1,
          gates: 0,
        );
        final legal = puzzle
            .options(two)
            .singleWhere((step) => step.cell == cell + 2);
        expect(legal.visited, contains(cell + 1));
        expect(puzzle.trace([two, legal]), [cell, cell + 1, cell + 2]);
        expect(
          puzzle.options(two).map((step) => step.cell),
          isNot(contains(cell + width + 1)),
        );
        final revisiting = (
          cell: cell,
          visited: {cell, cell + 1},
          moves: 1,
          direction: 0,
          speed: 1,
          gates: 0,
        );
        expect(
          puzzle.options(revisiting).map((step) => step.cell),
          isNot(contains(cell + 2)),
        );
        break;
      }
    }
  });

  test(
    '104 optimizes old and new boards, and a slower finish earns no win',
    () {
      for (final board in [hexRallyBoards.first, hexRallyBoards[5]]) {
        final puzzle = HexRoutePuzzle(HexRouteMode.rally, board);
        final optimal = (
          cell: board.end,
          visited: {board.end},
          moves: board.target,
          direction: 0,
          speed: 1,
          gates: board.gates.length,
        );
        final slow = (
          cell: board.end,
          visited: {board.end},
          moves: board.target + 1,
          direction: 0,
          speed: 1,
          gates: board.gates.length,
        );
        expect(puzzle.won(optimal), isTrue);
        expect(puzzle.finished(slow), isTrue);
        expect(puzzle.won(slow), isFalse);
        expect(puzzle.options(slow), isEmpty);
      }
      final puzzle = HexRoutePuzzle(HexRouteMode.rally, hexRallyBoards.first);
      final first = puzzle
          .options(puzzle.start(0))
          .singleWhere((step) => step.cell == 3);
      expect(first.gates, 1); // Checkpoint 2 was passed inside the segment.
      expect(puzzle.trace([puzzle.start(0), first]), [0, 1, 2, 3]);
      final corner = puzzle
          .options(first)
          .singleWhere((step) => step.cell == 11);
      expect(corner.speed, 3);
      expect(puzzle.won(corner), isTrue);
      expect(puzzle.trace([puzzle.start(0), first, corner]).last, 11);
    },
  );

  final scenarios = [
    (
      route: hexCycleRoute,
      levelKey: hexCycleLevelKey,
      tile: 'hex-route',
      level: 1,
      path: [0, 1, 7],
    ),
    (
      route: jumpSumsRoute,
      levelKey: jumpSumsLevelKey,
      tile: 'jump-sums',
      level: 1,
      path: [5, 8, 2],
    ),
    (
      route: hexRallyRoute,
      levelKey: hexRallyLevelKey,
      tile: 'hex-route',
      level: 1,
      path: [3, 11],
    ),
    (
      route: hexCycleRoute,
      levelKey: hexCycleLevelKey,
      tile: 'hex-route',
      level: 5,
      path: [3, 7, 5, 20, 16, 8, 23, 24, 14],
    ),
    (
      route: jumpSumsRoute,
      levelKey: jumpSumsLevelKey,
      tile: 'jump-sums',
      level: 6,
      path: [15, 10, 0, 15, 19],
    ),
    (
      route: hexRallyRoute,
      levelKey: hexRallyLevelKey,
      tile: 'hex-route',
      level: 5,
      path: [4, 24, 21, 13, 12, 16, 21, 22, 24],
    ),
    (
      route: hexCycleRoute,
      levelKey: hexCycleLevelKey,
      tile: 'hex-route',
      level: 20,
      path: [24, 23, 37, 40, 33, 31, 13, 6, 4, 22, 15, 3, 0, 7, 21],
    ),
    (
      route: jumpSumsRoute,
      levelKey: jumpSumsLevelKey,
      tile: 'jump-sums',
      level: 20,
      path: [1, 0, 2, 26, 58, 63, 57, 1],
    ),
    (
      route: hexRallyRoute,
      levelKey: hexRallyLevelKey,
      tile: 'hex-route',
      level: 20,
      path: [
        9,
        12,
        33,
        31,
        28,
        7,
        9,
        12,
        33,
        31,
        38,
        39,
        41,
        34,
        33,
        26,
        12,
        13,
      ],
    ),
  ];
  for (final scenario in scenarios) {
    testWidgets(
      '${scenario.route} completes level ${scenario.level} at 312 px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(312, 680);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({
          'psygames_navigator_level___shared__': '7',
          'psygames_${scenario.levelKey}_level___shared__': '${scenario.level}',
        });
        L.useForTest('ru', {
          'nextLabel': 'Следующий уровень',
          'retry': 'Попробовать ещё',
          'navigatorHexRallyRules': 'Проедь через все отметки по порядку и до флага. Начальная скорость 1–4. Прямо: +1, поворот на 60°: без изменений, на 120°: −1.',
          'navigatorHexCycleRules': 'Начни с любой свободной соты. Проводи прямые отрезки на 1, 2 и 3 клетки по кругу. Нельзя проходить через стены и повторно посещать клетки.',
          'navigatorJumpSumsRules': 'Начни с любой клетки. Прыгай по строке или столбцу на 1, 2, 3 клетки и дальше, увеличивая длину на 1. Собери максимальную сумму на приземлениях.',
        });
        final state = await SharedState.open();
        final builder = HybridApp.native[scenario.route]!;
        await tester.pumpWidget(MaterialApp(home: builder(state)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pumpAndSettle();
        for (final cell in scenario.path) {
          await tester.tap(find.byKey(ValueKey('${scenario.tile}-$cell')));
          await tester.pumpAndSettle();
        }
        final next = scenario.level == 20 ? 20 : scenario.level + 1;
        expect(
          state.get('psygames_${scenario.levelKey}_level___shared__'),
          '$next',
        );
        await tester.tap(find.byKey(const Key('level-result-next')));
        await tester.pumpAndSettle();
        expect(find.textContaining('$next/20'), findsOneWidget);
        expect(state.get('psygames_navigator_level___shared__'), '7');
      },
    );
  }
}

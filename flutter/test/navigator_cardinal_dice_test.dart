import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/cardinal_routes.dart';
import 'package:psygames_flutter/games/navigator/dice_route.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int> bestPath(CardinalRouteBoard board) {
  var best = <int>[];
  final path = <int>[];
  void visit(int cell) {
    path.add(cell);
    if (board.atFinish(cell) && board.score(path) > board.score(best)) {
      best = List.of(path);
    }
    for (var next = 0; next < board.cellCount; next++) {
      if (board.canAppend(path, next)) visit(next);
    }
    path.removeLast();
  }

  for (final start in board.starts) {
    visit(start);
  }
  return best;
}

Iterable<List<int>> diceTriples() sync* {
  for (var a = 1; a <= 6; a++) {
    for (var b = 1; b <= 6; b++) {
      for (var c = 1; c <= 6; c++) {
        yield [a, b, c];
      }
    }
  }
}

void main() {
  test('056 and 115 board targets are the best valid score', () {
    expect(stoneBoards, hasLength(10));
    expect(columnMazeBoards, hasLength(10));
    for (final board in [...stoneBoards, ...columnMazeBoards]) {
      final path = bestPath(board);
      expect(
        board.score(path),
        board.target,
        reason: '${board.mode} ${board.stones} ${board.walls}',
      );
      expect(board.atFinish(path.last), isTrue);
    }
    expect(stoneBoards.first.canAppend([0, 3, 4], 1), isFalse);
    expect(stoneBoards.first.canAppend([0, 3, 4], 5), isTrue);
    expect(columnMazeBoards.first.canAppend([3], 4), isFalse);
    expect(columnMazeBoards.first.canAppend([3, 6, 7], 8), isTrue);
  });

  test('126 board targets match the fastest of all 216 rolls', () {
    expect(diceBoards, hasLength(10));
    for (final board in diceBoards) {
      final costs = [
        for (final rolls in diceTriples())
          if (runDiceRoute(board, rolls).cost case final int cost) cost,
      ]..sort();
      expect(costs.first, board.target, reason: board.toString());
    }
    const board = (finish: 10, target: 2, jumps: {2: 7, 7: -7}, penalties: {4});
    expect(runDiceRoute(board, [2, 3, 6]).cost, 5);
    const cycle = (
      finish: 8,
      target: 2,
      jumps: {2: 1, 3: -1},
      penalties: <int>{},
    );
    expect(runDiceRoute(cycle, [2, 1, 1]).cost, isNull);
  });

  void narrow(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 680);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'psygames_navigator_level___shared__': '7',
    });
    L.useForTest('en', {});
  }

  for (final entry in [
    (
      route: stoneRoute,
      key: stoneLevelKey,
      board: stoneBoards.first,
      fixedStart: true,
    ),
    (
      route: columnMazeRoute,
      key: columnMazeLevelKey,
      board: columnMazeBoards.first,
      fixedStart: false,
    ),
  ]) {
    testWidgets('${entry.route} solves and unlocks its next board at 312 px', (
      tester,
    ) async {
      narrow(tester);
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[entry.route]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      for (final cell in bestPath(entry.board).skip(entry.fixedStart ? 1 : 0)) {
        await tester.tap(find.byKey(ValueKey('cardinal-route-$cell')));
        await tester.pumpAndSettle();
      }
      expect(state.get('psygames_${entry.key}_level___shared__'), '2');
      expect(state.get('psygames_navigator_level___shared__'), '7');
    });
  }

  testWidgets('056 reaching the finish with one stone does not win', (
    tester,
  ) async {
    narrow(tester);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[stoneRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    for (final cell in [3, 4, 5, 8]) {
      await tester.tap(find.byKey(ValueKey('cardinal-route-$cell')));
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${stoneLevelKey}_level___shared__'), isNull);
    expect(find.byKey(const ValueKey('cardinal-stone-1')), findsOneWidget);
  });

  testWidgets('126 plays the fixed rolls and counts a win at 312 px', (
    tester,
  ) async {
    narrow(tester);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[diceRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    final board = diceBoards.first;
    final rolls = diceTriples().firstWhere(
      (rolls) => runDiceRoute(board, rolls).cost == board.target,
    );
    for (var i = 0; i < rolls.length; i++) {
      await tester.tap(find.byKey(ValueKey('dice-route-roll-$i')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('${'ABC'[i]}: ${rolls[i]}').last);
      await tester.pumpAndSettle();
    }
    final preview = runDiceRoute(board, rolls);
    for (final _ in preview.turns) {
      final button = find.byKey(const ValueKey('dice-route-turn'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${diceRouteLevelKey}_level___shared__'), '2');
    expect(state.get('psygames_navigator_level___shared__'), '7');
  });
}

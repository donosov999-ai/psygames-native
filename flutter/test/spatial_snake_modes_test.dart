import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_snakes/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int>? solveSnake(SnakePuzzle puzzle) {
  final path = <int>[];
  List<int>? extend() {
    if (path.length == puzzle.board.length) {
      return puzzle.solved(path) ? List.of(path) : null;
    }
    for (
      var cell = 0;
      cell < puzzle.board.width * puzzle.board.height;
      cell++
    ) {
      if (!puzzle.canExtend(path, cell)) continue;
      path.add(cell);
      final solution = extend();
      if (solution != null) return solution;
      path.removeLast();
    }
    return null;
  }

  return extend();
}

void main() {
  for (final (mode, route, boards) in [
    (SnakeMode.hidden, hiddenSnakeRoute, hiddenSnakeBoards),
    (SnakeMode.striped, stripedSnakeRoute, stripedSnakeBoards),
    (SnakeMode.loop, countedLoopRoute, countedLoopBoards),
  ]) {
    test('${mode.name} has ten solvable diagrams', () {
      expect(boards, hasLength(10));
      for (final board in boards) {
        final puzzle = SnakePuzzle(mode, board);
        final path = solveSnake(puzzle);
        expect(path, hasLength(board.length), reason: board.toString());
        expect(puzzle.solved(path!), isTrue);
        expect(puzzle.canExtend(path, path.first), isFalse);
      }
    });

    testWidgets('${mode.name} opens and saves its first win at 312 px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'psygames_puzzles_loopy_level___shared__': '4',
      });
      L.useForTest('en', {});
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[route]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final puzzle = SnakePuzzle(mode, boards.first);
      final path = solveSnake(puzzle)!;
      for (final cell in path.skip(puzzle.closed ? 0 : 1)) {
        await tester.tap(find.byKey(ValueKey('spatial-snake-$cell')));
        await tester.pumpAndSettle();
      }
      if (puzzle.closed) {
        await tester.tap(find.byKey(ValueKey('spatial-snake-${path.first}')));
        await tester.pumpAndSettle();
      }
      expect(state.get('psygames_${mode.levelKey}_level___shared__'), '2');
      expect(state.get('psygames_puzzles_loopy_level___shared__'), '4');
    });
  }
}

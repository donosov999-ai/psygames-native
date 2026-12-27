import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cube_route/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Iterable<List<int>> solve(CubeRoutePuzzle puzzle, CubeRouteStep step) sync* {
  if (puzzle.won(step)) {
    yield const [];
    return;
  }
  for (var cell = 0; cell < puzzle.board.width * puzzle.board.height; cell++) {
    final next = puzzle.move(step, cell);
    if (next == null) continue;
    for (final tail in solve(puzzle, next)) {
      yield [cell, ...tail];
    }
  }
}

void main() {
  for (final mode in CubeRouteMode.values) {
    final boards = mode == CubeRouteMode.dots
        ? markedCubeBoards
        : numberedCubeBoards;
    test('${mode.name} has 18 distinct boards with one full route each', () {
      expect(boards, hasLength(18));
      expect(boards.toSet(), hasLength(18));
      for (final board in boards) {
        expect(board.clues.length, board.width * board.height);
        final puzzle = CubeRoutePuzzle(mode, board);
        final routes = solve(puzzle, puzzle.start).take(2).toList();
        expect(routes, hasLength(1), reason: board.clues);
        expect(routes.single, hasLength(board.clues.length - 1));
      }
    });

    for (final level in [1, 6, boards.length]) {
      testWidgets(
        '${mode.name} supports undo and a win on level $level at 312 px',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(312, 680);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          SharedPreferences.setMockInitialValues({
            'psygames_puzzles_cube_level___shared__': '3',
            'psygames_${mode.gameId}_level___shared__': '$level',
          });
          L.useForTest('en', {
            'btn_undo': 'Undo',
            'nextLabel': 'Next level',
            'retry': 'Try again',
          });
          final state = await SharedState.open();
          final puzzle = CubeRoutePuzzle(mode, boards[level - 1]);
          final route = solve(puzzle, puzzle.start).single;
          final builder = HybridApp.native[mode.route]!;
          await tester.pumpWidget(
            MaterialApp(theme: ThemeData.dark(), home: builder(state)),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('game-start')));
          await tester.pumpAndSettle();
          Finder tile(int cell) => find.byKey(ValueKey('cube-route-$cell'));
          await tester.tap(tile(route.first));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.undo));
          await tester.pumpAndSettle();
          for (final cell in route) {
            await tester.tap(tile(cell));
            await tester.pumpAndSettle();
          }
          final last = boards.length;
          final next = level == last ? last : level + 1;
          expect(
            state.get('psygames_${mode.gameId}_level___shared__'),
            '$next',
          );
          await tester.tap(
            find.byKey(const Key('level-result-next')),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('$next/18'), findsOneWidget);
          expect(state.get('psygames_puzzles_cube_level___shared__'), '3');
        },
      );
    }
  }
}

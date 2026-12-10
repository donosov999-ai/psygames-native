import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/marks.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SudokuBoard board;

  setUpAll(() async {
    await L.load('ru');
    board = (await SudokuLevels.load()).boardAt(89, 7)!;
  });

  testWidgets(
    'Diagonal Killer 89/8 keeps useful sums when a saved cage is filled',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final cages = board.geometry.cages!;
      const redundantSum = Key('cage-sum-7_3');
      final givenCage = cages.cageOf[7][3];
      expect(board.variant, 'killerdiag');
      expect(cages.cells[givenCage], [
        [7, 3],
        [8, 3],
      ]);
      expect([board.puzzle[7][3], board.puzzle[8][3]], [7, 3]);
      expect(cages.sum[givenCage], 10);
      expect(cages.anchor[givenCage], 7 * board.n + 3);

      final usefulCage = cages.cells.indexWhere(
        (cells) =>
            cells.where((p) => board.puzzle[p[0]][p[1]] == 0).length == 1,
      );
      final blank = cages.cells[usefulCage].singleWhere(
        (p) => board.puzzle[p[0]][p[1]] == 0,
      );
      final anchor = cages.anchor[usefulCage];
      final usefulSum = find.byKey(
        Key('cage-sum-${anchor ~/ board.n}_${anchor % board.n}'),
      );

      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        'psygames_sudoku_level_nzt48': '89',
        'psygames_sudoku_rulehint_killerdiag': '1',
      });
      await tester.runAsync(() async {
        final state = await SharedState.open();
        await ResumeStore(state, 'sudoku', sudokuResumeVersion).save(
          sudokuSnapshot(
            level: board.level,
            road: 'normal',
            variant: board.variant,
            n: board.n,
            br: board.br,
            bc: board.bc,
            puzzle: board.puzzle,
            solution: board.solution,
            grid: board.puzzle,
            given: board.puzzle
                .map((row) => row.map((v) => v != 0).toList())
                .toList(),
            colors: List.generate(
              board.n,
              (_) => List.filled(board.n, noSudokuColor),
            ),
            marks: List.generate(board.n, (_) => List.filled(board.n, 0)),
            geometry: board.geometryJson,
            errors: 0,
            hintUses: 0,
            hintMax: 1,
            backtracks: 0,
            elapsed: 7,
            moves: const [],
          ),
        );
      });

      late SharedState state;
      Future<void> openSavedGame() async {
        await tester.runAsync(() async {
          state = await SharedState.open();
          await tester.pumpWidget(
            MaterialApp(home: SudokuScreen(state: state)),
          );
          for (var i = 0; i < 80; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            if (find.byType(SudokuBoardView).evaluate().isNotEmpty) break;
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        await tester.pump();
      }

      void expectClues() {
        expect(find.byKey(redundantSum), findsNothing);
        expect(tester.widget<Text>(usefulSum).data, '${cages.sum[usefulCage]}');
      }

      await openSavedGame();
      expect(
        tester
            .widget<SudokuBoardView>(find.byType(SudokuBoardView))
            .board
            .puzzle,
        board.puzzle,
      );
      expectClues();

      final row = blank[0];
      final col = blank[1];
      final digit = board.solution[row][col];
      await tester.tap(find.byKey(Key('cell_${row}_$col')));
      await tester.pump();
      await tester.tap(find.byKey(Key('digit$digit')));
      await tester.pump();
      expect(
        tester
            .widget<SudokuBoardView>(find.byType(SudokuBoardView))
            .grid[row][col],
        digit,
      );
      expectClues();

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await openSavedGame();

      final reopened = tester.widget<SudokuBoardView>(
        find.byType(SudokuBoardView),
      );
      expect(reopened.grid[row][col], digit);
      expect(reopened.board.puzzle, board.puzzle);
      expect(reopened.board.geometry.cages!.sum, cages.sum);
      final snapshot = ResumeStore(
        state,
        'sudoku',
        sudokuResumeVersion,
      ).peek()!;
      expect(snapshot['hintUses'], 0);
      expect(snapshot['hintMax'], 1);
      expectClues();
    },
  );
}

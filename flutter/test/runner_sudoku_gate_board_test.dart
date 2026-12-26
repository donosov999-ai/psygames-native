import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/sudoku_gate_board.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('classic groups cover the whole 9x9 without repeating any cell', () {
    expect(SudokuGateBoard.groups, hasLength(27));
    expect(SudokuGateBoard.groups.every((g) => g.length == 3), isTrue);
    expect(SudokuGateBoard.groups.expand((g) => g).toSet(), hasLength(81));
  });

  test('source bank board: a wrong or stale gate cannot write; rejoining solves it', () async {
    final levels = await SudokuLevels.load();
    final original = levels.boardFor(5, seed: 29)!;
    final board = SudokuGateBoard(original);
    final first = board.current!;
    int correctLane(SudokuGateQuestion q) => q.lanes.indexWhere(
      (p) =>
          original.solution[p.row][p.col] == q.digit && board.valueAt(p) == 0,
    );
    expect(
      board.cross(token: first.token, lane: (correctLane(first) + 1) % 3),
      SudokuGateResult.wrong,
    );
    expect(board.grid, original.puzzle);
    expect(
      board.cross(token: first.token, lane: correctLane(first)),
      SudokuGateResult.ignored,
    );
    expect(board.takeCues().single.kind, RunnerCueKind.gateWrong);

    for (var i = 0; i < original.blanks; i++) {
      final question = board.current!;
      final result = board.cross(
        token: question.token,
        lane: correctLane(question),
      );
      expect(
        result,
        i + 1 == original.blanks
            ? SudokuGateResult.complete
            : SudokuGateResult.placed,
      );
    }
    expect(board.complete, isTrue);
    expect(board.grid, original.solution);
    expect(board.takeCues().last.kind, RunnerCueKind.won);
    board.restart();
    expect(board.grid, original.puzzle);
    expect(board.current!.token, greaterThan(first.token));
  });
}

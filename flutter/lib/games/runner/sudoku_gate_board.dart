import 'dart:collection';

import '../sudoku/levels.dart';
import '../sudoku/rules.dart';
import 'runner_cues.dart';

typedef SudokuGateCell = ({int row, int col});

enum SudokuGateResult { ignored, wrong, placed, complete }

class SudokuGateQuestion {
  const SudokuGateQuestion(this.token, this.group, this.digit, this.lanes);
  final int token, group, digit;
  final List<SudokuGateCell> lanes;
}

/// Stateful Classic Sudoku adapter. No pre-composed quiz and no shared player
/// progress: a race moves only by placing a digit on its own live board.
class SudokuGateBoard with RunnerCueSource {
  SudokuGateBoard(SudokuBoard board)
    : _givens = _snapshot(board.puzzle),
      _solution = _snapshot(board.solution),
      _grid = _copy(board.puzzle) {
    if (board.n != 9 ||
        board.br != 3 ||
        board.bc != 3 ||
        board.variant != 'none' ||
        _givens.length != 9 ||
        _solution.length != 9 ||
        _givens.any((row) => row.length != 9) ||
        _solution.any((row) => row.length != 9)) {
      throw ArgumentError('Expected a Classic 9×9 board');
    }
    final solved = _copy(_solution);
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        final digit = solved[r][c];
        final given = _givens[r][c];
        solved[r][c] = 0;
        if (digit < 1 ||
            digit > 9 ||
            given != 0 && given != digit ||
            !isValid(solved, r, c, digit, 9, 3, 3)) {
          throw ArgumentError('Inconsistent Classic Sudoku board');
        }
        solved[r][c] = digit;
      }
    }
    _enqueueIncomplete();
  }

  static List<List<int>> _copy(List<List<int>> source) => [
    for (final row in source) List<int>.of(row),
  ];
  static List<List<int>> _snapshot(List<List<int>> source) =>
      List.unmodifiable(source.map((row) => List<int>.unmodifiable(row)));

  /// Nine blocks, three rows per block, exactly three lanes on each route.
  static final List<List<SudokuGateCell>> groups = List.unmodifiable([
    for (var br = 0; br < 3; br++)
      for (var bc = 0; bc < 3; bc++)
        for (var r = 0; r < 3; r++)
          List<SudokuGateCell>.unmodifiable([
            for (var c = 0; c < 3; c++) (row: br * 3 + r, col: bc * 3 + c),
          ]),
  ]);

  final List<List<int>> _givens, _solution;
  final List<List<int>> _grid;
  final _pending = Queue<int>();
  int _token = 0;

  bool get complete => _pending.isEmpty;
  bool isGiven(SudokuGateCell cell) => _givens[cell.row][cell.col] != 0;
  List<List<int>> get grid => _snapshot(_grid);
  int valueAt(SudokuGateCell cell) => _grid[cell.row][cell.col];

  int correctLane(SudokuGateQuestion question) => question.lanes.indexWhere(
    (cell) =>
        valueAt(cell) == 0 && _solution[cell.row][cell.col] == question.digit,
  );

  void _enqueueIncomplete() {
    _pending.clear();
    for (final (id, cells) in groups.indexed) {
      if (cells.any((cell) => valueAt(cell) == 0)) _pending.add(id);
    }
  }

  SudokuGateQuestion? get current {
    if (complete) return null;
    final id = _pending.first;
    final lanes = groups[id];
    final empty = lanes.firstWhere((p) => valueAt(p) == 0);
    return SudokuGateQuestion(
      _token,
      id,
      _solution[empty.row][empty.col],
      lanes,
    );
  }

  SudokuGateResult cross({required int token, required int lane}) {
    final question = current;
    if (question == null || token != question.token || lane < 0 || lane >= 3) {
      return SudokuGateResult.ignored;
    }
    _token++;
    _pending.removeFirst();
    final cell = question.lanes[lane];
    final digit = question.digit;
    final correct =
        valueAt(cell) == 0 &&
        _solution[cell.row][cell.col] == digit &&
        isValid(_grid, cell.row, cell.col, digit, 9, 3, 3);
    if (correct) _grid[cell.row][cell.col] = digit;
    if (question.lanes.any((p) => valueAt(p) == 0)) {
      _pending.add(question.group);
    }
    emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (complete) {
      emitCue(RunnerCueKind.won);
      return SudokuGateResult.complete;
    }
    return correct ? SudokuGateResult.placed : SudokuGateResult.wrong;
  }

  void restart() {
    _token++;
    clearCues();
    for (var r = 0; r < 9; r++) {
      _grid[r].setAll(0, _givens[r]);
    }
    _enqueueIncomplete();
  }
}

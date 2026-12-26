import '../sudoku/levels.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'sudoku_gate_board.dart';

class SudokuRunner extends LiveLaneRun {
  SudokuRunner(SudokuBoard source)
    : board = SudokuGateBoard(source),
      possible = source.blanks,
      super(729) {
    restart();
  }

  final SudokuGateBoard board;
  @override
  final int possible;
  SudokuGateQuestion? _active;

  @override
  RunnerQuestion? nextStation() {
    final current = _active = board.current;
    return current == null
        ? null
        : RunnerQuestion('${current.digit}', [
            for (final cell in current.lanes)
              '${String.fromCharCode(65 + cell.col)}${cell.row + 1}',
          ], board.correctLane(current));
  }

  @override
  int get score => road.sum.toInt();
  @override
  int get goal => possible;
  @override
  double get progress => possible == 0 ? 1 : score / possible;
  @override
  void resetBoard() => board.restart();
  @override
  List<RunnerCue> takeCues() => board.takeCues();

  @override
  RoadStatus? commitCrossing(int lane) {
    board.cross(token: _active!.token, lane: lane);
    return board.complete ? RoadStatus.won : null;
  }
}

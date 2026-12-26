import '../hanoi/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The original three-peg introductory puzzle, with one available move per
/// physical crossing. No ordering of the solution is imposed by the runner.
class HanoiRunner extends LiveLaneRun with RunnerCueSource {
  HanoiRunner() : super(734) {
    restart();
  }

  late HanoiState _board;
  final _history = <({HanoiState board, int source})>[];
  int _source = 0;
  int get source => _source;
  List<List<int>> get pegs => _board.pegs;
  int? get carried => pegs[_source].isEmpty ? null : pegs[_source].last;
  int get moves => _history.length;
  bool get canUndo => _history.isNotEmpty && phase == RunnerPhase.running;
  int get minimum => levelParams(1).minimum;
  int get stars => hanoiStars(moves, minimum);
  int get points => hanoiScore(moves, minimum, road.elapsed.floor());
  @override
  int get score => pegs.last.length;
  @override
  int get possible => _board.discs;
  @override
  int get goal => possible;
  @override
  double get progress => score / goal;

  static const labels = ['A', 'B', 'C'];
  bool canSelect(int source) =>
      Iterable<int>.generate(3).any((to) => _board.canMove(source, to));

  RunnerQuestion _station() {
    var mask = 0;
    for (var lane = 0; lane < 3; lane++) {
      if (_board.canMove(_source, lane)) mask |= 1 << lane;
    }
    return RunnerQuestion(
      '${labels[_source]} →',
      labels,
      Iterable<int>.generate(3).firstWhere((lane) => (mask & (1 << lane)) != 0),
      answerMask: mask,
    );
  }

  @override
  RunnerQuestion? nextStation() {
    if (_board.solved) return null;
    if (!canSelect(_source)) {
      _source = Iterable<int>.generate(3).firstWhere(canSelect);
    }
    return _station();
  }

  void selectSource(int source) {
    if (phase != RunnerPhase.running ||
        source == _source ||
        !canSelect(source)) {
      return;
    }
    _source = source;
    replaceStation(_station());
  }

  void undoMove() {
    if (!canUndo) return;
    final previous = _history.removeLast();
    _board = previous.board;
    _source = previous.source;
    lastAnswer = null;
    replaceStation(_station());
  }

  @override
  void resetBoard() {
    _board = HanoiState.start(1);
    _history.clear();
    _source = 0;
    clearCues();
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final next = _board.move(_source, lane);
    if (next == null) {
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    _history.add((board: _board, source: _source));
    _board = next;
    emitCue(RunnerCueKind.gateCorrect);
    if (_board.solved) {
      emitCue(RunnerCueKind.won);
      return RoadStatus.won;
    }
    return null;
  }
}

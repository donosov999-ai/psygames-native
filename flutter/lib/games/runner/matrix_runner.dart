import 'dart:math';

import '../memory_matrix/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum MatrixRunStage { readyToShow, showing, recalling, reviewing }

class MatrixRunner extends ReactiveLaneRun {
  MatrixRunner(this.seed) : super(756) {
    restart();
  }

  final int seed;
  late MatrixLevel _game;
  late Random _random;
  late MatrixRunStage stage;
  double _until = 0;
  int? row;
  var _wins = 0;
  var _completed = 0;
  int get side => _game.gridSize;
  int get round => _game.round;
  MatrixRound get current => _game.current!;
  bool get revealsPattern =>
      stage == MatrixRunStage.showing || stage == MatrixRunStage.reviewing;
  bool get selectingRow =>
      stage == MatrixRunStage.recalling && aimedGate == null;
  @override
  bool get inputUnlocked => stage == MatrixRunStage.recalling && row != null;
  @override
  int get score => _wins;
  @override
  int get possible => mmTotalRounds;
  @override
  int get goal => possible - 1;
  @override
  double get progress => _completed / possible;

  @override
  void resetBoard() {
    resetClock();
    _random = Random(seed);
    _game = MatrixLevel(
      level: 1,
      mode: 'static',
      gridSize: LevelParams.of(1).gridSize,
    );
    _wins = 0;
    _completed = 0;
    _beginRound();
  }

  void _beginRound() {
    _game.nextRound(_random.nextDouble);
    row = null;
    _arm(MatrixRunStage.readyToShow, round == 1 ? 700 : 250);
  }

  void _arm(MatrixRunStage next, int ms) {
    stage = next;
    _until = elapsed + ms / 1000;
  }

  void selectRow(int index) {
    if (selectingRow && index >= 0 && index < side) row = index;
  }

  @override
  RunnerQuestion nextStation() => const RunnerQuestion('', ['A', 'B', 'C'], -1);

  @override
  bool tick(double seconds) {
    if (stage == MatrixRunStage.recalling) return true;
    if (elapsed + 1e-9 < _until) return false;
    switch (stage) {
      case MatrixRunStage.readyToShow:
        _arm(MatrixRunStage.showing, _game.singleShowMs);
      case MatrixRunStage.showing:
        stage = MatrixRunStage.recalling;
      case MatrixRunStage.recalling:
        break;
      case MatrixRunStage.reviewing:
        if (_game.lastRound) {
          timeoutStation(finish(_game.passed));
        } else {
          _beginRound();
        }
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    final verdict = _game.tap(row! * side + lane);
    switch (verdict) {
      case MmPress.roundWon:
        _wins++;
        _completed++;
        emitCue(RunnerCueKind.checkpoint);
        _arm(MatrixRunStage.reviewing, mmFeedbackMs);
      case MmPress.roundLost:
        _completed++;
        emitCue(RunnerCueKind.gateWrong);
        _arm(MatrixRunStage.reviewing, mmFeedbackMs);
      case MmPress.hit:
        emitCue(RunnerCueKind.gateCorrect);
      default:
        break;
    }
    return null;
  }
}

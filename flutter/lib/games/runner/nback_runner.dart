import 'dart:math';

import '../n_back/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The original positional 1-back block: one unscored reference flash,
/// then 19 scored comparisons. Doing nothing is an actual no-match.
class NbackRunner extends LiveLaneRun
    with RunnerCueSource
    implements RunnerInputGate {
  NbackRunner(this.seed) : super(755) {
    restart();
  }

  static final params = NbLevelParams.of(1);
  static const _speed = 8.0;
  final int seed;
  late Random _random;
  late NbackGame _game;
  var _opened = 0.0;
  var _gapMs = 0;
  var aimedMatch = false;
  int get index => _game.index;
  int get trials => _game.trials;
  int? get visibleCell =>
      question != null && (road.elapsed - _opened) * 1000 < params.showMs
      ? _game.cell
      : null;
  NbCounts get counts => _game.visualCounts;
  bool get match => _game.isVisualMatch;
  bool get hasReference => _game.canMatch;
  @override
  bool get inputUnlocked => question != null && _game.canMatch;
  @override
  int get possible => trials - params.n;
  @override
  int get score => counts.hits + counts.correctRejections;
  @override
  int get goal => (possible * nbPassAccuracy / 100).ceil();
  @override
  double get progress => (road.nextRow / trials).clamp(0, 1);
  @override
  double get roadSpeed => _speed;
  @override
  double get firstGate => stationGap;
  @override
  double get stationGap => (params.showMs + _gapMs) / 1000 * _speed;

  @override
  void resetBoard() {
    _random = Random(seed);
    _game = NbackGame(
      n: params.n,
      trials: nbDefaultTrials,
      modality: params.modality,
      gridSize: params.gridSize,
      rng: _random.nextDouble,
    );
    _opened = 0;
    aimedMatch = false;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    aimedMatch = false;
    if (!_game.next()) return null;
    _gapMs = jitteredGapMs(params.gapMs, _random.nextDouble);
    return const RunnerQuestion('', ['=', '—', '—'], -1);
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running ||
        !inputUnlocked ||
        lane < 0 ||
        lane > 2) {
      return;
    }
    aimedMatch = lane == 0;
    super.choose(lane == 0 ? 0 : 1);
  }

  @override
  void steer(int delta) {
    if (delta != 0) choose(delta < 0 ? 0 : 1);
  }

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || !seconds.isFinite || seconds <= 0) {
      return;
    }
    final old = road.nextRow;
    super.advance(seconds);
    if (road.nextRow != old && phase == RunnerPhase.running) {
      _opened = road.elapsed;
      road = roadSetTarget(road, 0);
    }
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    if (_game.canMatch) {
      final expected = _game.isVisualMatch;
      final entered = aimedMatch && lane == 0;
      if (entered) _game.pressVisual();
      _game.closeTrial();
      if (entered || expected) {
        emitCue(
          entered == expected
              ? RunnerCueKind.gateCorrect
              : RunnerCueKind.gateWrong,
        );
      }
    }
    if (_game.index + 1 < _game.trials) return null;
    final won = _game.passed;
    emitCue(won ? RunnerCueKind.won : RunnerCueKind.lost);
    return won ? RoadStatus.won : RoadStatus.failed;
  }
}

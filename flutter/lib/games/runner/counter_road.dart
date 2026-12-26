import 'dart:math' as math;

import '../counter/model.dart';
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum CounterRoadFeedback { none, hit, timeout }

/// One original timed puzzle per round. Selecting a row changes the three
/// gates, not the board; crossing toggles the addressed tile exactly once.
class CounterRoad extends BoardPathRunner {
  CounterRoad(this.seed) : super(817) {
    restart();
  }

  final int seed;
  final CounterCfg settings = counterLevelParams(1);
  late Rng _rng;
  late CounterRound deal;
  final picked = <int>{};
  int round = 1;
  int hits = 0, errors = 0, timeouts = 0;
  int? row;
  double left = 0, _clearIn = 0, _settleIn = 0;
  CounterRoadFeedback feedback = CounterRoadFeedback.none;

  int get sum => picked.fold(0, (total, i) => total + deal.numbers[i]);
  int get seconds => math.max(0, (left - 1e-8).ceil());
  bool get clearing => _clearIn > 0;

  @override
  double get stationGap => 7.0;
  @override
  int get possible => settings.rounds;
  @override
  int get goal => settings.passNeed;
  @override
  int get score => hits;
  @override
  double get progress =>
      (round - (feedback == CounterRoadFeedback.none ? 1 : 0)) / possible;

  @override
  void resetBoard() {
    resetClock();
    _rng = createRng('runner-counter:$seed');
    hits = errors = timeouts = 0;
    round = 1;
    _dealRound();
  }

  void _dealRound() {
    deal = makeCounterRound(
      settings.gridSize,
      settings.cellMax,
      settings.tripleShare,
      _rng,
    );
    picked.clear();
    row = null;
    _clearIn = _settleIn = 0;
    feedback = CounterRoadFeedback.none;
    left = settings.roundLimitMs / 1000;
  }

  void selectRow(int row) {
    if (!canEdit ||
        feedback != CounterRoadFeedback.none ||
        row < 0 ||
        row >= settings.gridSize) {
      return;
    }
    this.row = row;
    refreshGateChoices();
  }

  int? tileForLane(int lane) {
    final r = row;
    return r == null || lane < 0 || lane >= settings.gridSize
        ? null
        : r * settings.gridSize + lane;
  }

  @override
  List<String> get gates => [
    for (var lane = 0; lane < settings.gridSize; lane++)
      if (tileForLane(lane) case final i?
          when feedback == CounterRoadFeedback.none)
        picked.contains(i) ? '−${deal.numbers[i]}' : '+${deal.numbers[i]}'
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    final options = gates;
    var mask = 0;
    for (var lane = 0; lane < options.length; lane++) {
      final i = tileForLane(lane);
      if (i != null &&
          options[lane] != BoardPathRunner.blank &&
          (picked.contains(i) || sum + deal.numbers[i] <= deal.target)) {
        mask |= 1 << lane;
      }
    }
    return RunnerQuestion('${deal.target}', options, -1, answerMask: mask);
  }

  @override
  bool tick(double seconds) {
    if (feedback != CounterRoadFeedback.none) {
      _settleIn -= seconds;
      if (_settleIn > 1e-8) return false;
      if (round == settings.rounds) {
        timeoutStation(finish(hits >= goal));
      } else {
        round++;
        _dealRound();
        timeoutStation(null);
      }
      return false;
    }
    left = math.max(0, left - seconds);
    if (left <= 1e-8) {
      // Retire any unvisited gate: a timed-out answer must not be counted
      // as a physical crossing, even when the runner is already moving.
      aimedGate = null;
      timeouts++;
      errors++;
      feedback = CounterRoadFeedback.timeout;
      _settleIn = .7;
      _clearIn = 0;
      refreshGateChoices();
      emitCue(RunnerCueKind.gateWrong);
      return false;
    }
    if (_clearIn > 0) {
      _clearIn -= seconds;
      if (_clearIn <= 1e-8) {
        _clearIn = 0;
        picked.clear();
        refreshGateChoices();
      }
    }
    return true;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane) || feedback != CounterRoadFeedback.none) return null;
    final i = tileForLane(lane)!;
    if (!picked.remove(i)) picked.add(i);
    final value = sum;
    if (value == deal.target) {
      hits++;
      feedback = CounterRoadFeedback.hit;
      _settleIn = .8;
      _clearIn = 0;
      emitCue(RunnerCueKind.gateCorrect);
    } else if (value > deal.target) {
      errors++;
      _clearIn = .3;
      emitCue(RunnerCueKind.gateWrong);
    } else {
      emitCue(RunnerCueKind.boardMove);
    }
    return null;
  }
}

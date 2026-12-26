import 'dart:math' as math;

import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Presentation deadlines run on the foreground clock, irrespective of
/// whether the player is driving. Only crossing a physical gate submits.
abstract class ReactiveLaneRun extends LiveLaneRun
    with RunnerCueSource
    implements RunnerInputGate {
  ReactiveLaneRun(super.levelId);

  int? aimedGate;
  double elapsed = 0;

  @override
  double get firstGate => stationGap;
  @override
  double get stationGap => 7;
  @override
  double get roadSpeed => 10;

  bool canAim(int lane) => lane >= 0 && lane < (question?.choices.length ?? 0);

  void resetClock() {
    elapsed = 0;
    aimedGate = null;
    clearCues();
  }

  /// Return false for a clock-only step (reveal/feedback/timeout).
  bool tick(double seconds);

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running || !inputUnlocked || !canAim(lane)) return;
    aimedGate = lane;
    super.choose(lane);
  }

  @override
  void steer(int delta) {
    if (delta == 0 || question == null) return;
    final last = question!.choices.length - 1;
    var lane = (aimedGate ?? (delta < 0 ? (last + 1) ~/ 2 : last ~/ 2)) + delta;
    while (lane >= 0 && lane <= last) {
      if (canAim(lane)) {
        choose(lane);
        return;
      }
      lane += delta.sign;
    }
  }

  @override
  void advance(double seconds) {
    if (!seconds.isFinite || seconds <= 0 || seconds > .8) return;
    var pending = seconds;
    while (pending > 1e-9 && phase == RunnerPhase.running) {
      final dt = math.min(pending, 1 / 120);
      pending -= dt;
      elapsed += dt;
      final depart = tick(dt);
      if (depart && aimedGate != null) super.advance(dt);
    }
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    aimedGate = null;
    return submitGate(lane);
  }

  RoadStatus? submitGate(int lane);

  RoadStatus finish(bool won) {
    emitCue(won ? RunnerCueKind.won : RunnerCueKind.lost);
    return won ? RoadStatus.won : RoadStatus.failed;
  }
}

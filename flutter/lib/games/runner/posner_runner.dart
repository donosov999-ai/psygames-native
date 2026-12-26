import 'dart:math';

import '../posner/model.dart';
import '../posner/screen.dart'
    show posnerCueMs, posnerFeedbackMs, posnerPassAccuracy;
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum PosnerRunStage { fixation, cue, blank, target, feedback }

/// Source cue timing and left/right target are reproduced, but never
/// publish steering latency as a tap-based attention measurement.
class PosnerRunner extends ReactiveLaneRun {
  PosnerRunner(this.seed) : super(754) {
    restart();
  }

  final int seed;
  late PosnerGame _game;
  late PosnerRunStage stage;
  double _until = 0;
  PosnerOutcome? feedback;

  PosnerTrial? get stimulus => _game.trial;
  bool get cueShown => stage == PosnerRunStage.cue;
  bool get targetShown => stage == PosnerRunStage.target;
  int get round => _game.round;
  @override
  bool get inputUnlocked => stage == PosnerRunStage.target;
  @override
  int get score => _game.hits;
  @override
  int get possible => _game.trialsTotal;
  @override
  int get goal => (possible * posnerPassAccuracy).ceil();
  @override
  double get progress => (score + _game.errors) / possible;

  @override
  void resetBoard() {
    resetClock();
    _game = PosnerGame(
      level: 1,
      rnd: Random(seed),
      nowMs: () => (elapsed * 1000).round(),
    );
    _game.begin();
    _trial();
  }

  void _arm(PosnerRunStage next, int ms) {
    stage = next;
    _until = elapsed + ms / 1000;
  }

  void _trial() {
    _game.nextTrial();
    feedback = null;
    _arm(PosnerRunStage.fixation, _game.cueDelayMs);
  }

  @override
  bool canAim(int lane) => lane == 0 || lane == 2;

  @override
  RunnerQuestion nextStation() => const RunnerQuestion('', ['←', '—', '→'], -1);

  @override
  bool tick(double seconds) {
    if (elapsed + 1e-9 < _until) return targetShown;
    switch (stage) {
      case PosnerRunStage.fixation:
        _game.showCue();
        _arm(PosnerRunStage.cue, posnerCueMs);
      case PosnerRunStage.cue:
        _game.hideCue();
        _arm(PosnerRunStage.blank, _game.soaMs);
      case PosnerRunStage.blank:
        _game.showTarget();
        _arm(PosnerRunStage.target, _game.params.windowMs);
      case PosnerRunStage.target:
        aimedGate = null;
        _record(_game.timeout());
        timeoutStation(null);
      case PosnerRunStage.feedback:
        if (_game.finished) {
          timeoutStation(finish(score >= goal));
        } else {
          _trial();
        }
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    _record(_game.answer(lane == 0 ? PosnerSide.left : PosnerSide.right));
    return null;
  }

  void _record(PosnerOutcome outcome) {
    feedback = outcome;
    emitCue(
      outcome == PosnerOutcome.hit
          ? RunnerCueKind.gateCorrect
          : RunnerCueKind.gateWrong,
    );
    _arm(PosnerRunStage.feedback, posnerFeedbackMs);
  }
}

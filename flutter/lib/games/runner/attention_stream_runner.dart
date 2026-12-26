import 'dart:math';

import '../cpt/model.dart';
import '../inhibition/model.dart';
import '../inhibition/screen.dart' show inhibitionFeedbackMs;
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// A deliberate gate crossing is one response. Staying on the bypass is
/// meaningful input, not an automatic mistake; reaction metrics stay local.
class CptRunner extends ReactiveLaneRun {
  CptRunner(this.seed) : super(759) {
    restart();
  }

  final int seed;
  late CptGame _game;
  var _waiting = true;
  var _crossed = false;
  double _until = 0;
  double _hideAt = 0;
  int _targets = 0;
  int _hits = 0;
  int _commissions = 0;

  CptTrial? get trial => _game.current;
  int get completed => _game.trials.length;
  int get secondsLeft =>
      ((_game.durationSec - elapsed) - 1e-9).ceil().clamp(0, _game.durationSec);
  bool get visible => !_waiting && elapsed < _hideAt;
  int get commissionCount => _commissions;
  @override
  int get score => _hits;
  @override
  int get possible => _targets;
  @override
  int get goal => (_targets * cptPassAccuracy).ceil();
  @override
  double get progress => (elapsed / _game.durationSec).clamp(0, 1);
  @override
  bool get inputUnlocked => !_waiting && !_crossed;
  @override
  bool canAim(int lane) => lane == 0;

  @override
  void resetBoard() {
    resetClock();
    _targets = _hits = _commissions = 0;
    _game = CptGame(
      level: 1,
      rnd: Random(seed),
      nowMs: () => (elapsed * 1000).round(),
    )..begin();
    _armGap();
  }

  void _armGap() {
    _waiting = true;
    _crossed = false;
    aimedGate = null;
    _until = min(
      elapsed + _game.nextIsiMs() / 1000,
      _game.durationSec.toDouble(),
    );
  }

  @override
  RunnerQuestion nextStation() => const RunnerQuestion('', ['X', '—', '—'], -1);

  @override
  bool tick(double seconds) {
    if (elapsed + 1e-9 < _until) return inputUnlocked;
    if (_waiting) {
      if (_game.timeUp) {
        timeoutStation(finish(_game.passed == true));
        return false;
      }
      _game.showNext();
      _waiting = false;
      _hideAt = elapsed + cptStimDurationMs / 1000;
      _until = elapsed + _game.trialWindowMs / 1000;
    } else {
      final shown = trial!;
      if (shown.isTarget) {
        _targets++;
        if (shown.responded) {
          _hits++;
        } else {
          emitCue(RunnerCueKind.gateWrong);
        }
      } else if (shown.responded) {
        _commissions++;
      }
      _game.closeTrial();
      if (_game.timeUp) {
        timeoutStation(finish(_game.passed == true));
      } else {
        if (!_crossed) timeoutStation(null);
        _armGap();
      }
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (_game.tap()) {
      emitCue(
        trial!.isTarget ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
      );
    }
    _crossed = true;
    return null;
  }
}

enum InhibitionRunStage { fixation, response, feedback }

/// Mixed opening level: some signs forbid departure, others require
/// cancelling an in-flight approach when a late stop appears.
class InhibitionRunner extends ReactiveLaneRun {
  InhibitionRunner(this.seed) : super(760) {
    restart();
  }

  final int seed;
  late InhibitionGame _game;
  late InhibitionRunStage stage;
  double _until = 0;
  double? _stopAt;
  InhibitionOutcome? lastOutcome;

  int get round => _game.round;
  int get falseAlarms => _game.falseAlarms;
  int get correctStops => _game.correctRejections;
  TrialKind? get kind => _game.kind;
  bool get signStop =>
      _game.gngStim == GngStim.nogo || _game.ssSignal == SsSignal.stop;
  bool get stopTrial => _game.kind == TrialKind.gng
      ? _game.gngStim == GngStim.nogo
      : _game.isStopTrial;
  bool get inFlight => aimedGate != null;
  @override
  bool get inputUnlocked => stage == InhibitionRunStage.response;
  @override
  bool canAim(int lane) => lane == 0 || lane == 2;
  @override
  int get possible => _game.trialsTotal;
  @override
  int get score => _game.hits + _game.correctRejections;
  @override
  int get goal => (possible * inhibitionPassAccuracy).ceil();
  @override
  double get progress => _game.total / possible;

  @override
  void resetBoard() {
    resetClock();
    _game = InhibitionGame(
      level: 1,
      mode: SubMode.mixed,
      rnd: Random(seed),
      nowMs: () => (elapsed * 1000).round(),
    )..begin();
    _trial();
  }

  void _trial() {
    _game.nextTrial();
    _stopAt = null;
    lastOutcome = null;
    if (kind == TrialKind.gng) {
      stage = InhibitionRunStage.response;
      _until = elapsed + _game.params.goWindowMs / 1000;
    } else {
      stage = InhibitionRunStage.fixation;
      _until = elapsed + _game.fixationMs() / 1000;
    }
  }

  @override
  RunnerQuestion nextStation() => const RunnerQuestion('', ['→', '—', '—'], -1);

  @override
  void choose(int lane) {
    if (lane == 2) {
      if (phase == RunnerPhase.running && inputUnlocked) aimedGate = null;
      return;
    }
    super.choose(lane);
  }

  @override
  void steer(int delta) {
    if (delta != 0) choose(delta < 0 ? 0 : 2);
  }

  @override
  bool tick(double seconds) {
    if (stage == InhibitionRunStage.response &&
        _stopAt != null &&
        elapsed + 1e-9 >= _stopAt!) {
      _game.showSsStop();
      _stopAt = null;
    }
    if (elapsed + 1e-9 < _until) return inputUnlocked;
    switch (stage) {
      case InhibitionRunStage.fixation:
        _game.showSsGo();
        stage = InhibitionRunStage.response;
        _until = elapsed + _game.params.goWindowMs / 1000;
        if (_game.isStopTrial) _stopAt = elapsed + _game.params.ssdMs / 1000;
      case InhibitionRunStage.response:
        aimedGate = null;
        _record(_game.timeout()!);
        timeoutStation(null);
      case InhibitionRunStage.feedback:
        if (_game.finished) {
          timeoutStation(finish(_game.accuracy >= inhibitionPassAccuracy));
        } else {
          _trial();
        }
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (_game.press() case final outcome?) _record(outcome);
    return null;
  }

  void _record(InhibitionOutcome outcome) {
    lastOutcome = outcome;
    final good =
        outcome == InhibitionOutcome.hit ||
        outcome == InhibitionOutcome.correctReject;
    emitCue(good ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    final gap = kind == TrialKind.gng ? _game.gngGapMs() : inhibitionFeedbackMs;
    _game.clearStimulus();
    _stopAt = null;
    stage = InhibitionRunStage.feedback;
    _until = elapsed + gap / 1000;
  }
}

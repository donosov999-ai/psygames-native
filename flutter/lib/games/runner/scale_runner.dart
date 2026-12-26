import 'dart:math' as math;

import '../math_slider/model.dart' as source;
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The road is a continuous number line: the x-coordinate at the crossing
/// becomes the estimate. It uses the source scale, snap and accuracy formula.
class ScaleRunner with RunnerCueSource implements LanePilotRun {
  ScaleRunner(this.seed) {
    restart();
  }

  final String seed;
  late final List<source.MathSliderQuestion> questions = List.unmodifiable([
    source.generateTrainingQuestion(seed),
    ...source.generateMathSliderQuestions(seed, 1, source.trialsPerRound),
  ]);
  final _scored = <source.TrialScore>[];
  var _index = 0;
  var _departed = false;
  var _aimed = false;
  double _responseSeconds = 0;
  double _feedbackSeconds = 0;
  source.TrialScore? _last;

  @override
  late RoadCourse course;
  @override
  late RoadState road;
  @override
  RunnerQuestion? get question => null;
  @override
  RoadEvent? get lastAnswer => null;
  @override
  int get possible => 100;
  @override
  int get goal => (source.passAccuracy * possible).ceil();
  @override
  int get score => (accuracy * possible).floor();
  @override
  double get progress => _scored.length / source.trialsPerRound;
  @override
  RunnerPhase get phase => switch (road.status) {
    RoadStatus.ready => RunnerPhase.ready,
    RoadStatus.running => RunnerPhase.running,
    RoadStatus.paused => RunnerPhase.paused,
    RoadStatus.won => RunnerPhase.passed,
    RoadStatus.failed => RunnerPhase.missed,
  };

  source.MathSliderQuestion get current => questions[_index];
  int get trial => _index;
  bool get isTraining => _index == 0;
  bool get canAim => phase == RunnerPhase.running && _feedbackSeconds <= 0;
  bool get canDepart => canAim && _aimed && !_departed;
  bool get isApproaching => _departed;
  source.TrialScore? get feedback => _last;
  List<source.TrialScore> get scored => List.unmodifiable(_scored);
  double get accuracy => _scored.isEmpty
      ? 0
      : _scored.fold(0.0, (sum, s) => sum + s.accuracy) / _scored.length;
  double get aimFraction => (road.target + 1) / 2;
  double get aimValue => source.snapValue(
    current.scale.min + aimFraction * current.scale.width,
    current.scale,
  );

  @override
  void restart() {
    final rows = <RoadRow>[];
    for (final (id, q) in questions.indexed) {
      rows.add(
        RoadRow.of(
          kind: 'scale',
          id: id,
          z: 18 + id * 18,
          min: q.scale.min,
          max: q.scale.max,
          answer: q.answer,
          ticks: q.scale.ticks,
          tolerance: .1,
        ),
      );
    }
    course = RoadCourse(
      levelId: 743,
      seed: 743,
      speed: 8,
      lateralSpeed: 5,
      rows: List.unmodifiable(rows),
    );
    road = roadInitial(course);
    _scored.clear();
    _index = 0;
    _clearEstimate();
    clearCues();
  }

  void _clearEstimate() {
    _last = null;
    _feedbackSeconds = 0;
    _departed = false;
    _aimed = false;
    _responseSeconds = 0;
    final snappedMiddle = source.snapValue(current.midpoint, current.scale);
    road = road.copy()
      ..target =
          (snappedMiddle - current.scale.min) * 2 / current.scale.width - 1;
  }

  void aim(double fraction) {
    if (!canAim || !fraction.isFinite) return;
    final scale = current.scale;
    final value = source.snapValue(
      scale.min + fraction.clamp(0, 1) * scale.width,
      scale,
    );
    road = roadSetTarget(road, (value - scale.min) * 2 / scale.width - 1);
    _aimed = true;
  }

  void depart() {
    if (canDepart) _departed = true;
  }

  @override
  void resume() => road = roadResume(road);
  @override
  void pause() => road = roadPause(road);
  @override
  void choose(int lane) => aim(lane / 2);
  @override
  void steer(int delta) => aim(
    aimFraction + delta * current.scale.keyboardStep / current.scale.width,
  );

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running ||
        seconds <= 0 ||
        !seconds.isFinite ||
        seconds > .8) {
      return;
    }
    if (_feedbackSeconds > 0) {
      _feedbackSeconds -= seconds;
      if (_feedbackSeconds > 0) return;
      if (_index + 1 == questions.length) {
        final passed = accuracy >= source.passAccuracy;
        road.status = passed ? RoadStatus.won : RoadStatus.failed;
        emitCue(passed ? RunnerCueKind.won : RunnerCueKind.lost);
      } else {
        _index++;
        _clearEstimate();
      }
      return;
    }
    _responseSeconds += seconds;
    if (!_departed) {
      final target = road.target;
      final delta = (target - road.x).clamp(
        -seconds * course.lateralSpeed,
        seconds * course.lateralSpeed,
      );
      road = road.copy()..x += delta;
      return;
    }
    final at = road.nextRow;
    road = roadAdvanceFrame(road, math.min(seconds, .25), course);
    if (road.nextRow == at) return;
    final raw = road.events.last.value as num;
    final value = source.snapValue(raw.toDouble(), current.scale);
    final result = source.scoreEstimate(
      current,
      value,
      (_responseSeconds * 1000).round(),
    );
    _last = result;
    if (!isTraining) _scored.add(result);
    _departed = false;
    _feedbackSeconds = source.feedbackDelay.inMilliseconds / 1000;
    emitCue(
      result.outsideTarget
          ? RunnerCueKind.gateWrong
          : RunnerCueKind.gateCorrect,
    );
  }
}

import 'dart:math';

import '../digit_span/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// One crossing enters one digit, but only a whole row is judged. The board
/// shows lettered gates until and during play: digits live in the controls
/// that are revealed after memorisation, not in a preview down the road.
class DigitSpanRunner extends LiveLaneRun
    with RunnerCueSource
    implements RunnerInputGate {
  DigitSpanRunner(this.seed) : super(736) {
    restart();
  }

  final int seed;
  static const _level = 1;
  static const _direction = Direction.forward;
  static final _params = LevelParams.of(_level);
  late Random _random;
  late DigitSpanSession _session;
  List<int> _choices = const [];
  double _preview = 0, _hold = 0;

  @override
  double get firstGate => 20;
  @override
  double get stationGap => 20;
  @override
  double get roadSpeed => 8;

  @override
  int get score => _session.maxSpan;
  @override
  int get goal => _params.startLen;
  @override
  int get possible => 12;
  @override
  double get progress => _session.finished ? 1 : score / possible;
  int get rowLength => _session.seqLen;
  int get enteredCount => _session.entered.length;
  bool? lastRowCorrect;

  bool get isPreview => _preview > 0;
  bool get isHolding => !isPreview && _hold > 0;

  /// A caller cannot retrieve the current answer sequence after its preview.
  List<int> get visibleDigits =>
      isPreview ? List.unmodifiable(_session.sequence) : const [];
  List<int> get visibleChoices => inputUnlocked ? _choices : const [];
  @override
  bool get inputUnlocked => !isPreview && !isHolding;

  void _deal() {
    _session.deal(_random.nextDouble);
    _preview = allAtOnceMs(_session.seqLen, _params.gapMs) / 1000;
    _hold = (dsAfterShowMs + _params.holdMs) / 1000;
  }

  @override
  void resetBoard() {
    _random = Random(seed);
    _session = DigitSpanSession(
      level: _level,
      isPreset: false,
      direction: _direction,
      startLen: _params.startLen,
    );
    lastRowCorrect = null;
    clearCues();
    _deal();
  }

  @override
  RunnerQuestion? nextStation() {
    if (_session.finished) return null;
    final digit = _session.expected[_session.entered.length];
    final correct = _random.nextInt(3);
    final alternates = [
      for (var n = 0; n < 10; n++)
        if (n != digit) n,
    ]..shuffle(_random);
    _choices = List.unmodifiable(
      [...alternates.take(2)]..insert(correct, digit),
    );
    return RunnerQuestion('A / B / C', const ['A', 'B', 'C'], correct);
  }

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || seconds <= 0 || !seconds.isFinite) {
      return;
    }
    if (_preview > 0) {
      _preview = max(0.0, _preview - seconds);
      return;
    }
    if (_hold > 0) {
      _hold = max(0.0, _hold - seconds);
      return;
    }
    super.advance(seconds);
  }

  @override
  void choose(int lane) {
    if (inputUnlocked) super.choose(lane);
  }

  @override
  void steer(int delta) {
    if (inputUnlocked) super.steer(delta);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    _session.enter(_choices[lane]);
    if (!_session.full) return null;
    final match = _session.rowCorrect;
    lastRowCorrect = match;
    emitCue(match ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (_session.submit()) {
      emitCue(_session.passed ? RunnerCueKind.won : RunnerCueKind.lost);
      return _session.passed ? RoadStatus.won : RoadStatus.failed;
    }
    _deal();
    return null;
  }
}

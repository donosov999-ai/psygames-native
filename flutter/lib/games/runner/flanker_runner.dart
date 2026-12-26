import 'dart:math';

import '../flanker/model.dart';
import '../flanker/screen.dart' show flankerPassAccuracy;
import 'pilot_run.dart';

/// Preserves the intro trial generator, preparation, 3-second stimulus
/// window and 80% criterion. This is a steering exercise, not a measurement
/// of the original button-response latency.
class FlankerRunner extends BinaryGateRun {
  FlankerRunner._(this.prompts)
    : super(
        GateLesson(
          id: 738,
          goal: (prompts.length * flankerPassAccuracy).ceil(),
          firstGate: _gateTravel,
          gap: _gateTravel,
          speed: _speed,
          questions: [
            for (final prompt in prompts)
              RunnerQuestion('← →', const [
                '←',
                '—',
                '→',
              ], flankerCorrect(prompt.trial) == FlankerDirection.left ? 0 : 2),
          ],
        ),
      ) {
    _prepare();
  }

  factory FlankerRunner(int seed) {
    final rng = Random(seed);
    return FlankerRunner._(
      List.unmodifiable([
        for (var i = 0; i < params.trials; i++)
          FlankerGame.draw(params, rng.nextDouble),
      ]),
    );
  }

  static final params = FlankerLevel.of(1);
  static const double _speed = 8;
  static final double _gateTravel = params.windowMs / 1000 * _speed;
  final List<FlankerPrompt> prompts;
  double _preparation = 0;

  FlankerTrial? get stimulus =>
      inputUnlocked ? prompts[road.nextRow].trial : null;
  @override
  bool get inputUnlocked => question != null && _preparation <= 0;

  void _prepare() {
    _preparation = question == null ? 0 : prompts[road.nextRow].delayMs / 1000;
  }

  @override
  void restart() {
    super.restart();
    _prepare();
  }

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || seconds <= 0 || !seconds.isFinite) {
      return;
    }
    if (_preparation > 0) {
      _preparation = max(0.0, _preparation - seconds);
      return;
    }
    final before = road.nextRow;
    super.advance(seconds);
    if (before != road.nextRow) _prepare();
  }
}

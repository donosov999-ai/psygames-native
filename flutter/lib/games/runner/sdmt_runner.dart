import '../sdmt/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Each glyph uses the original shuffled legend. The 60-second session is
/// continuous; waiting does not cycle glyphs, nor extend the clock.
class SdmtRunner extends ReactiveLaneRun {
  SdmtRunner(this.seed) : super(753) {
    restart();
  }

  static final params = levelParams(1);
  final int seed;
  var _attempt = 0;
  var _hits = 0;
  var _errors = 0;
  late Rng _rng;
  late List<KeyMap> legend;
  late List<int> digits;
  late KeyMap stimulus;

  int get errors => _errors;
  int get secondsLeft =>
      (params.durationSec - elapsed - 1e-9).ceil().clamp(0, params.durationSec);
  double get accuracy => _hits + _errors == 0 ? 0 : _hits / (_hits + _errors);
  @override
  bool get inputUnlocked => question != null;
  @override
  int get score => _hits;
  @override
  int get goal => params.targetHits;
  @override
  int get possible => goal;
  @override
  double get progress => (elapsed / params.durationSec).clamp(0, 1);

  @override
  void resetBoard() {
    resetClock();
    _hits = 0;
    _errors = 0;
    _rng = createRng('runner-sdmt.$seed.${_attempt++}');
    legend = List.unmodifiable(buildKeymap(params.symbolCount, _rng));
    digits = List.unmodifiable(legend.map((k) => k.digit).toList()..sort());
  }

  @override
  RunnerQuestion nextStation() {
    stimulus = legend[(_rng() * legend.length).floor()];
    return RunnerQuestion(
      '',
      digits.map((d) => '$d').toList(),
      digits.indexOf(stimulus.digit),
    );
  }

  @override
  bool tick(double seconds) {
    if (elapsed + 1e-9 < params.durationSec) return true;
    timeoutStation(finish(score >= goal && accuracy >= sdmtAccuracyToPass));
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (digits[lane] == stimulus.digit) {
      _hits++;
      emitCue(RunnerCueKind.gateCorrect);
    } else {
      _errors++;
      emitCue(RunnerCueKind.gateWrong);
    }
    return null;
  }
}

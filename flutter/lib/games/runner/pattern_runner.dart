import '../pattern/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Retains the ten untimed first-step sequences and the source pass threshold.
/// The road waits at each prompt until the player chooses a gate.
class PatternRunner extends LiveLaneRun with RunnerCueSource {
  PatternRunner(this.seed) : super(742) {
    restart();
  }

  final String seed;
  late List<({Sequence sequence, List<int> choices})> _deck;
  var _questionIndex = 0;
  var _hits = 0;
  var _departed = false;

  @override
  double get firstGate => 18;
  @override
  double get stationGap => 18;
  @override
  double get roadSpeed => 8;
  @override
  int get possible => trialsPerRound;
  @override
  int get goal => (passHitRate * possible).ceil();
  @override
  int get score => _hits;
  @override
  double get progress => _questionIndex / possible;

  Sequence? get current =>
      _questionIndex < possible ? _deck[_questionIndex].sequence : null;

  @override
  void resetBoard() {
    final rng = createRng('runner-pattern.$seed');
    final seen = <String>{};
    final deck = <({Sequence sequence, List<int> choices})>[];
    for (var retries = 0; deck.length < possible; retries++) {
      final row = makeSequence(1, rng);
      if (!seen.add(row.items.join(',')) && retries < possible * 20) continue;
      deck.add((
        sequence: row,
        choices: List.unmodifiable(
          makeOptions(row.answer, rng, count: 3, tail: tailLure(row.items)),
        ),
      ));
    }
    _deck = List.unmodifiable(deck);
    _questionIndex = 0;
    _hits = 0;
    _departed = false;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    _departed = false;
    if (_questionIndex == possible) return null;
    final row = _deck[_questionIndex];
    return RunnerQuestion(
      '${row.sequence.items.map(showNumber).join(' · ')} · ?',
      row.choices.map(showNumber).toList(),
      row.choices.indexOf(row.sequence.answer),
    );
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running || lane < 0 || lane > 2) return;
    _departed = true;
    super.choose(lane);
  }

  @override
  void steer(int delta) =>
      choose((road.target.round() + delta + 1).clamp(0, 2));

  @override
  void advance(double seconds) {
    if (_departed) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final hit = lane == question!.correctLane;
    if (hit) _hits++;
    _questionIndex++;
    emitCue(hit ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (_questionIndex < possible) return null;
    emitCue(score >= goal ? RunnerCueKind.won : RunnerCueKind.lost);
    return score >= goal ? RoadStatus.won : RoadStatus.failed;
  }
}

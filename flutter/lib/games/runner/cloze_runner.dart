import '../../shell/js_compat.dart' show createRng;
import '../cloze/bank.dart';
import '../cloze/model.dart';
import '../languages/json_asset.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

class ClozeRunner extends ReactiveLaneRun {
  ClozeRunner(List<ClozeRound> rounds)
    : rounds = List.unmodifiable(rounds),
      super(752) {
    if (rounds.length != params.rounds ||
        rounds.any(
          (r) => r.options.toSet().length != 4 || !r.options.contains(r.answer),
        )) {
      throw ArgumentError(
        'Cloze needs the complete source deck and its four words',
      );
    }
    restart();
  }

  static final params = clozeLevelParams(1);
  final List<ClozeRound> rounds;
  var _index = 0;
  var _correct = 0;
  var _missed = 0;
  double _opened = 0;
  ClozeRound get current => rounds[_index.clamp(0, rounds.length - 1)];
  int get missed => _missed;
  int get secondsLeft =>
      (params.timeLimitMs / 1000 - (elapsed - _opened) - 1e-9).ceil().clamp(
        0,
        60,
      );

  static Future<List<ClozeRound>> loadRounds(String seed) async {
    const lang = 'en';
    final bank = await loadClozeBank();
    final vocab = [
      for (final e
          in await loadJsonAsset('assets/vocab/translation-vocab.json') as List)
        (e as Map).map((k, v) => MapEntry('$k', '$v')),
    ];
    final rng = createRng('runner-cloze.$seed');
    return buildClozeRounds(
      byLang: {
        lang: clozeOrderPhrases(bank[lang]!, [], params.rounds, rng).ordered,
      },
      rounds: params.rounds,
      bilingual: false,
      pair: const [lang],
      vocab: vocab,
      rng: rng,
    );
  }

  @override
  int get score => _correct;
  @override
  int get possible => rounds.length;
  @override
  int get goal => (possible * clozePassAccuracy).ceil();
  @override
  double get progress => _index / possible;
  @override
  bool get inputUnlocked => question != null;

  @override
  void resetBoard() {
    resetClock();
    _index = 0;
    _correct = 0;
    _missed = 0;
    _opened = 0;
  }

  @override
  RunnerQuestion nextStation() {
    aimedGate = null;
    _opened = elapsed;
    final phrase = current;
    return RunnerQuestion(
      phrase.text,
      phrase.options,
      phrase.options.indexOf(phrase.answer),
    );
  }

  @override
  bool tick(double seconds) {
    if ((elapsed - _opened) * 1000 + 1e-6 < params.timeLimitMs) return true;
    _missed++;
    timeoutStation(_record(false));
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) => _record(lane == question!.correctLane);

  RoadStatus? _record(bool correct) {
    if (correct) _correct++;
    _index++;
    emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    return _index == possible ? finish(score >= goal) : null;
  }
}

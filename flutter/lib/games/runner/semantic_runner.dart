import '../../shell/js_compat.dart' show createRng;
import '../languages/json_asset.dart';
import '../semantic_sort/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Deliver a word to its category. The original first level has two bins
/// and no deadline; the middle carries no answer and the road can wait.
class SemanticRunner extends LiveLaneRun with RunnerCueSource {
  SemanticRunner(this.rounds, {required this.category}) : super(748) {
    if (rounds.length != semanticLevelParams(1).roundsCount) {
      throw ArgumentError('Incomplete semantic round set');
    }
    restart();
  }

  final List<SemanticRound> rounds;
  final String Function(String categoryKey) category;
  var _idx = 0;
  var _hits = 0;
  var _departed = false;

  static Future<List<SemanticRound>> loadRounds(String seed) async {
    final vocab = [
      for (final e
          in await loadJsonAsset('assets/vocab/translation-vocab.json') as List)
        (e as Map).map((key, value) => MapEntry('$key', '$value')),
    ];
    final raw =
        await loadJsonAsset('assets/vocab/semantic-distractors.json') as Map;
    final distractors = {
      for (final entry in raw.entries)
        entry.key.toString(): [for (final word in entry.value as List) '$word'],
    };
    const target = 'en';
    final categories = semanticCategories(vocab, target);
    final pool = <String, Map<String, String>>{};
    for (final word in semanticWordsPool(vocab, categories.cats, const [
      target,
    ])) {
      pool[word[target]!] = word;
    }
    final entries = pool.values.toList();
    final rng = createRng('runner-semantic.$seed');
    for (var i = entries.length - 1; i > 0; i--) {
      final j = (rng() * (i + 1)).floor();
      final held = entries[i];
      entries[i] = entries[j];
      entries[j] = held;
    }
    final params = semanticLevelParams(1);
    return List.unmodifiable(
      buildSemanticRounds(
        picked: entries.take(params.roundsCount).toList(),
        rounds: params.roundsCount,
        cats: categories.cats,
        effCats: params.catsPerRound,
        wordCat: categories.wordCat,
        tgt: target,
        langsByRound: const [],
        bilingual: false,
        distractors: distractors,
        rng: rng,
      ),
    );
  }

  @override
  double get firstGate => 16;
  @override
  double get stationGap => 16;
  @override
  double get roadSpeed => 9;
  @override
  int get possible => rounds.length;
  @override
  int get goal => (possible * semanticPassAccuracy).ceil();
  @override
  int get score => _hits;
  @override
  double get progress => _idx / possible;

  @override
  void resetBoard() {
    _idx = 0;
    _hits = 0;
    _departed = false;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    _departed = false;
    if (_idx >= possible) return null;
    final r = rounds[_idx];
    return RunnerQuestion(r.word, [
      category(r.cats[0]),
      '—',
      category(r.cats[1]),
    ], r.cats.indexOf(r.correctCat) * 2);
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running || (lane != 0 && lane != 2)) return;
    _departed = true;
    super.choose(lane);
  }

  @override
  void steer(int delta) {
    if (delta != 0) choose(delta < 0 ? 0 : 2);
  }

  @override
  void advance(double seconds) {
    if (_departed) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final hit = lane == question!.correctLane;
    if (hit) _hits++;
    _idx++;
    emitCue(hit ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (_idx < possible) return null;
    final passed = score >= goal;
    emitCue(passed ? RunnerCueKind.won : RunnerCueKind.lost);
    return passed ? RoadStatus.won : RoadStatus.failed;
  }
}

import '../languages/json_asset.dart';
import '../lexical_decision/model.dart';
import '../../shell/js_compat.dart' show createRng;
import 'pilot_run.dart';

/// Introductory English lexical-decision deck. A source response window is
/// exactly one row of travel. The middle is a timeout, never a third answer.
class LexicalRunner extends BinaryGateRun {
  LexicalRunner(this.trials, {required String yes, required String no})
    : super(
        GateLesson(
          id: 744,
          goal: (params.trials * ldPassAccuracy).ceil(),
          firstGate: _travel,
          gap: _travel,
          speed: _speed,
          questions: [
            for (final t in trials)
              RunnerQuestion(t.text, [yes, '—', no], t.isWord ? 0 : 2),
          ],
        ),
      );

  static final params = ldLevelParams(1);
  static const _speed = 8.0;
  static final _travel = params.windowMs / 1000 * _speed;
  final List<LdTrial> trials;

  static Future<List<LdTrial>> loadTrials(String seed) async {
    final raw =
        await loadJsonAsset('assets/vocab/translation-vocab.json') as List;
    final vocab = [
      for (final item in raw) (item as Map).map((k, v) => MapEntry('$k', '$v')),
    ];
    final letters = LdLetters.fromJson(
      await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
    );
    final trials = buildLexicalTrials(
      vocab: vocab,
      letters: letters,
      target: 'en',
      second: 'en',
      bilingual: false,
      count: params.trials,
      rng: createRng('runner-lexical.$seed'),
    );
    if (trials.length != params.trials ||
        trials.where((t) => t.isWord).length * 2 != params.trials) {
      throw StateError('Incomplete lexical deck');
    }
    return List.unmodifiable(trials);
  }

  @override
  bool get inputUnlocked => question != null;
}

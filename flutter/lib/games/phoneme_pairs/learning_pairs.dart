import 'dart:math';

import '../languages/json_asset.dart';
import '../languages/learning_profile.dart';
import 'model.dart';

Future<PhData> extendLearningPhonemePairs(PhData original) async {
  final raw =
      await loadJsonAsset('assets/vocab/learning-phoneme-pairs.json') as Map;
  final additions = PhData.fromJson({'pairs': raw});
  return PhData({...original.pairs, ...additions.pairs}, original.pinyin);
}

List<PhTrial> buildLearningPhTrials({
  required List<(String, String)> pool,
  required int count,
  required String language,
  required List<Map<String, String>> vocabulary,
  required LearningStore store,
  required double Function() random,
  String? runId,
}) {
  final byForm = <String, Set<String>>{};
  String form(String word) {
    final normalized = word.toLowerCase().trim();
    return language == 'ar'
        ? normalized.replaceAll(RegExp(r'[\u064b-\u065f\u0670]'), '')
        : normalized;
  }

  for (final row in vocabulary) {
    final id = vocabularyId(row);
    final word = row[language];
    if (word == null || word.isEmpty || id == null) continue;
    byForm.putIfAbsent(form(word), () => {}).add(id);
  }
  final options = <String, List<({String word, String contrast})>>{};
  void add(String word, String contrast) {
    final ids = byForm[form(word)];
    if (ids?.length == 1) {
      options.putIfAbsent(ids!.single, () => []).add((
        word: word,
        contrast: contrast,
      ));
    }
  }

  for (final pair in pool) {
    add(pair.$1, pair.$2);
    add(pair.$2, pair.$1);
  }
  final selected = store
      .select(
        language,
        vocabulary,
        eligible: options.keys.toSet(),
        newLimit: store.newWordLimit(1, 0, runId),
      )
      .take(min(count, dailyWordLimit));
  final focused = <PhTrial>[];
  for (final id in selected) {
    final contrasts = options[id]!;
    final pair = contrasts[(random() * contrasts.length).floor()];
    final flip = random() < 0.5;
    focused.add(
      PhTrial(
        flip ? (pair.contrast, pair.word) : (pair.word, pair.contrast),
        flip ? 1 : 0,
        wordId: id,
      ),
    );
  }
  return [...focused, ...buildPhTrials(pool, count - focused.length, random)];
}

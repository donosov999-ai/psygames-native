import 'dart:math';

import '../languages/json_asset.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_round.dart';
import 'model.dart';

typedef LearningToneBank = ({
  Set<String> eligibleHanzi,
  List<ZhSyllable> courseSyllables,
});

Future<LearningToneBank> loadLearningToneBank() async {
  final data =
      await loadJsonAsset('assets/vocab/learning-tone-hanzi.json') as Map;
  return (
    eligibleHanzi: (data['eligibleHanzi'] as List).cast<String>().toSet(),
    courseSyllables: [
      for (final entry
          in (data['courseSyllables'] as Map<String, dynamic>).entries)
        ZhSyllable(entry.key, entry.value as String),
    ],
  );
}

List<CtTrial> buildLearningToneTrials({
  required Map<int, List<ZhSyllable>> bank,
  required List<Map<String, String>> vocabulary,
  required Set<String> eligibleHanzi,
  List<ZhSyllable> playableCourseSyllables = const [],
  required LearningStore store,
  required CtLevelParams params,
  required double Function() random,
  String? runId,
}) {
  final byHanzi = {
    for (final (tone, syllables) in bank.entries.map(
      (entry) => (entry.key, entry.value),
    ))
      for (final syllable in syllables)
        if (eligibleHanzi.contains(syllable.zh))
          syllable.zh: (tone: tone, syllable: syllable),
    for (final syllable in playableCourseSyllables)
      syllable.zh: (tone: toneOf(syllable.pinyin), syllable: syllable),
  };
  final idsByHanzi = <String, Set<String>>{};
  for (final row in vocabulary) {
    final hanzi = row['zh'];
    final id = vocabularyId(row);
    if (hanzi != null && id != null && byHanzi.containsKey(hanzi)) {
      idsByHanzi.putIfAbsent(hanzi, () => {}).add(id);
    }
  }
  final byId = {
    for (final entry in idsByHanzi.entries)
      if (entry.value.length == 1) entry.value.single: byHanzi[entry.key]!,
  };
  final selected = learningRound(
    store: store,
    game: 'chinese_tones',
    lang: 'zh',
    catalog: vocabulary,
    eligible: byId.keys.toSet(),
    // С запасом: в раунд идёт по одному слову на тон.
    count: dailyWordLimit * 2,
    newLimit: store.newWordLimit(1, 0, runId),
    rng: random,
    practiced: (word) => word.toneRecognized == true,
    fill: false,
  ).ids;
  final tones = <int>{};
  final focused = <CtTrial>[];
  final limit = min(params.trials, 4);
  for (final id in selected) {
    if (focused.length >= limit) break;
    final sample = byId[id]!;
    if (tones.add(sample.tone)) {
      focused.add(
        ctTrialForSyllable(
          sample.syllable,
          sample.tone,
          params.pinyinMode,
          random,
          wordId: id,
        ),
      );
    }
  }
  return [
    ...focused,
    ...buildCtTrials(
      bank,
      params.trials - focused.length,
      params.pinyinMode,
      random,
    ),
  ];
}

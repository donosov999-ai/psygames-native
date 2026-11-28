import 'dart:math';

import '../languages/learning_profile.dart';
import 'model.dart';

typedef LearningSpanRound = ({
  List<String> spoken,
  List<String> grid,
  Map<String, String> cards,
});

LearningSpanRound? dealLearningSpan({
  required List<Map<String, String>> vocabulary,
  required LearningStore store,
  required String language,
  required bool Function(String word) canPlay,
  required int span,
  required double similarShare,
  required double Function() random,
  String? workoutId,
}) {
  final byForm = <String, ({String id, String word})>{};
  final ambiguous = <String>{};
  for (final row in vocabulary) {
    final id = vocabularyId(row);
    final word = row[language]?.trim();
    if (id == null || word == null || word.isEmpty) continue;
    final form = word.toLowerCase();
    final first = byForm.putIfAbsent(form, () => (id: id, word: word));
    if (first.id != id) ambiguous.add(form);
  }
  final forms = {
    for (final entry in byForm.entries)
      if (!ambiguous.contains(entry.key)) entry.value.id: entry.value.word,
  };
  final profile = store.read(language);
  final ranked = store
      .rank(language, vocabulary, profile)
      .where(forms.containsKey)
      .toList();
  final priority = store.select(
    language,
    vocabulary,
    eligible: {
      for (final id in ranked)
        if (canPlay(forms[id]!)) id,
    },
    newLimit: store.newWordLimit(1, 0, workoutId),
  );
  final candidates = {
    ...priority,
    for (final id in ranked)
      if (profile.words.containsKey(id) && canPlay(forms[id]!)) id,
  };
  final count = min(span, min(candidates.length, ranked.length ~/ 2));
  if (count == 0) return null;
  final cards = {for (final id in candidates.take(count)) forms[id]!: id};
  final spoken = lspanShuffle(cards.keys.toList(), random);
  final distractors = lspanPickDistractors(
    [for (final id in ranked) forms[id]!],
    spoken,
    count,
    similarShare,
    random,
  );
  return (
    spoken: spoken,
    grid: lspanShuffle([...spoken, ...distractors], random),
    cards: cards,
  );
}

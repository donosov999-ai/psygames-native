import 'dart:math';

import '../languages/bilingual.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_round.dart';
import 'model.dart';

final _singleWord = RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true);

LdLetters learningLdLetters(LdLetters original) => LdLetters(
  vowels: {
    ...original.vowels,
    'fr': 'aeiouyàâäéèêëîïôöùûü',
    'it': 'aeiouàèéìòù',
    'ar': '',
  },
  consonants: {
    ...original.consonants,
    'fr': 'bcçdfghjklmnpqrstvwxz',
    'it': 'bcdfghjlmnpqrstvwz',
    'ar': 'ابتثجحخدذرزسشصضطظعغفقكلمنهوي',
  },
  devanagari: original.devanagari,
);

List<LdTrial> buildLearningLexicalTrials({
  required LearningStore store,
  required List<Map<String, String>> vocabulary,
  required LdLetters letters,
  required List<String> languages,
  required int count,
  required String? runId,
  required double Function() random,
}) {
  if (count < 2 || languages.isEmpty) return [];
  final pairs = count ~/ 2;
  final byLanguage = <String, List<LdTrial>>{};
  for (final (index, lang) in languages.indexed) {
    final perLanguage =
        pairs ~/ languages.length + (index < pairs % languages.length ? 1 : 0);
    if (perLanguage == 0) continue;
    final byId = <String, String>{};
    final usedForms = <String>{};
    for (final row in vocabulary) {
      final word = row[lang]?.trim();
      final id = vocabularyId(row);
      if (word != null &&
          id != null &&
          _singleWord.hasMatch(word) &&
          usedForms.add(word.toLowerCase())) {
        byId[id] = word;
      }
    }
    final round = learningRound(
      store: store,
      game: 'lexical_decision',
      lang: lang,
      catalog: vocabulary,
      eligible: byId.keys.toSet(),
      count: perLanguage,
      newLimit: store.newWordLimit(languages.length, index, runId),
      rng: random,
      practiced: (word) => word.formRecognized == true,
    );
    final selected = round.ids.take(perLanguage).toList();
    if (selected.isEmpty) continue;

    final pseudo = learningPseudowords(
      byId.values,
      letters,
      lang,
      selected.length,
      random,
    );
    final length = min(selected.length, pseudo.length);
    final trials = [
      for (final id in selected.take(length))
        LdTrial(
          byId[id]!,
          true,
          lang,
          wordId: round.filler.contains(id) ? null : id,
        ),
      for (final word in pseudo.take(length)) LdTrial(word, false, lang),
    ];
    for (var end = trials.length - 1; end > 0; end--) {
      final at = (random() * (end + 1)).floor();
      final last = trials[end];
      trials[end] = trials[at];
      trials[at] = last;
    }
    byLanguage[lang] = trials;
  }

  if (languages.length == 1) return byLanguage[languages.first] ?? const [];
  return [
    for (final item in spreadByRow(byLanguage, count, languages).items)
      item.item,
  ];
}

List<String> learningPseudowords(
  Iterable<String> words,
  LdLetters letters,
  String lang,
  int count,
  double Function() random, {
  Iterable<String>? seeds,
}) {
  final stems = words.where(_singleWord.hasMatch);
  final sources = seeds?.where(_singleWord.hasMatch);
  if (lang == 'ja' || lang == 'ko') {
    return _scriptPseudowords(stems, count, random, sources);
  }
  return ldPseudowords(
    [
      for (final word in stems) {lang: word},
    ],
    letters,
    lang,
    count,
    random,
    seeds: sources,
  );
}

int? _scriptOf(int code) {
  if (code >= 0x3041 && code <= 0x3096) return 0; // Hiragana
  if (code >= 0x30a1 && code <= 0x30fa) return 1; // Katakana
  if (code >= 0x4e00 && code <= 0x9fff) return 2; // Han ideographs
  if (code >= 0xac00 && code <= 0xd7a3) return 3; // Hangul syllables
  return null;
}

List<String> _scriptPseudowords(
  Iterable<String> words,
  int count,
  double Function() random,
  Iterable<String>? seeds,
) {
  final known = words.map((word) => word.toLowerCase()).toSet();
  final pools = List.generate(4, (_) => <int>{});
  for (final word in words) {
    if (seeds == null && word.runes.length < 2) continue;
    for (final rune in word.runes) {
      final script = _scriptOf(rune);
      if (script != null) pools[script].add(rune);
    }
  }
  final stems = <List<int>>[];
  for (final word in seeds ?? words) {
    final runes = word.runes.toList();
    if (runes.length >= 2 && runes.any((code) => _scriptOf(code) != null)) {
      stems.add(runes);
    }
  }
  if (stems.isEmpty) return const [];
  final substitutions = pools.map((pool) => pool.toList()).toList();
  final pseudo = <String>{};
  for (
    var attempt = 0;
    attempt < count * 40 && pseudo.length < count;
    attempt++
  ) {
    final stem = stems[(random() * stems.length).floor()];
    final positions = [
      for (final (index, rune) in stem.indexed)
        if (_scriptOf(rune) != null) index,
    ];
    final position = positions[(random() * positions.length).floor()];
    final pool = substitutions[_scriptOf(stem[position])!];
    if (pool.isEmpty) continue;
    final replaced = [...stem];
    replaced[position] = pool[(random() * pool.length).floor()];
    final candidate = String.fromCharCodes(replaced);
    if (!known.contains(candidate.toLowerCase()) &&
        candidate != String.fromCharCodes(stem)) {
      pseudo.add(candidate);
    }
  }
  return pseudo.toList();
}

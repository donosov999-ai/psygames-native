import 'package:flutter/material.dart' show StringCharacters;

import '../chinese_tones/model.dart';
import '../languages/learning_profile.dart';
import '../lexical_decision/learning_trials.dart';
import '../lexical_decision/model.dart';
import 'model.dart';

final _ordinaryWord = RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true);
final _kana = RegExp(r'^[\u3041-\u3096\u30a1-\u30faー]+$');
final _arabicWord = RegExp(r'^[ابتثجحخدذرزسشصضطظعغفقكلمنهوي]+$');

List<EchoRound> buildLearningEchoRounds({
  required List<Map<String, String>> vocabulary,
  required LearningStore? store,
  required LdLetters letters,
  required EchoLevelParams params,
  required String language,
  required double Function() random,
  List<ZhSyllable> mandarin = const [],
  int? sampleCount,
}) {
  final sharedHanzi = {for (final item in mandarin) item.zh: item};
  final forms = <String, String>{};
  for (final row in vocabulary) {
    final id = vocabularyId(row);
    final word = row[language]?.trim().toLowerCase();
    if (id == null || word == null || !_ordinaryWord.hasMatch(word)) continue;
    if (language == 'zh' && !sharedHanzi.containsKey(word)) continue;
    if (language == 'ja' && !_kana.hasMatch(word)) continue;
    if (language == 'ar' && !_arabicWord.hasMatch(word)) continue;
    if (language != 'zh' && word.characters.length < 2) continue;
    forms[id] = word;
  }

  final eligible = forms.keys.toSet();
  final known = ldRealWords(
    vocabulary,
    language,
  ).map((word) => word.toLowerCase()).toSet();
  // Settings samples use the bundled vocabulary, not the personal queue.
  final ranked = store == null
      ? eligible
      : {
          ...store.select(language, vocabulary, eligible: eligible),
          ...store.rank(
            language,
            vocabulary.where((row) => eligible.contains(vocabularyId(row))),
            store.read(language),
          ),
        };
  final count = sampleCount ?? params.trials;
  if (language == 'zh') {
    return _mandarinRounds(
      [for (final id in ranked) sharedHanzi[forms[id]]!],
      known,
      params,
      random,
      count: count,
    );
  }

  final shortWriting = const {'hi', 'ja', 'ko'}.contains(language);
  final minLength = shortWriting ? params.lenMin ~/ 2 : params.lenMin;
  final maxLength = shortWriting ? params.lenMax ~/ 2 + 1 : params.lenMax;
  final orderedSeeds = [for (final id in ranked) forms[id]!];
  final seeds = {
    ...orderedSeeds.where(
      (word) =>
          word.characters.length >= minLength &&
          word.characters.length <= maxLength,
    ),
    ...orderedSeeds,
  };
  final rounds = <EchoRound>[];
  final extra = <EchoRound>[];
  final useClusters =
      letters.vowels[language]?.isNotEmpty == true &&
      letters.consonants[language]?.isNotEmpty == true;
  var hardLeft = useClusters ? (count * params.hardShare).round() : 0;
  var easyLeft = count - hardLeft;
  final seen = <String>{};
  for (final seed in seeds) {
    if (rounds.length >= count) break;
    final generated = learningPseudowords(
      known,
      letters,
      language,
      3,
      random,
      seeds: [seed],
    );
    for (final candidate in generated) {
      if (rounds.length >= count) break;
      if (language == 'ja' && !_kana.hasMatch(candidate)) continue;
      final word = candidate.toLowerCase();
      if (known.contains(word) || !seen.add(word)) continue;
      final decoys = learningPseudowords(
        known,
        letters,
        language,
        3,
        random,
        seeds: [word],
      ).where((choice) => language != 'ja' || _kana.hasMatch(choice)).toList();
      if (decoys.length < 3) continue;
      final options = [
        word,
        ...decoys,
      ].map((item) => language == 'ar' ? _vocalize(item) : item).toList();
      final answer = options.first;
      _shuffle(options, random);
      final round = EchoRound(answer, options);
      final hard =
          useClusters && maxConsonantCluster(word, language, letters) >= 2;
      if (hard && hardLeft > 0) {
        rounds.add(round);
        hardLeft--;
      } else if (!hard && easyLeft > 0) {
        rounds.add(round);
        easyLeft--;
      } else if (extra.length < count) {
        extra.add(round);
      }
      // Use several different source words when enough are available.
      break;
    }
  }
  return [...rounds, ...extra.take(count - rounds.length)];
}

String _vocalize(String word) {
  final chars = word.runes.map(String.fromCharCode).toList();
  return [
    for (final (index, char) in chars.indexed)
      index + 1 < chars.length &&
              !'اوي'.contains(char) &&
              !'اوي'.contains(chars[index + 1])
          ? '$charَ'
          : char,
  ].join();
}

List<EchoRound> _mandarinRounds(
  List<ZhSyllable> bank,
  Set<String> known,
  EchoLevelParams params,
  double Function() random, {
  required int count,
}) {
  if (bank.isEmpty) return [];
  final length = params.lenMin ~/ 2;
  final nonThird = bank.where((item) => toneOf(item.pinyin) != 3).toList();
  final byTone = <int, List<ZhSyllable>>{};
  for (final item in bank) {
    byTone.putIfAbsent(toneOf(item.pinyin), () => []).add(item);
  }
  final seen = <String>{};
  final rounds = <EchoRound>[];
  for (var i = 0; i < count * 15 && rounds.length < count; i++) {
    final first = bank[i % bank.length];
    final syllables = [first];
    while (syllables.length < length) {
      final pool = toneOf(syllables.last.pinyin) == 3 ? nonThird : bank;
      if (pool.isEmpty) break;
      syllables.add(pool[(random() * pool.length).floor()]);
    }
    if (syllables.length != length) continue;
    final speech = syllables.map((s) => s.zh).join();
    final word = syllables.map((s) => s.pinyin).join(' ');
    if (known.contains(speech) || !seen.add(word)) continue;

    final decoys = <String, String>{};
    for (final (index, syllable) in syllables.indexed) {
      for (final choice in byTone[toneOf(syllable.pinyin)]!) {
        if (choice.pinyin == syllable.pinyin) continue;
        final alternate = [...syllables]..[index] = choice;
        final text = alternate.map((s) => s.zh).join();
        if (!known.contains(text)) {
          decoys.putIfAbsent(
            alternate.map((s) => s.pinyin).join(' '),
            () => text,
          );
        }
      }
    }
    if (decoys.length < 3) continue;
    final distractors = decoys.keys.toList();
    _shuffle(distractors, random);
    final options = [word, ...distractors.take(3)];
    _shuffle(options, random);
    rounds.add(
      EchoRound(
        word,
        options,
        speechByOption: {
          for (final choice in options)
            choice: choice == word ? speech : decoys[choice]!,
        },
      ),
    );
  }
  return rounds;
}

void _shuffle(List<String> options, double Function() random) {
  for (var end = options.length - 1; end > 0; end--) {
    final index = (random() * (end + 1)).floor();
    final last = options[end];
    options[end] = options[index];
    options[index] = last;
  }
}

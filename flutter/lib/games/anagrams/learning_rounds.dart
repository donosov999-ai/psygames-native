import 'dart:math';

import 'package:flutter/material.dart' show StringCharacters;

import '../languages/learning_profile.dart';
import 'model.dart';

typedef LearningAnagram = ({String id, String lang, String word});

final _word = RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true);

String? _eligibleLearningWord(String? value, String lang, int longest) {
  final text = value?.trim();
  if (text == null || !_word.hasMatch(text)) return null;
  final tiles = text.toUpperCase().characters;
  final shortest = const {'ja', 'zh', 'ko'}.contains(lang) ? 2 : 3;
  if (tiles.length < shortest ||
      tiles.length > longest ||
      tiles.toSet().length < 2) {
    return null;
  }
  return text;
}

/// Example from the same vocabulary and word constraints, without selecting
/// or showing anything in the player's study queue.
AnagramRound? learningAnagramPreview({
  required List<Map<String, String>> vocabulary,
  required List<String> languages,
  required String primary,
  required AnagramLevel level,
  required String theme,
  required Map<String, String> wordThemes,
  required Random random,
}) {
  final longest = languages.length == 1 ? level.length : 9;
  final samples = <String>[];
  final themed = <String>[];
  for (final row in vocabulary) {
    if (vocabularyId(row) == null ||
        languages.any(
          (lang) => _eligibleLearningWord(row[lang], lang, longest) == null,
        )) {
      continue;
    }
    final word = row[primary]!.trim().toUpperCase();
    samples.add(word);
    if (row['cat'] == theme || wordThemes[word.toLowerCase()] == theme) {
      themed.add(word);
    }
  }
  final choices = theme != 'all' && themed.isNotEmpty ? themed : samples;
  if (choices.isEmpty) return null;
  final target = choices[random.nextInt(choices.length)];
  return AnagramRound(
    target: target,
    letters: shuffleLearningAnagram(target, random),
  );
}

List<LearningAnagram> learningAnagrams({
  required LearningStore store,
  required List<Map<String, String>> vocabulary,
  required List<String> languages,
  required String primary,
  String? reference,
  required AnagramLevel level,
  required String theme,
  required Map<String, String> wordThemes,
  required String? runId,
}) {
  final byId = <String, List<LearningAnagram>>{};
  final themed = <String>{};
  final longest = languages.length == 1 ? level.length : 9;
  for (final row in vocabulary) {
    final id = vocabularyId(row);
    if (id == null) continue;
    final steps = <LearningAnagram>[];
    for (final lang in languages) {
      final text = _eligibleLearningWord(row[lang], lang, longest);
      if (text == null) break;
      steps.add((id: id, lang: lang, word: text));
    }
    if (steps.length != languages.length) continue;
    byId[id] = steps;
    if (row['cat'] == theme ||
        wordThemes[row[primary]?.toLowerCase()] == theme) {
      themed.add(id);
    }
  }

  final eligible = theme != 'all' && themed.isNotEmpty
      ? themed
      : byId.keys.toSet();
  if (languages.length == 1) {
    return [
      for (final id
          in store
              .select(primary, vocabulary, eligible: eligible)
              .take(level.trials))
        byId[id]!.single,
    ];
  }

  final now = store.now();
  final targets = languages.where((lang) => lang != reference);
  final profiles = {for (final lang in targets) lang: store.read(lang)};
  final quota = {
    for (final lang in targets) lang: profiles[lang]!.availableNew(now),
  };
  var sharedQuota = runId == null ? null : store.remainingInWorkout(runId);
  final candidates = vocabulary.where(
    (row) => eligible.contains(vocabularyId(row)),
  );
  final byLanguage = {
    for (final lang in targets)
      lang: store.rank(lang, candidates, profiles[lang]!).toSet(),
  };
  final ranked = byLanguage[primary]!.where(
    (id) => byLanguage.values.every((ids) => ids.contains(id)),
  );
  bool due(String id) => profiles.values.any((profile) {
    final word = profile.words[id];
    return word != null && word.dueAt <= now.millisecondsSinceEpoch;
  });
  final ordered = [...ranked.where(due), ...ranked.where((id) => !due(id))];
  final rounds = <LearningAnagram>[];
  final total = (level.trials / languages.length).ceil() * languages.length;
  for (final id in ordered) {
    final fresh = [
      for (final lang in targets)
        if (!profiles[lang]!.words.containsKey(id)) lang,
    ];
    if (fresh.isEmpty &&
        !due(id) &&
        profiles.values.every((profile) => profile.words[id]!.mastered)) {
      continue;
    }
    if (fresh.any((lang) => quota[lang]! == 0) ||
        (sharedQuota != null && sharedQuota < fresh.length)) {
      continue;
    }
    rounds.addAll(byId[id]!);
    for (final lang in fresh) {
      quota[lang] = quota[lang]! - 1;
    }
    if (sharedQuota != null) sharedQuota -= fresh.length;
    if (rounds.length == total) break;
  }
  return rounds;
}

List<String> shuffleLearningAnagram(String word, Random random) {
  final letters = word.characters.toList();
  for (var attempt = 0; attempt < 5; attempt++) {
    letters.shuffle(random);
    if (letters.join() != word) return letters;
  }
  final first = letters.first;
  final different = letters.indexWhere((letter) => letter != first);
  if (different > 0) {
    letters[0] = letters[different];
    letters[different] = first;
  }
  return letters;
}

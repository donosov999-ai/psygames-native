import 'dart:async';

import '../languages/fresh_pool.dart';
import '../languages/json_asset.dart';
import '../languages/learning_profile.dart';

const fluencyTopics = [
  'animals',
  'food',
  'nature',
  'home',
  'places',
  'technology',
];

class LearningFluency {
  LearningFluency(this.vocabulary, this.expandedTopics);

  final List<Map<String, String>> vocabulary;
  final Map<String, Set<String>> expandedTopics;

  static Future<LearningFluency> load(
    List<Map<String, String>> vocabulary,
  ) async {
    final data =
        await loadJsonAsset('assets/vocab/learning-fluency-topics.json') as Map;
    return LearningFluency(vocabulary, {
      for (final entry in data.entries)
        entry.key as String: (entry.value as List).cast<String>().toSet(),
    });
  }

  FluencyPractice prepare(
    String language,
    LearningStore store, {
    required double Function() random,
    String? runId,
  }) {
    final byTopic = {
      for (final topic in fluencyTopics) topic: <String, List<String>>{},
    };
    for (final row in vocabulary) {
      final key = row['en'];
      final form = fluencyForm(row[language] ?? '');
      final id = vocabularyId(row);
      if (key == null || form.isEmpty || id == null) continue;
      for (final topic in fluencyTopics) {
        if (row['cat'] == topic ||
            expandedTopics[topic]?.contains(key) == true) {
          byTopic[topic]!.putIfAbsent(form, () => []).add(id);
        }
      }
    }
    final eligible = {
      for (final forms in byTopic.values)
        for (final ids in forms.values)
          if (ids.length == 1) ids.single,
    };
    final selected = store.select(
      language,
      vocabulary,
      eligible: eligible,
      newLimit: store.newWordLimit(1, 0, runId),
    );
    // Темы чередуются. Раньше тему задавало первое слово очереди, а называние слова срок
    // повтора не двигает — и человеку месяцами доставалась одна и та же тема.
    List<String> topicsOf(Iterable<String> ids) => [
      for (final topic in fluencyTopics)
        if (byTopic[topic]!.values.any(
          (forms) => forms.length == 1 && ids.contains(forms.single),
        ))
          topic,
    ];
    final words = store.read(language).words;
    final pool = 'language_fluency_topic_$language';
    final seen = readSeen(store.state, pool);
    // Впереди темы с изучаемыми словами, которые здесь ещё не называли.
    final waiting = [
      for (final topic in topicsOf({
        for (final id in selected)
          if (words[id] case final word? when word.formRecognized != true) id,
      }))
        if (!seen.contains(topic)) topic,
    ];
    final withWords = topicsOf(selected.toSet());
    final next = pickFreshWeb(
      waiting.isNotEmpty
          ? waiting
          : withWords.isEmpty
          ? fluencyTopics
          : withWords,
      1,
      seen,
      (topic) => topic,
      random,
    );
    unawaited(writeSeen(store.state, pool, next.seen));
    final topic = next.picked.single;
    return FluencyPractice(topic, byTopic[topic]!, selected.toSet());
  }
}

class FluencyPractice {
  const FluencyPractice(this.topic, this.forms, this.selected);

  final String topic;
  final Map<String, List<String>> forms;
  final Set<String> selected;

  bool accepts(String word) => forms.containsKey(fluencyForm(word));

  String? unambiguousCard(String word) {
    final matches = forms[fluencyForm(word)];
    return matches?.length == 1 ? matches!.single : null;
  }
}

String fluencyForm(String word) =>
    word.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

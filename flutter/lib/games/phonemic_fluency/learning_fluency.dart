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
    final topic = selected.isEmpty
        ? fluencyTopics.first
        : fluencyTopics.firstWhere(
            (topic) => byTopic[topic]!.values.any(
              (ids) => ids.length == 1 && ids.single == selected.first,
            ),
          );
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

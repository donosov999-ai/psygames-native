import '../languages/json_asset.dart';
import '../languages/learning_profile.dart';

class LearningStory {
  LearningStory({
    required this.language,
    required this.text,
    required this.readSeconds,
    required Map<String, List<String>> forms,
  }) : examples = [for (final options in forms.values) options.first],
       _answers = {
         for (final entry in forms.entries)
           entry.key: RegExp(
             _answerPattern(language, entry.value),
             unicode: true,
             caseSensitive: false,
           ),
       };

  final String language;
  final String text;
  final int readSeconds;
  final List<String> examples;
  final Map<String, RegExp> _answers;

  Iterable<String> get ids => _answers.keys;

  Set<String> matches(String answer) {
    final text = answer.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (language == 'ja' || language == 'zh') {
      final spans = [
        for (final item in _answers.entries)
          for (final match in item.value.allMatches(text))
            (id: item.key, start: match.start, end: match.end),
      ]..sort((a, b) => (b.end - b.start).compareTo(a.end - a.start));
      final selected = <({String id, int start, int end})>[];
      for (final span in spans) {
        if (!selected.any(
          (other) => span.start < other.end && other.start < span.end,
        )) {
          selected.add(span);
        }
      }
      return selected.map((span) => span.id).toSet();
    }
    return {
      for (final item in _answers.entries)
        if (item.value.hasMatch(text)) item.key,
    };
  }

  static Future<Map<String, List<LearningStory>>> load(
    List<Map<String, String>> vocabulary,
  ) async {
    final data =
        await loadJsonAsset('assets/vocab/learning-stories.json') as Map;
    final byHeadword = {for (final row in vocabulary) row['en']: row};

    LearningStory story(String language, Map row) {
      final items = (row['items'] as Map).cast<String, String>();
      return LearningStory(
        language: language,
        text: row['text'] as String,
        readSeconds: row['readSeconds'] as int,
        forms: {
          for (final entry in items.entries)
            'v:${entry.key}': {
              entry.value,
              byHeadword[entry.key]![language]!,
            }.toList(),
        },
      );
    }

    return {
      for (final entry in data.entries)
        entry.key as String: [
          for (final row in (entry.value as List).cast<Map>())
            story(entry.key as String, row),
        ],
    };
  }
}

String _answerPattern(String language, List<String> forms) {
  final alternatives = forms.map(RegExp.escape).join('|');
  if (language == 'ja' || language == 'zh') return '(?:$alternatives)';
  const edge = r'[^\p{L}\p{M}]';
  final prefix = language == 'ar' ? '(?:[وف])?' : '';
  final suffix = language == 'ko'
      ? '(?:에게서|에게|에서|으로|처럼|까지|한테|은|는|이|가|을|를|에|로|와|과|도|만|의)?'
      : '';
  return '(?:^|$edge)$prefix(?:$alternatives)$suffix(?:\$|$edge)';
}

({LearningStory story, List<String> cards}) selectLearningStory(
  List<LearningStory> stories,
  LearningStore store,
  List<Map<String, String>> vocabulary,
  double Function() random, {
  String? runId,
}) {
  final language = stories.first.language;
  final eligible = stories.expand((story) => story.ids).toSet();
  final ordered = store
      .select(
        language,
        vocabulary,
        eligible: eligible,
        newLimit: store.newWordLimit(1, 0, runId),
      )
      .take(activeWordLimit + dailyWordLimit)
      .toList();
  var highest = -1;
  final choices = <LearningStory>[];
  for (final story in stories) {
    final ids = story.ids.toSet();
    var score = 0;
    for (final (index, id) in ordered.indexed) {
      if (ids.contains(id)) score += 1 << (ordered.length - index - 1);
    }
    if (score > highest) {
      highest = score;
      choices.clear();
    }
    if (score == highest) choices.add(story);
  }
  final story = choices[(random() * choices.length).floor()];
  return (story: story, cards: ordered.where(story.ids.contains).toList());
}

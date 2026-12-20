import 'dart:math';

import '../../anagrams/learning_rounds.dart';
import '../bilingual.dart';
import '../json_asset.dart';

enum TrailMode {
  vocabulary('vocab-srs', 'vocabSrs'),
  sorting('semantic-sort', 'semanticSort'),
  anagrams('anagrams', 'anagrams'),
  lexical('lexical-decision', 'lexicalDecision'),
  cloze('cloze', 'cloze');

  const TrailMode(this.id, this.title);
  final String id;
  final String title;

  static TrailMode byId(String id) =>
      values.firstWhere((mode) => mode.id == id);
}

class TrailStage {
  TrailStage(this.key, this.block, this.data)
    : mode = TrailMode.byId(key.split('/').first);
  final String key;
  final int block;
  final TrailMode mode;
  final Map<String, dynamic> data;
}

class TrailPrompt {
  const TrailPrompt({
    required this.text,
    required this.answer,
    required this.options,
    this.translation,
    this.spoken,
    this.cardId,
    this.language,
  });

  factory TrailPrompt.fromJson(Map<String, dynamic> json) => TrailPrompt(
    text: json['text'] as String,
    answer: json['answer'] as String,
    options: (json['options'] as List).cast<String>(),
    translation: json['translation'] as String?,
    spoken: json['spoken'] as String?,
    cardId: json['cardId'] as String?,
    language: json['language'] as String?,
  );

  final String text;
  final String answer;
  final List<String> options;
  final String? translation;
  final String? spoken;
  final String? cardId;
  final String? language;

  Map<String, Object?> toJson() => {
    'text': text,
    'answer': answer,
    'options': options,
    'translation': translation,
    'spoken': spoken,
    'cardId': cardId,
    'language': ?language,
  };
}

class LanguageTrailCourse {
  LanguageTrailCourse.fromJson(
    Map<String, dynamic> bank,
    Map<String, dynamic> map,
    List<dynamic> vocabulary,
  ) : targets = (bank['targets'] as List).cast<String>(),
      _vocabulary = {
        for (final row in vocabulary.cast<Map<String, dynamic>>())
          row['en'] as String: row.cast<String, String>(),
      } {
    final byKey = <String, Map<String, dynamic>>{
      for (final bucket in (bank['modes'] as Map<String, dynamic>).entries)
        for (final row in (bucket.value as List).cast<Map<String, dynamic>>())
          '${bucket.key}/regular/${row['id']}': row,
    };
    stages = [
      for (final row in (map['stages'] as List).cast<Map<String, dynamic>>())
        TrailStage(
          row['key'] as String,
          row['block'] as int,
          byKey[row['key']] ??
              (throw StateError('Unknown stage ${row['key']}')),
        ),
    ];
  }

  static Future<LanguageTrailCourse> load() async =>
      LanguageTrailCourse.fromJson(
        await loadJsonAsset('assets/vocab/language-trail-levels.json')
            as Map<String, dynamic>,
        await loadJsonAsset('assets/levels/language-trail.json')
            as Map<String, dynamic>,
        await loadJsonAsset('assets/vocab/translation-vocab.json') as List,
      );

  final List<String> targets;
  final Map<String, Map<String, String>> _vocabulary;
  late final List<TrailStage> stages;
  List<Map<String, String>> get vocabulary => _vocabulary.values.toList();

  List<TrailPrompt> prompts(TrailStage stage, String target, String base) {
    final words = (stage.data['words'] as List).cast<String>();
    final text = {for (final word in words) word: _vocabulary[word]![target]!};
    final translation = {
      for (final word in words) word: _vocabulary[word]![base]!,
    };
    final random = Random(
      (stage.key + target + base).codeUnits.fold<int>(
        0,
        (a, b) => (a * 31 + b) & 0x7fffffff,
      ),
    );
    return switch (stage.mode) {
      TrailMode.vocabulary => [
        for (final word in words)
          TrailPrompt(
            text: text[word]!,
            answer: translation[word]!,
            options: [
              translation[word]!,
              ...words
                  .where((other) => other != word)
                  .take(3)
                  .map((other) => translation[other]!),
            ]..shuffle(random),
            spoken: text[word],
            cardId: 'v:$word',
          ),
      ],
      TrailMode.sorting => [
        for (final word in words)
          TrailPrompt(
            text: text[word]!,
            answer: (stage.data['drinks'] as List).contains(word)
                ? 'goodsSet_drinks'
                : 'goodsSet_food',
            options: const ['goodsSet_food', 'goodsSet_drinks'],
            translation: translation[word],
            spoken: text[word],
          ),
      ],
      TrailMode.anagrams => [
        for (final word in words)
          TrailPrompt(
            text: translation[word]!,
            answer: text[word]!.toUpperCase(),
            options: shuffleLearningAnagram(text[word]!.toUpperCase(), random),
          ),
      ],
      TrailMode.lexical => ([
        for (final word in words)
          TrailPrompt(
            text: text[word]!,
            answer: 'ldWordBtn',
            options: const ['ldWordBtn', 'ldNonwordBtn'],
            spoken: text[word],
          ),
        for (final fake
            in (stage.data['pseudowords'][target] as List).cast<String>())
          TrailPrompt(
            text: fake,
            answer: 'ldNonwordBtn',
            options: const ['ldWordBtn', 'ldNonwordBtn'],
          ),
      ]..shuffle(random)),
      TrailMode.cloze => [
        for (final word in words)
          TrailPrompt(
            text: stage.data['sentences'][word][target] as String,
            spoken: (stage.data['sentences'][word][target] as String)
                .replaceFirst('___', '…'),
            answer: text[word]!,
            options: [
              text[word]!,
              for (final other in stage.data['options'][word] as List)
                text[other]!,
            ]..shuffle(random),
          ),
      ],
    };
  }

  List<TrailPrompt> bilingualPrompts(
    TrailStage stage,
    String target,
    String second,
    String base,
  ) {
    if ({target, second, base}.length != 3) {
      throw ArgumentError('Bilingual languages must be distinct');
    }
    TrailPrompt localize(TrailPrompt prompt, String language) => TrailPrompt(
      text: prompt.text,
      answer: prompt.answer,
      options: prompt.options,
      translation: prompt.translation,
      spoken: prompt.spoken,
      cardId: prompt.cardId,
      language: language,
    );
    final byLanguage = {
      target: [
        for (final prompt in prompts(stage, target, base))
          localize(prompt, target),
      ],
      second: [
        for (final prompt in prompts(stage, second, base))
          localize(prompt, second),
      ],
    };
    final count = byLanguage.values.fold<int>(
      0,
      (total, prompts) => total + prompts.length,
    );
    return [
      for (final entry in spreadByRow(byLanguage, count, [
        target,
        second,
      ]).items)
        entry.item,
    ];
  }
}

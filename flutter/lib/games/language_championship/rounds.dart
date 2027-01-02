import 'package:flutter/foundation.dart';

import '../languages/json_asset.dart';

typedef Gloss = Map<String, String>;

String localizedGloss(Gloss gloss, String locale) =>
    gloss[locale] ?? gloss[locale.split('-').first] ?? gloss['en']!;

class RuleRound {
  const RuleRound(
    this.prompt,
    this.tokens,
    this.answer,
    this.examples,
    this.rule,
  );

  final Gloss prompt;
  final List<String> tokens;
  final List<String> answer;
  final List<({Gloss meaning, String form})> examples;
  final Gloss rule;
}

enum Relation { inside, apart, overlap, same }

class MeaningRound {
  const MeaningRound(this.a, this.b, this.answer, this.choices);

  final Gloss a;
  final Gloss b;
  final Relation answer;
  final List<Relation> choices;
}

/// Authored examples and their glosses are data, not interface strings. The
/// player and the lesson use the same rules, choices and localized examples.
class LanguageChampionshipContent {
  const LanguageChampionshipContent._(this.rules, this.meanings);

  final List<RuleRound> rules;
  final List<MeaningRound> meanings;

  static LanguageChampionshipContent? _loaded;
  static Future<LanguageChampionshipContent>? _pending;

  static Future<LanguageChampionshipContent> load() {
    if (_loaded case final content?) return SynchronousFuture(content);
    return _pending ??= _load();
  }

  static Future<LanguageChampionshipContent> _load() async {
    try {
      return _loaded = await _read();
    } finally {
      _pending = null;
    }
  }

  static Future<LanguageChampionshipContent> _read() async {
    final root = await loadJsonAsset(
      'assets/championship_content/language.json',
    ) as Map<String, dynamic>;
    if (root['version'] != 1) {
      throw const FormatException('Unknown language championship content');
    }
    final glosses = (root['glosses'] as Map).map((key, value) {
      final gloss = (value as Map).cast<String, String>();
      if (gloss['ru']?.isNotEmpty != true || gloss['en']?.isNotEmpty != true) {
        throw FormatException('Missing gloss: $key');
      }
      return MapEntry(key as String, Map<String, String>.unmodifiable(gloss));
    });
    Gloss gloss(Map row, String field) {
      final text = glosses[row[field]];
      if (text == null) throw FormatException('Unknown gloss: ${row[field]}');
      return text;
    }

    Relation relation(Object? value) => Relation.values.byName(value as String);
    final rules = (root['rules'] as List).cast<Map>();
    final meanings = (root['meanings'] as List).cast<Map>();
    if (rules.isEmpty || meanings.isEmpty) {
      throw const FormatException('Empty language championship course');
    }
    return LanguageChampionshipContent._(
      List.unmodifiable([
        for (final row in rules)
          RuleRound(
            gloss(row, 'prompt'),
            (row['tokens'] as List).cast<String>(),
            (row['answer'] as List).cast<String>(),
            [
              for (final example in (row['examples'] as List).cast<Map>())
                (
                  meaning: gloss(example, 'meaning'),
                  form: example['form'] as String,
                ),
            ],
            gloss(row, 'rule'),
          ),
      ]),
      List.unmodifiable([
        for (final row in meanings)
          MeaningRound(
            gloss(row, 'a'),
            gloss(row, 'b'),
            relation(row['answer']),
            (row['choices'] as List).map(relation).toList(growable: false),
          ),
      ]),
    );
  }
}

enum Scene {
  redCup,
  blueCup,
  redBowl,
  blueBowl,
  trainRain,
  trainSun,
  busRain,
  busSun,
  catUnder,
  catOn,
  dogUnder,
  dogOn,
}

class SceneRound {
  const SceneRound(this.phrase, this.answer, this.choices);
  final String phrase;
  final Scene answer;
  final List<Scene> choices;
}

const sceneRounds = {
  'en': [
    SceneRound('Please give me the red cup.', Scene.redCup, [
      Scene.blueCup,
      Scene.redCup,
      Scene.redBowl,
    ]),
    SceneRound('I put the blue bowl on the table.', Scene.blueBowl, [
      Scene.blueBowl,
      Scene.blueCup,
      Scene.redBowl,
    ]),
    SceneRound('The bus is waiting in the rain.', Scene.busRain, [
      Scene.trainRain,
      Scene.busSun,
      Scene.busRain,
    ]),
    SceneRound('The cat is under the chair.', Scene.catUnder, [
      Scene.catOn,
      Scene.dogUnder,
      Scene.catUnder,
    ]),
  ],
  'de': [
    SceneRound('Ich nehme die blaue Tasse.', Scene.blueCup, [
      Scene.blueBowl,
      Scene.redCup,
      Scene.blueCup,
    ]),
    SceneRound('Die rote Schüssel steht auf dem Tisch.', Scene.redBowl, [
      Scene.redCup,
      Scene.redBowl,
      Scene.blueBowl,
    ]),
    SceneRound('Die Sonne scheint, und der Zug fährt los.', Scene.trainSun, [
      Scene.trainSun,
      Scene.busSun,
      Scene.trainRain,
    ]),
    SceneRound('Der Hund ist unter dem Stuhl.', Scene.dogUnder, [
      Scene.catUnder,
      Scene.dogUnder,
      Scene.dogOn,
    ]),
  ],
  'es': [
    SceneRound('La taza roja está en la mesa.', Scene.redCup, [
      Scene.redBowl,
      Scene.blueCup,
      Scene.redCup,
    ]),
    SceneRound('Quiero el cuenco azul.', Scene.blueBowl, [
      Scene.redBowl,
      Scene.blueBowl,
      Scene.blueCup,
    ]),
    SceneRound('Llueve y el tren llega a la estación.', Scene.trainRain, [
      Scene.trainSun,
      Scene.trainRain,
      Scene.busRain,
    ]),
    SceneRound('El perro está encima de la silla.', Scene.dogOn, [
      Scene.dogOn,
      Scene.catOn,
      Scene.dogUnder,
    ]),
  ],
};

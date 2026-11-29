import 'dart:math';

import 'json_asset.dart';
import 'learning_course.dart';
import 'learning_profile.dart' show vocabularyId;

const placementItemsPerBand = 8;
const placementPassCount = 6;

class PlacementQuestion {
  const PlacementQuestion(
    this.id,
    this.word,
    this.answer,
    this.options, {
    this.hint,
  });
  final String id;
  final String word;
  final String answer;
  final List<String> options;
  final String? hint;
}

/// Local translation-recognition check against the actual teaching catalog.
/// Sampling spans its frequency bands. It has no external proficiency scale.
class PlacementCheck {
  PlacementCheck._(this._bands);

  final List<List<PlacementQuestion>> _bands;
  final List<int> rightPerBand = [];
  int _band = 0;
  int _index = 0;
  int _correct = 0;
  int? recommendation;

  int get band => _band;
  int get number => _index + 1;
  int get bandCount => _bands.length;
  PlacementQuestion get question => _bands[_band][_index];

  bool answer(String? choice) {
    if (recommendation != null) return true;
    if (choice != null &&
        (question.hint == null
            ? choice == question.answer
            : _surface(choice) == _surface(question.answer))) {
      _correct++;
    }
    if (_index + 1 < placementItemsPerBand) {
      _index++;
      return false;
    }
    rightPerBand.add(_correct);
    if (_correct < placementPassCount || _band + 1 == _bands.length) {
      recommendation = _band;
      return true;
    }
    _band++;
    _index = 0;
    _correct = 0;
    return false;
  }

  static Future<PlacementCheck> fromOpenVlt({Random? random}) async {
    final json =
        await loadJsonAsset('assets/vocab/openvlt-context-items.json') as Map;
    final all = (json['items'] as List).cast<Map>();
    final rng = random ?? Random();
    final groups = <List<PlacementQuestion>>[];
    // Sample each published difficulty represented in the teaching group.
    // This is not the publisher's Rasch scale or test form.
    for (final levels in const [
      ['A0', 'A1'],
      ['A2'],
      ['B1'],
      ['B2'],
    ]) {
      final questions = <PlacementQuestion>[];
      for (final level in levels) {
        final rows = all.where((row) => row['level'] == level).toList()
          ..shuffle(rng);
        final quota = placementItemsPerBand ~/ levels.length;
        if (rows.length < quota) {
          throw FormatException('Incomplete OpenVLT band: $level');
        }
        for (final row in rows.take(quota)) {
          questions.add(
            PlacementQuestion(
              'openvlt:${row['id']}',
              row['sentence'] as String,
              row['answer'] as String,
              const [],
              hint: row['hint'] as String,
            ),
          );
        }
      }
      groups.add(questions..shuffle(rng));
    }
    return PlacementCheck._(groups);
  }

  static PlacementCheck? build({
    required LearningCourse course,
    required Iterable<Map<String, String>> vocabulary,
    required String language,
    required String anchor,
    Random? random,
  }) {
    final groups = course.bands[language];
    if (groups == null || anchor == language) return null;
    final rng = random ?? Random();
    final words = <String, Map<String, String>>{};
    final meaningsBySurface = <String, Set<String>>{};
    for (final entry in vocabulary) {
      final id = vocabularyId(entry);
      final word = entry[language]?.trim() ?? '';
      final answer = entry[anchor]?.trim() ?? '';
      if (id == null || word.isEmpty || answer.isEmpty) continue;
      words[id] = entry;
      (meaningsBySurface[_surface(word)] ??= {}).add(_surface(answer));
    }

    final used = <String>{};
    final questions = <List<PlacementQuestion>>[];
    for (final group in groups) {
      final pool = [
        for (final id in group)
          if (words[id] != null) words[id]!,
      ];
      final candidates = [
        for (final entry in pool)
          if (meaningsBySurface[_surface(entry[language]!)]!.length == 1 &&
              _surface(entry[language]!) != _surface(entry[anchor]!))
            entry,
      ];
      final band = <PlacementQuestion>[];
      for (var slice = 0; slice < placementItemsPerBand; slice++) {
        final start = slice * candidates.length ~/ placementItemsPerBand;
        final end = (slice + 1) * candidates.length ~/ placementItemsPerBand;
        final chunk = candidates.sublist(start, end)..shuffle(rng);
        for (final entry in chunk) {
          final word = entry[language]!.trim();
          final answer = entry[anchor]!.trim();
          if (used.contains(_surface(word))) continue;
          final options = _answers(entry, pool, language, anchor, rng);
          if (options.length < 4) continue;
          used.add(_surface(word));
          band.add(
            PlacementQuestion(vocabularyId(entry)!, word, answer, options),
          );
          break;
        }
      }
      if (band.length != placementItemsPerBand) return null;
      band.shuffle(rng);
      questions.add(band);
    }
    return PlacementCheck._(questions);
  }

  static List<String> _answers(
    Map<String, String> entry,
    List<Map<String, String>> pool,
    String lang,
    String anchor,
    Random random,
  ) {
    final word = _surface(entry[lang]!);
    final answer = entry[anchor]!.trim();
    final alternatives = [...pool]..shuffle(random);
    final category = entry['cat'];
    final ordered = category == null
        ? alternatives
        : [
            ...alternatives.where((row) => row['cat'] == category),
            ...alternatives.where((row) => row['cat'] != category),
          ];
    final options = <String, String>{_surface(answer): answer};
    for (final candidate in ordered) {
      if (options.length == 4) break;
      final translation = candidate[anchor]!.trim();
      if (_surface(candidate[lang]!) == word || _surface(translation) == word) {
        continue;
      }
      options.putIfAbsent(_surface(translation), () => translation);
    }
    return options.values.toList()..shuffle(random);
  }
}

String _surface(String value) => value.trim().toLowerCase();

import '../../languages/trail/course.dart';

/// A published language-trail anagram, with its original key and language pair.
///
/// The exercise is authored for the trail. A classic anagram level number is
/// not an identity for these words, hints, or their acceptance rules.
class AnagramTrailSource {
  AnagramTrailSource._(
    this.stage,
    this.baseLanguage,
    this.targetLanguage,
    this.secondLanguage,
  );

  final TrailStage stage;
  final String baseLanguage;
  final String targetLanguage;
  final String? secondLanguage;

  String get trailTaskId => stage.key;
  String get gameId => 'anagrams';
  String get modeId => 'language-trail-anagrams';

  /// No standalone level has been proven to be this exact exercise.
  String? get sourceLevelId => null;
  bool get trailOnly => true;

  List<TrailPrompt> prompts(LanguageTrailCourse course) {
    final second = secondLanguage;
    return second == null
        ? course.prompts(stage, targetLanguage, baseLanguage)
        : course.bilingualPrompts(stage, targetLanguage, second, baseLanguage);
  }
}

/// Selects existing published exercises; it does not construct a trail or write
/// progress. The shared shell's eventual source contract owns credit decisions.
List<AnagramTrailSource> publishedAnagramSources(
  LanguageTrailCourse course, {
  required String baseLanguage,
  required String targetLanguage,
  String? secondLanguage,
}) {
  if (baseLanguage == targetLanguage ||
      !course.targets.contains(targetLanguage)) {
    throw ArgumentError('Unsupported or identical language pair');
  }
  if (secondLanguage != null &&
      (secondLanguage == baseLanguage ||
          secondLanguage == targetLanguage ||
          !course.targets.contains(secondLanguage))) {
    throw ArgumentError('Unsupported or identical second language');
  }
  final stages = course.stages.where(
    (stage) => stage.mode == TrailMode.anagrams,
  );
  final vocabulary = {for (final row in course.vocabulary) row['en']: row};
  for (final stage in stages) {
    for (final word in stage.data['words'] as List) {
      final row = vocabulary[word];
      if (row == null ||
          row[baseLanguage] == null ||
          row[targetLanguage] == null ||
          (secondLanguage != null && row[secondLanguage] == null)) {
        throw ArgumentError('Language pair lacks a translation for $word');
      }
    }
  }
  return List.unmodifiable([
    for (final stage in stages)
      AnagramTrailSource._(stage, baseLanguage, targetLanguage, secondLanguage),
  ]);
}

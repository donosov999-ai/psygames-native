import '../../../shell/shared_state.dart';
import '../word_bank.dart';
import 'course.dart';
import 'progress.dart';
import 'words_steps.dart';

enum LanguageSourceHub { words, hearing }

enum LanguageCreditLimit {
  separateFixedLesson,
  srsQueueAndLessonDiffer,
  differentPhonemeDeal,
  rhythmStarsHaveNoMode,
}

/// For the common generator. [id] comes from the owning catalog; never use
/// the row position. A null [sourceLevelId] means a standalone victory cannot
/// be read or written for this entry on the current source revision.
typedef LanguageTrailSource = ({
  LanguageSourceHub hub,
  String id,
  String aggregateTaskId,
  String route,
  String gameId,
  String modeId,
  String version,
  String? sourceLevelId,
  String? candidateSourceLevelId,
  int? launchLevel,
  String? seed,
  String? course,
  String? baseLanguage,
  String? targetLanguage,
  LanguageCreditLimit limit,
});

/// Structural input from Memory and Hearing's sectionTrailSource adapter.
typedef HearingTrailSource = ({
  String trailTaskId,
  String route,
  ({
    String gameId,
    String modeId,
    int sourceLevelId,
    String sourceVersion,
    String seed,
  })
  identity,
  bool shared,
});

const _wordGames = {
  TrailMode.vocabulary: ('vocab_srs', 'recognize'),
  TrailMode.sorting: ('semantic_sort', 'market-sort'),
  TrailMode.anagrams: ('anagrams', 'language-trail-anagrams'),
  TrailMode.lexical: ('lexical_decision', 'word'),
  TrailMode.cloze: ('cloze', 'choices'),
};

/// An inventory projection for the shared generator. This does not place
/// entries on a map, read user progress or apply credit.
List<LanguageTrailSource> languageTrailSources({
  required LanguageTrailCourse words,
  required List<HearingTrailSource> hearing,
  required String baseLanguage,
  required String targetLanguage,
}) {
  if (baseLanguage == targetLanguage ||
      !words.targets.contains(targetLanguage) ||
      !wordBankLanguages.contains(baseLanguage)) {
    throw ArgumentError(
      'Invalid language trail pair: $baseLanguage → $targetLanguage',
    );
  }

  final sources = <LanguageTrailSource>[
    for (final stage in words.stages)
      (
        hub: LanguageSourceHub.words,
        id: stage.key,
        aggregateTaskId: 'language-course/${stage.key}',
        route: wordCourseGameRoute(
          stage,
          base: baseLanguage,
          target: targetLanguage,
        ),
        gameId: _wordGames[stage.mode]!.$1,
        modeId: _wordGames[stage.mode]!.$2,
        version: 'language-trail-v1',
        sourceLevelId: null,
        candidateSourceLevelId: null,
        launchLevel: null,
        seed: null,
        course: 'language-trail',
        baseLanguage: baseLanguage,
        targetLanguage: targetLanguage,
        limit: stage.mode == TrailMode.vocabulary
            ? LanguageCreditLimit.srsQueueAndLessonDiffer
            : LanguageCreditLimit.separateFixedLesson,
      ),
    for (final step in hearing) _hearingSource(step),
  ];
  final keys = <(LanguageSourceHub, String)>{};
  for (final source in sources) {
    if (!keys.add((source.hub, source.id))) {
      throw FormatException('Duplicate source: ${source.id}');
    }
  }
  return List.unmodifiable(sources);
}

LanguageTrailSource _hearingSource(HearingTrailSource source) {
  final identity = source.identity;
  final phonemes = switch (identity.gameId) {
    'phoneme_pairs' => true,
    'rhythm_pitch' => false,
    _ => throw FormatException('Unknown hearing game: ${identity.gameId}'),
  };
  return (
    hub: LanguageSourceHub.hearing,
    id: source.trailTaskId,
    aggregateTaskId: source.trailTaskId,
    route: source.route,
    gameId: identity.gameId,
    modeId: identity.modeId,
    version: identity.sourceVersion,
    sourceLevelId: null,
    // Same native board is a candidate. Mode-blind legacy stars cannot
    // certify which board was won, so shell must keep source null for now.
    candidateSourceLevelId: source.shared ? '${identity.sourceLevelId}' : null,
    launchLevel: identity.sourceLevelId,
    seed: identity.seed,
    course: null,
    baseLanguage: null,
    targetLanguage: phonemes ? identity.modeId : null,
    limit: phonemes
        ? LanguageCreditLimit.differentPhonemeDeal
        : LanguageCreditLimit.rhythmStarsHaveNoMode,
  );
}

/// Read an existing fixed lesson award. Standalone course and hearing stars
/// deliberately never stand in for this ledger.
int? readFixedLanguageLessonStars(
  SharedState state,
  LanguageTrailSource source,
  String profile,
) {
  if (source.hub != LanguageSourceHub.words ||
      source.baseLanguage == null ||
      source.targetLanguage == null) {
    return null;
  }
  final key = LanguageTrailProgress.keyFor(
    profile,
    source.baseLanguage!,
    source.targetLanguage!,
  );
  final stars = LanguageTrailProgress.read(state, key).stars[source.id];
  return stars != null && stars >= 1 && stars <= 3 ? stars : null;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/progress.dart';
import 'package:psygames_flutter/games/languages/trail/source_credit.dart';
import 'package:psygames_flutter/games/rhythm_pitch/core.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Corresponds to the first two games in the hearing owner's catalog,
// codex/trail-hearing at 4a5b78fc2. The catalog itself belongs to Hearing.
final _hearing = <HearingTrailSource>[
  (
    trailTaskId: 'phoneme-pairs/regular/l1',
    route: '/games/phoneme-pairs?targetLang=en',
    identity: (
      gameId: 'phoneme_pairs',
      modeId: 'en',
      sourceLevelId: 1,
      sourceVersion: 'phoneme-pairs:701de9ad7be7fd636dba5f067e8d04541c4a230d2b51081915617d99e18570ec',
      seed: '${TrailCheckpoint.seedForTask('phoneme-pairs/regular/l1')}',
    ),
    shared: false,
  ),
  for (final level in [1, 2])
    (
      trailTaskId: 'rhythm-pitch/regular/l$level',
      route: '/games/rhythm-pitch',
      identity: (
        gameId: 'rhythm_pitch',
        modeId: rhythmPitchModeForLevel(level),
        sourceLevelId: level,
        sourceVersion: rhythmPitchGeneratorVersion,
        seed: 'rhythm-pitch-$level',
      ),
      shared: true,
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('aggregate preserves owner IDs, direction, and hearing mode', () async {
    final course = await LanguageTrailCourse.load();
    final sources = languageTrailSources(
      words: course,
      hearing: _hearing,
      baseLanguage: 'ru',
      targetLanguage: 'en',
    );
    final reversed = languageTrailSources(
      words: course,
      hearing: _hearing,
      baseLanguage: 'en',
      targetLanguage: 'ru',
    );
    expect(
      sources.take(course.stages.length).map((s) => s.id),
      course.stages.map((s) => s.key),
    );
    expect(sources.first.id, reversed.first.id);
    expect(
      sources.first.aggregateTaskId,
      'language-course/${sources.first.id}',
    );
    expect(
      Uri.parse(sources.first.route).path,
      '/games/vocab-srs',
    );
    expect(
      Uri.parse(sources.first.route).queryParameters['targetLang'],
      'en',
    );
    expect(sources.first, isNot(reversed.first));
    expect(sources.first.modeId, 'recognize');
    expect(sources.first.limit, LanguageCreditLimit.srsQueueAndLessonDiffer);
    expect(sources[sources.length - 3].targetLanguage, 'en');
    expect(sources.last, reversed.last);
    expect(sources.last.seed, 'rhythm-pitch-2');
    expect(sources.last.candidateSourceLevelId, '2');
    expect(sources.last.modeId, rhythmPitchModeForLevel(2));
    expect(sources.last.version, rhythmPitchGeneratorVersion);
    expect(sources.every((s) => s.sourceLevelId == null), isTrue);
    expect(
      () => languageTrailSources(
        words: course,
        hearing: [_hearing.first, _hearing.first],
        baseLanguage: 'ru',
        targetLanguage: 'en',
      ),
      throwsFormatException,
    );
  });

  test('read real lesson award without touching due dates, other pairs, or a saved attempt', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_vocab_srs_stars___shared__': '{"1":3}',
      'psygames_rhythm_pitch_stars___shared__': '{"1":3}',
    });
    final state = await SharedState.open();
    final course = await LanguageTrailCourse.load();
    final learner = LearningStore(state, now: () => DateTime(2026, 12, 15));
    final deckKey = deckKeyFor('ru', 'en');
    const deck =
        '{"states":{"v:bread":{"reps":1,"dueAt":1860508000000}},"custom":[]}';
    await state.set(deckKey, deck);
    await learner.decks.write(deckKey, deck);
    final sources = languageTrailSources(
      words: course,
      hearing: _hearing,
      baseLanguage: 'ru',
      targetLanguage: 'en',
    );
    final key = LanguageTrailProgress.keyFor('nzt48', 'ru', 'en');
    final current = course.stages[2];
    final saved = LanguageTrailProgress(
      attempt: TrailAttempt(
        key: current.key,
        prompts: course.prompts(current, 'en', 'ru'),
        tiles: const [1],
      ),
      stars: {sources.first.id: 2, sources[5].id: 3},
    );
    await saved.save(state, key);
    final savedAttempt = state.get(key);
    final prior = state.snapshot();
    for (var i = 0; i < 2; i++) {
      expect(readFixedLanguageLessonStars(state, sources.first, 'nzt48'), 2);
      expect(readFixedLanguageLessonStars(state, sources[1], 'nzt48'), isNull);
      expect(readFixedLanguageLessonStars(state, sources[5], 'nzt48'), 3);
      expect(
        readFixedLanguageLessonStars(state, sources.last, 'nzt48'),
        isNull,
      );
    }
    final other = languageTrailSources(
      words: course,
      hearing: _hearing,
      baseLanguage: 'en',
      targetLanguage: 'ru',
    ).first;
    expect(readFixedLanguageLessonStars(state, other, 'nzt48'), isNull);
    expect(
      readFixedLanguageLessonStars(state, sources.first, 'kids'),
      2,
      reason: 'уровни и звёзды общие для всех профилей',
    );
    expect(state.get(key), savedAttempt);
    expect(state.get(deckKey), deck);
    expect(learner.readDeck('ru', 'en'), deck);
    expect(state.snapshot(), prior);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/trail/source.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'published tasks retain their keys and cannot claim a standalone level',
    () async {
      final course = await LanguageTrailCourse.load();
      final sources = publishedAnagramSources(
        course,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      );
      expect(sources.map((s) => s.trailTaskId), [
        'anagrams/regular/market-labels',
        'anagrams/regular/market-price-tags',
      ]);
      for (final source in sources) {
        expect(source.gameId, 'anagrams');
        expect(source.modeId, 'language-trail-anagrams');
        expect(source.trailOnly, isTrue);
        expect(source.sourceLevelId, isNull);
        expect(
          source.prompts(course).map((p) => p.toJson()),
          course.prompts(source.stage, 'en', 'ru').map((p) => p.toJson()),
        );
      }
    },
  );

  test('language pairs preserve prompt and hint identity', () async {
    final course = await LanguageTrailCourse.load();
    for (final target in course.targets) {
      for (final base in course.targets.where((value) => value != target)) {
        final sources = publishedAnagramSources(
          course,
          baseLanguage: base,
          targetLanguage: target,
        );
        expect(sources, hasLength(2));
        for (final source in sources) {
          expect(source.baseLanguage, base);
          expect(source.targetLanguage, target);
          final first = source.prompts(course);
          expect(
            first.map((p) => p.toJson()),
            source.prompts(course).map((p) => p.toJson()),
          );
          for (final prompt in first) {
            final shuffled = prompt.options.toList()..sort();
            final answer = prompt.answer.split('')..sort();
            expect(shuffled, answer);
            expect(prompt.text.toUpperCase(), isNot(prompt.answer));
          }
        }
      }
    }
    expect(
      () => publishedAnagramSources(
        course,
        baseLanguage: 'en',
        targetLanguage: 'en',
      ),
      throwsArgumentError,
    );
    expect(
      () => publishedAnagramSources(
        course,
        baseLanguage: 'ru',
        targetLanguage: 'invalid',
      ),
      throwsArgumentError,
    );
    expect(
      () => publishedAnagramSources(
        course,
        baseLanguage: 'invalid',
        targetLanguage: 'en',
      ),
      throwsArgumentError,
    );
  });

  test('bilingual tasks mix both languages and retain native hints', () async {
    final course = await LanguageTrailCourse.load();
    final source = publishedAnagramSources(
      course,
      baseLanguage: 'ru',
      targetLanguage: 'en',
      secondLanguage: 'de',
    ).first;
    final prompts = source.prompts(course);
    expect(prompts.map((prompt) => prompt.language), [
      'en',
      'de',
      'en',
      'en',
      'de',
      'de',
    ]);
    for (final prompt in prompts) {
      final original = course
          .prompts(source.stage, prompt.language!, 'ru')
          .singleWhere((candidate) => candidate.answer == prompt.answer);
      expect(prompt.text, original.text);
      expect(prompt.options, original.options);
    }
  });
}

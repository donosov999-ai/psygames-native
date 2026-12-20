import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native and bilingual configurations validate and own distinct progress',
    () {
      const native = AnagramCourseConfig(
        kind: AnagramCourseKind.native,
        baseLanguage: 'ru',
        targetLanguage: 'ru',
      );
      const foreign = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      );
      const bilingual = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
        secondLanguage: 'es',
      );
      expect(native.progressId, isNot(foreign.progressId));
      expect(foreign.progressId, isNot(bilingual.progressId));
      expect(
        () => AnagramCourseConfig(
          kind: AnagramCourseKind.foreign,
          baseLanguage: 'ru',
          targetLanguage: 'ru',
        ).validate(),
        throwsArgumentError,
      );
      expect(
        () => AnagramCourseConfig(
          kind: AnagramCourseKind.foreign,
          baseLanguage: 'ru',
          targetLanguage: 'en',
          secondLanguage: 'en',
        ).validate(),
        throwsArgumentError,
      );
      expect(() => native.validate(), returnsNormally);
      expect(() => foreign.validate(), returnsNormally);
      expect(() => bilingual.validate(), returnsNormally);
    },
  );

  test('repository accepts words outside authored targets but filters target packs', () async {
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.native,
      baseLanguage: 'ru',
      targetLanguage: 'ru',
    );
    final repository = await AnagramWordRepository.load(config);
    final acceptedOnly = repository.differenceBetweenAcceptanceAndTargets();
    expect(acceptedOnly, isNotEmpty);
    expect(repository.accepts(acceptedOnly.first), isTrue);
    expect(
      repository.targets.map((target) => target.word),
      isNot(contains(acceptedOnly.first)),
    );
    expect(repository.packs, isNotEmpty);
    expect(repository.rings, isNotEmpty);
    expect(
      repository.translationFor(acceptedOnly.first, language: 'en'),
      isNull,
    );
  });

  test(
    'foreign repository exposes only fully translated packs and rings',
    () async {
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      );
      final repository = await AnagramWordRepository.load(config);
      expect(repository.targets, isNotEmpty);
      for (final target in repository.targets) {
        expect(
          repository.translationFor(target.word, language: 'ru'),
          isNotEmpty,
        );
      }
      for (final pack in repository.packs) {
        for (final word in pack.pack.words) {
          expect(repository.translationFor(word, language: 'ru'), isNotEmpty);
        }
      }
      for (final ring in repository.rings) {
        for (final word in ring.ring.words) {
          expect(repository.translationFor(word, language: 'ru'), isNotEmpty);
        }
      }
      expect(
        () => repository.translationFor('not-in-the-course', language: 'ru'),
        throwsStateError,
      );
    },
  );

  test('asset loading uses bytes and caches by full configuration', () async {
    const first = AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'ru',
      targetLanguage: 'en',
    );
    const second = AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'en',
      targetLanguage: 'ru',
    );
    final a = await AnagramWordRepository.load(first);
    final b = await AnagramWordRepository.load(first);
    final reversed = await AnagramWordRepository.load(second);
    expect(identical(a, b), isTrue);
    expect(identical(a, reversed), isFalse);
    expect(a.config.progressId, isNot(reversed.config.progressId));
  });
}

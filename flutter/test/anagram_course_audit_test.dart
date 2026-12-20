import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/course/catalog.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'audit mutations reject shuffled difficulty and missing translations',
    () async {
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      );
      final catalog = AnagramCatalog.fromContent(
        config: config,
        targets: const [
          CourseTarget(word: 'and', rank: 1, translations: {'ru': 'и'}),
          CourseTarget(word: 'you', rank: 2, translations: {'ru': 'вы'}),
          CourseTarget(word: 'not', rank: 3, translations: {'ru': 'не'}),
        ],
        packs: const [],
        rings: const [],
      );
      final first = catalog.deal(1)!;
      final second = first.copyWith(score: first.score + 1);
      expect(validateCourseLadder([second, first]), isNotEmpty);
      expect(
        () => AnagramCatalog.fromContent(
          config: config,
          targets: const [
            CourseTarget(word: 'and', rank: 1, translations: {}),
            CourseTarget(word: 'you', rank: 2, translations: {'ru': 'вы'}),
            CourseTarget(word: 'not', rank: 3, translations: {'ru': 'не'}),
          ],
          packs: const [],
          rings: const [],
        ).deal(1),
        throwsStateError,
      );
    },
  );

  test(
    'every available level is valid and exhausted content is explicit',
    () async {
      final manifest = jsonDecode(
        await rootBundle.loadString('assets/anagram_course/manifest.json'),
      ) as Map<String, dynamic>;
      final available = (manifest['languages'] as List).cast<String>();
      const selected = String.fromEnvironment('COURSE_AUDIT_LOCALES');
      final languages = selected.isEmpty
          ? available
          : selected.split(',').where(available.contains).toList();
      expect(languages, isNotEmpty);
      final failures = <String>[];
      for (final language in languages) {
        for (final kind in AnagramCourseKind.values) {
          final config = AnagramCourseConfig(
            kind: kind,
            baseLanguage: kind == AnagramCourseKind.native
                ? language
                : language == 'ru'
                ? 'en'
                : 'ru',
            targetLanguage: language,
          );
          final repository = await AnagramWordRepository.load(
            config,
            bundle: rootBundle,
          );
          final catalog = AnagramCatalog(repository);
          final deals = <AnagramDeal>[];
          final recent = <String>[];
          var repeats = 0;
          var empty = 0;
          for (var level = 1; level <= 999; level++) {
            final deal = catalog.deal(level, recentIds: recent);
            if (deal == null) {
              empty++;
              continue;
            }
            if (recent.isNotEmpty && recent.last == deal.id) {
              failures.add('${kind.name}/$language/L$level: immediate repeat');
            }
            if (recent.contains(deal.id)) repeats++;
            if (!catalog.isConstructible(deal)) {
              failures.add('${kind.name}/$language/L$level: not constructible');
            }
            if (kind == AnagramCourseKind.foreign &&
                (deal.translations.length != deal.targets.length ||
                    deal.translations.values.any(
                      (text) => text.trim().isEmpty,
                    ))) {
              failures.add(
                '${kind.name}/$language/L$level: translation missing',
              );
            }
            if (kind == AnagramCourseKind.native &&
                deal.translations.isNotEmpty) {
              failures.add(
                '${kind.name}/$language/L$level: native translation',
              );
            }
            deals.add(deal);
            recent.add(deal.id);
            if (recent.length > 5) recent.removeAt(0);
          }
          for (final error in validateCourseLadder(deals)) {
            failures.add('${kind.name}/$language: $error');
          }
          debugPrint(
            'AUDIT ${kind.name}/$language acceptance=${repository.acceptance.length} '
            'targets=${repository.targets.length} packs=${repository.packs.length} '
            'rings=${repository.rings.length} levels=${deals.length} empty=$empty '
            'unique=${deals.map((deal) => deal.id).toSet().length} repeats=$repeats '
            'first5=${deals.take(5).map((deal) => deal.id).join(',')}',
          );
        }
      }
      expect(
        failures.take(40).toList(),
        isEmpty,
        reason: '${failures.length} errors',
      );
    },
    timeout: const Timeout(Duration(minutes: 15)),
    tags: ['course-audit'],
  );
}

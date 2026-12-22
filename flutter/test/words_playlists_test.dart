import 'package:flutter/material.dart' show StringCharacters;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/trail/source.dart';
import 'package:psygames_flutter/games/cloze/model.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/words_sources.dart';
import 'package:psygames_flutter/games/languages/trail/words_steps.dart';
import 'package:psygames_flutter/games/lexical_decision/model.dart';
import 'package:psygames_flutter/games/semantic_sort/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each native source covers all distinct rules up to its plateau', () {
    final rules = <TrailMode, Object Function(int)>{
      TrailMode.sorting: semanticLevelParams,
      TrailMode.cloze: clozeLevelParams,
      TrailMode.lexical: (n) {
        final p = ldLevelParams(n);
        return (p.trials, p.windowMs);
      },
    };
    for (final (mode, shape) in rules.entries.map((e) => (e.key, e.value))) {
      final expected = <Object, int>{};
      for (var level = 1; level <= 40; level++) {
        expected.putIfAbsent(shape(level), () => level);
      }
      expect(
        nativeWordsGameLevels()
            .where((row) => row.mode == mode)
            .map((row) => row.level),
        expected.values,
        reason: 'include every new rule in ${mode.id}, not duplicate levels',
      );
    }
  });

  test(
    'Words switches to real source levels and drains games separately',
    () async {
      final course = await LanguageTrailCourse.load();
      final old = course.stages
          .map((s) => languageCourseTaskId(s.key))
          .toList();
      final bank = collectWordsPlaylists(
        course,
        base: 'ru',
        target: 'en',
        bilingual: false,
        optionalGames: await additionalWordGames(),
      );
      final groups = <String, List<String>>{};
      for (final step in bank) {
        groups.putIfAbsent(step.preview!.route, () => []).add(step.id);
      }
      expect(groups.map((game, ids) => MapEntry(game, ids.length)), {
        '/games/vocab-srs': 2,
        '/games/semantic-sort': 7,
        '/games/anagrams': 9,
        '/games/lexical-decision': 16,
        '/games/cloze': 16,
        '/games/phonemic-fluency': 3,
        '/games/story-recall': 15,
      });
      final defaults = TrailMode.values
          .map((mode) => '/games/${mode.id}')
          .toSet();
      final plan = TrailProfileSchedule.build(
        catalog: bank,
        idOf: (task) => task.id,
        gameOf: (task) => task.preview!.route,
        eligibleGames: groups.keys,
        defaultGames: defaults,
        protectedPrefix: old,
        levelsPerGame: 1,
        mastery: (_) => GameMastery.values.first,
        locomotive: '/games/vocab-srs',
      );
      expect(plan.take(old.length).map((s) => s.id), old);
      expect(plan, hasLength(50));
      expect(plan.map((s) => s.id).toSet(), hasLength(plan.length));
      final remaining = {
        for (final game in defaults)
          game: groups[game]!.toSet()..removeAll(old),
      };
      for (final (index, step) in plan.indexed.skip(old.length)) {
        final game = step.preview!.route;
        final previous = plan[index - 1].preview!.route;
        if (remaining.entries.any(
          (e) => e.key != previous && e.value.isNotEmpty,
        )) {
          expect(
            game,
            isNot(previous),
            reason: 'another game still has levels',
          );
        }
        expect(remaining[game]!.remove(step.id), isTrue);
      }
      expect(remaining.values.every((ids) => ids.isEmpty), isTrue);
      expect(
        nativeWordsGameLevels()
            .where((row) => row.mode == TrailMode.sorting)
            .map((row) => row.level),
        [1, 4, 6, 9, 11],
      );
    },
  );

  test('every new anagram has a translation and adds more real work', () async {
    final course = await LanguageTrailCourse.load();
    final boards = [
      ...course.stages.where((stage) => stage.mode == TrailMode.anagrams),
      ...wordsAnagramBoards,
    ];
    for (final primary in course.targets) {
      final progression = <int>[];
      for (final base in L.locales.where((key) => key != primary)) {
        final seenAnswers = <String>{};
        for (final (i, stage) in boards.indexed) {
          final source = wordTrailAnagramSource(
            course,
            stageKey: stage.key,
            baseLanguage: base,
            targetLanguage: primary,
          );
          final prompts = source.prompts(course);
          final effort = prompts.fold<int>(
            0,
            (total, word) => total + word.answer.characters.length,
          );
          if (progression.length == i) progression.add(effort);
          for (final p in prompts) {
            expect(p.text.trim(), isNotEmpty, reason: '${stage.key} $base');
            expect(
              p.answer,
              matches(RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true)),
            );
            expect(p.options, unorderedEquals(p.answer.characters));
            expect(p.options.join(), isNot(p.answer));
            expect(
              seenAnswers.add(p.answer),
              isTrue,
              reason: 'no repeat in ${stage.key} for $primary: ${p.answer}',
            );
          }
        }
      }
      // The old two boards remain exactly as published. Everything appended
      // starts above BOTH intros (even where their translated lengths differ).
      expect(progression[2], greaterThan(progression[0]));
      for (var n = 2; n < progression.length; n++) {
        expect(
          progression[n],
          greaterThan(progression[n - 1]),
          reason: '$primary: board $n → ${n + 1}',
        );
      }
    }
  });
}

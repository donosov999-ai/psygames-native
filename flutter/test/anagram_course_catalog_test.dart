import 'dart:math';

import 'package:flutter/material.dart' show StringCharacters;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/course/catalog.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/repository.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('difficulty uses four bounded axes with logarithmic long tails', () {
    const bounds = DifficultyBounds(
      maxLetters: 10,
      maxTargets: 10,
      maxRank: 100,
      maxTraps: 10,
    );
    expect(
      difficultyScore(
        maxLetters: 1,
        targetCount: 1,
        rarestRank: 0,
        trapCount: 0,
        bounds: bounds,
      ),
      5,
    );
    expect(
      difficultyScore(
        maxLetters: 10,
        targetCount: 10,
        rarestRank: 100,
        trapCount: 10,
        bounds: bounds,
      ),
      100,
    );
    final common = difficultyScore(
      maxLetters: 5,
      targetCount: 5,
      rarestRank: 10,
      trapCount: 1,
      bounds: bounds,
    );
    final rare = difficultyScore(
      maxLetters: 5,
      targetCount: 5,
      rarestRank: 100,
      trapCount: 1,
      bounds: bounds,
    );
    final traps = difficultyScore(
      maxLetters: 5,
      targetCount: 5,
      rarestRank: 10,
      trapCount: 10,
      bounds: bounds,
    );
    expect(rare, greaterThan(common));
    expect(traps, greaterThan(common));
    expect(log(101), lessThan(100));
  });

  test('mode bands and rhythm stay deterministic', () async {
    final catalog = await _catalog();
    final expected = <int, AnagramMode>{
      1: AnagramMode.classic,
      4: AnagramMode.classic,
      10: AnagramMode.classic,
      11: AnagramMode.all,
      15: AnagramMode.all,
      16: AnagramMode.cross,
      20: AnagramMode.cross,
      21: AnagramMode.square,
      25: AnagramMode.square,
      26: AnagramMode.classic,
      27: AnagramMode.all,
      28: AnagramMode.cross,
      29: AnagramMode.square,
      30: AnagramMode.classic,
    };
    for (final entry in expected.entries) {
      final first = catalog.deal(entry.key);
      final again = catalog.deal(entry.key);
      expect(first?.mode, entry.value, reason: 'level ${entry.key}');
      expect(first?.id, again?.id, reason: 'level ${entry.key}');
      expect(first?.contentVersion, anagramCourseContentVersion);
    }
    expect(catalog.deal(10)?.rhythm, CourseRhythm.boss);
    expect(catalog.deal(11)?.rhythm, CourseRhythm.recovery);
    expect(catalog.deal(50)?.rhythm, CourseRhythm.megaboss);
    expect(catalog.deal(51)?.rhythm, CourseRhythm.recovery);
  });

  test('soft entry limits and complete foreign translations hold', () async {
    final catalog = await _catalog();
    final classic = catalog.deal(1)!;
    final all = catalog.deal(11)!;
    final cross = catalog.deal(16)!;
    final square = catalog.deal(21)!;
    expect(classic.targets.first.characters.length, lessThanOrEqualTo(4));
    expect(all.targets.length, lessThanOrEqualTo(4));
    expect(all.tiles.length, lessThanOrEqualTo(5));
    expect(cross.targets.length, lessThanOrEqualTo(4));
    expect(cross.tiles.length, lessThanOrEqualTo(5));
    expect(square.targets.length, 4);
    for (final level in [1, 11, 16, 21]) {
      final deal = catalog.deal(level)!;
      expect(deal.translations.length, deal.targets.length);
      for (final target in deal.targets) {
        expect(deal.translations[target]?.trim(), isNotEmpty);
      }
    }
  });

  test(
    'classic parties grow from three words without changing the level rules',
    () async {
      final catalog = await _catalog();
      expect(catalog.deal(1)?.targets.length, 3);
      expect(catalog.deal(3)?.targets.length, 3);
      expect(catalog.deal(4)?.targets.length, inInclusiveRange(4, 6));
      expect(catalog.deal(6)?.targets.length, inInclusiveRange(4, 6));
      expect(catalog.deal(7)?.targets.length, inInclusiveRange(6, 10));
      expect(catalog.deal(10)?.targets.length, inInclusiveRange(6, 10));
    },
  );

  test('history prevents recent repeats and uses oldest fallback', () async {
    final catalog = await _catalog();
    final recent = [
      for (var level = 1; level <= 5; level++) catalog.deal(level)!.id,
    ];
    expect(recent.toSet().length, recent.length);
    final next = catalog.deal(6, recentIds: recent)!;
    expect(recent, isNot(contains(next.id)));
    final first = catalog.deal(1)!;
    expect(catalog.deal(2, recentIds: [first.id])?.id, isNot(first.id));
    final shuffled = catalog.deal(1, recentIds: [first.id])!;
    expect(shuffled.id, isNot(first.id));
  });

  test('crossword deals are complete and connected', () async {
    final catalog = await _catalog();
    for (var level = 16; level <= 20; level++) {
      final deal = catalog.deal(level)!;
      expect(catalog.isConstructible(deal), isTrue, reason: deal.id);
    }
  });

  test('empty content returns an explicit no-deal state', () {
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.native,
      baseLanguage: 'ru',
      targetLanguage: 'ru',
    );
    final empty = AnagramCatalog.fromContent(
      config: config,
      targets: const [],
      packs: const [],
      rings: const [],
    );
    expect(empty.deal(1), isNull);
  });

  test(
    'ladder validation rejects shuffled blocks but knows recovery',
    () async {
      final catalog = await _catalog();
      final first = catalog.deal(1)!;
      final second = catalog.deal(2)!;
      final ordered = [
        first.copyWith(block: 1, score: 20),
        second.copyWith(block: 1, score: 30),
      ];
      expect(validateCourseLadder(ordered), isEmpty);
      expect(validateCourseLadder(ordered.reversed.toList()), isNotEmpty);
      final recovery = second.copyWith(
        block: 1,
        score: 10,
        rhythm: CourseRhythm.recovery,
      );
      final boss = first.copyWith(
        block: 1,
        score: 50,
        rhythm: CourseRhythm.boss,
      );
      expect(validateCourseLadder([boss, recovery]), isEmpty);
    },
  );
}

Future<AnagramCatalog> _catalog() async {
  const config = AnagramCourseConfig(
    kind: AnagramCourseKind.foreign,
    baseLanguage: 'ru',
    targetLanguage: 'en',
  );
  return AnagramCatalog(await AnagramWordRepository.load(config));
}

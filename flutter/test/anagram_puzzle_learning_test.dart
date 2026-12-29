import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/crossword.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/puzzle_learning.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/anagrams/ring.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/teach.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('puzzle forms match the Korean jamo and Japanese kana banks', () {
    expect(puzzleWordForm('하지만', 'ko'), 'ㅎㅏㅈㅣㅁㅏㄴ');
    expect(puzzleWordForm('값', 'ko'), 'ㄱㅏㅄ');
    expect(puzzleWordForm('りんご', 'ja'), 'リンゴ');
    expect(puzzleWordForm('ÉTÉ', 'fr'), 'été');
  });

  testWidgets('selects for the starting group and admits only played words', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    final profile = LearningStore(state, now: DateTime.now);
    final learning = PuzzleLearning(state, 'en');
    await learning.load();
    const boards = [
      ['telescope'],
      ['water'],
    ];
    await profile.setStart('en', 0);
    expect(learning.deal(boards, 1, (words) => words), boards[1]);
    await profile.setStart('en', 2);
    expect(
      learning.deal(
        boards,
        1,
        (words) => words,
        confirmedSolutions: (words) => words == boards[0] ? [] : words,
      ),
      boards[1],
    );
    expect(learning.deal(boards, 1, (words) => words), boards[0]);
    expect(profile.read('en').words, isEmpty);
    await learning.record('water');
    expect(profile.read('en').words, isEmpty);
    await learning.record('telescope');
    expect(profile.read('en').words.keys, ['v:telescope']);
    expect(profile.read('en').words['v:telescope']!.formRecognized, isTrue);
  });

  for (final language in ['hi', 'zh']) {
    testWidgets('All Words uses playable shared forms in $language', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final store = LearningStore(state, now: DateTime.now);
      final learning = PuzzleLearning(state, language);
      await learning.load();
      await store.loadCourse();
      final catalog = await loadLearningVocabulary();
      final idsByWord = {
        for (final row in catalog) row[language]!: vocabularyId(row)!,
      };
      for (var group = 0; group < 3; group++) {
        await store.setStart(language, group);
        for (final level in [1, 7, 30]) {
          final pack = learning.dealSharedWords(level)!;
          final tiles = allWordsLetters(pack, level);
          expect(pack.words.length, inInclusiveRange(2, level < 7 ? 3 : 4));
          expect(tiles.length, lessThanOrEqualTo(8));
          expect(
            pack.words.map((word) => idsByWord[word]),
            contains(isIn(store.course.bands[language]![group])),
          );
          for (final word in pack.words) {
            expect(madeOfTiles(word, tiles, graphemes: true), isTrue);
            expect(submitWord(pack, word, const []), WordOutcome.target);
          }
        }
        expect(store.read(language).words, isEmpty);
      }
      GamePreset.set({'targetLang': language, 'auto': '1'});
      addTearDown(GamePreset.clear);
      await tester.pumpWidget(MaterialApp(home: AllWordsScreen(state: state)));
      await tester.pumpAndSettle();
      final board = tester.widget<AllWordsBoard>(find.byType(AllWordsBoard));
      final target = board.pack.words.first;
      final taken = <int>{};
      for (final letter in target.characters) {
        final entry = board.letters.indexed.firstWhere(
          (tile) => tile.$2 == letter && !taken.contains(tile.$1),
        );
        taken.add(entry.$1);
        await tester.tap(find.byKey(ValueKey('letter-${entry.$1}')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('all-words-check')));
      await tester.pumpAndSettle();
      expect(store.read(language).words.keys, [idsByWord[target]]);
      expect(
        store.read(language).words[idsByWord[target]]!.formRecognized,
        isTrue,
      );
    }, skip: !languageLearningPilot);
  }

  for (final language in ['ar', 'hi', 'zh', 'ja']) {
    testWidgets('Word Square uses shared dictionary forms in $language', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      final learning = PuzzleLearning(state, language, preserveSpelling: true);
      await learning.load();
      final catalog = await loadLearningVocabulary();
      final ids = {
        for (final word in catalog)
          word[language]!.trim().toLowerCase(): vocabularyId(word)!,
      };
      for (final group in [0, 1, 2]) {
        await store.setStart(language, group);
        final profile = store.read(language);
        final allowed = store.rank(language, catalog, profile);
        final ring = learning.dealSharedRing(1)!;
        expect(ring.words.toSet(), hasLength(4));
        expect(
          ring.words.map((word) => ids[word]),
          everyElement(isIn(allowed)),
        );
        expect(
          ring.words.map((word) => ids[word]),
          contains(isIn(store.course.bands[language]![group])),
        );
        final [top, right, bottom, left] = Ring.sides.map(ring.tiles).toList();
        expect(top.first, left.first);
        expect(top.last, right.first);
        expect(bottom.first, left.last);
        expect(bottom.last, right.last);
        expect(
          ring.words,
          everyElement(
            predicate<String>((word) => madeOfBank(word, ring.bank)),
          ),
        );
        expect(ringLesson(ring, ring.words), hasLength(5));
        expect(
          learning.dealSharedRing(1, previous: ring)!.words.toSet(),
          isNot(ring.words.toSet()),
        );
        expect(store.read(language).words, isEmpty);
      }
      await store.setStart(language, 0);
      GamePreset.set({'targetLang': language, 'auto': '1'});
      addTearDown(GamePreset.clear);
      await tester.pumpWidget(MaterialApp(home: RingScreen(state: state)));
      await tester.pumpAndSettle();
      final board = tester.widget<RingBoard>(find.byType(RingBoard));
      expect(find.byKey(const ValueKey('ring-direction-top')), findsOneWidget);
      Future<void> solve(String target) async {
        final taken = <int>{};
        for (final tile in target.characters) {
          final (index, _) = board.letters.indexed.firstWhere(
            (entry) => !taken.contains(entry.$1) && entry.$2 == tile,
          );
          taken.add(index);
          await tester.tap(find.byKey(ValueKey('letter-$index')));
          await tester.pump();
        }
        await tester.tap(find.byKey(const ValueKey('ring-check')));
        await tester.pumpAndSettle();
      }

      await solve(board.ring.top);
      expect(store.read(language).words.keys, [ids[board.ring.top]]);
      final corner = find.descendant(
        of: find.byKey(const ValueKey('ring-cell-0-0')),
        matching: find.text(board.ring.tiles('top').first),
      );
      expect(corner, findsOneWidget);

      for (final target in board.ring.words.skip(1)) {
        await solve(target);
      }
      final introduced = store.read(language).words;
      expect(
        introduced.keys,
        unorderedEquals(board.ring.words.map((word) => ids[word])),
      );
      expect(
        introduced.values.every((word) => word.formRecognized == true),
        isTrue,
      );
      final result = tester.widget<LevelResult>(find.byType(LevelResult));
      expect(result.passed, isTrue);
      // These vocabulary probes disable victory effects; in the app the
      // shared result plays the journey and then continues automatically.
      final continueRound = find.byKey(const Key('level-result-next'));
      expect(continueRound.hitTestable(), findsOneWidget);
      await tester.tap(continueRound);
      await tester.pumpAndSettle();
      final next = tester.widget<RingBoard>(find.byType(RingBoard));
      expect(next.solved, isEmpty);
      expect(
        next.ring.words
            .where((word) => !introduced.containsKey(ids[word]))
            .length,
        // Незнакомых слов — не больше, чем осталось от дневной порции.
        lessThanOrEqualTo(dailyWordLimit - introduced.length),
      );
    }, skip: !languageLearningPilot);
  }

  for (final language in ['ar', 'hi', 'zh']) {
    testWidgets('Crossword has connected, playable shared words in $language', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final store = LearningStore(state, now: DateTime.now);
      final learning = PuzzleLearning(state, language);
      await learning.load();
      await store.loadCourse();
      final catalog = await loadLearningVocabulary();
      final idsByWord = {
        for (final row in catalog) row[language]!: vocabularyId(row)!,
      };
      for (var group = 0; group < 3; group++) {
        await store.setStart(language, group);
        for (final level in [1, 10, 30]) {
          final result = learning.dealSharedCrossword(level);
          expect(result, isNotNull, reason: 'start $group, level $level');
          final (:grid, :pack) = result!;
          expect(grid.outside, isEmpty);
          expect(grid.words.length, inInclusiveRange(2, level < 7 ? 3 : 4));
          Set<(int, int)> cells(PlacedWord word) => {
            for (var i = 0; i < word.tiles.length; i++)
              (
                word.r + (word.d == crossVert ? i : 0),
                word.c + (word.d == crossHoriz ? i : 0),
              ),
          };
          final remaining = grid.words.skip(1).map(cells).toList();
          final connected = cells(grid.words.first);
          while (remaining.isNotEmpty) {
            final next = remaining.indexWhere(
              (word) => word.any(connected.contains),
            );
            expect(
              next,
              isNonNegative,
              reason: 'Every target must share a connected grid',
            );
            connected.addAll(remaining.removeAt(next));
          }
          for (final word in grid.words) {
            expect(
              madeOfTiles(word.word, pack.tiles!, graphemes: true),
              isTrue,
            );
          }
          expect(
            pack.words.map((word) => idsByWord[word]),
            contains(isIn(store.course.bands[language]![group])),
          );
        }
      }
      expect(store.read(language).words, isEmpty);
      GamePreset.set({'targetLang': language, 'auto': '1'});
      addTearDown(GamePreset.clear);
      await tester.pumpWidget(MaterialApp(home: CrosswordScreen(state: state)));
      await tester.pumpAndSettle();
      final board = tester.widget<CrosswordBoard>(find.byType(CrosswordBoard));
      final target = board.crossword.words.first.word;
      final taken = <int>{};
      for (final letter in target.characters) {
        final (index, _) = board.letters.indexed.firstWhere(
          (entry) =>
              !taken.contains(entry.$1) && entry.$2.toUpperCase() == letter,
        );
        taken.add(index);
        await tester.tap(find.byKey(ValueKey('letter-$index')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('crossword-check')));
      await tester.pumpAndSettle();
      final id = idsByWord[target.toLowerCase()];
      expect(store.read(language).words.keys, [id]);
      expect(store.read(language).words[id]!.formRecognized, isTrue);
    }, skip: !languageLearningPilot);
  }

  for (final (mode, card, word) in [
    ('all-words', 'v:time', 'время'),
    ('crossword', 'v:time', 'время'),
    ('ring', 'v:city', 'город'),
  ]) {
    testWidgets('$mode prioritizes a due card and records solving it', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final profile = LearningStore(state, now: DateTime.now);
      await profile.setStart('ru', 2);
      for (final id in [card, 'own:1', 'own:2', 'own:3', 'own:4']) {
        expect(await profile.show((lang: 'ru', id: id)), isTrue);
      }
      GamePreset.set({'targetLang': 'ru', 'auto': '1'});
      addTearDown(GamePreset.clear);
      await tester.pumpWidget(
        MaterialApp(
          home: switch (mode) {
            'all-words' => AllWordsScreen(state: state),
            'crossword' => CrosswordScreen(state: state),
            _ => RingScreen(state: state),
          },
        ),
      );
      await tester.pumpAndSettle();
      final board = switch (mode) {
        'all-words' => tester.widget<AllWordsBoard>(find.byType(AllWordsBoard)),
        'crossword' => tester.widget<CrosswordBoard>(
          find.byType(CrosswordBoard),
        ),
        _ => tester.widget<RingBoard>(find.byType(RingBoard)),
      };
      final (letters, answers) = switch (board) {
        AllWordsBoard b => (b.letters, b.pack.words),
        CrosswordBoard b => (b.letters, b.crossword.words.map((w) => w.word)),
        RingBoard b => (b.letters, b.ring.words),
        _ => throw StateError('Missing puzzle'),
      };
      expect(answers.map((answer) => answer.toLowerCase()), contains(word));

      final used = <int>{};
      for (final letter in word.characters) {
        final index = letters.indexed
            .firstWhere(
              (entry) =>
                  entry.$2.toLowerCase() == letter && !used.contains(entry.$1),
            )
            .$1;
        expect(used.add(index), isTrue);
        await tester.tap(find.byKey(ValueKey('letter-$index')));
        await tester.pump();
      }
      await tester.tap(find.byKey(ValueKey('$mode-check')));
      await tester.pumpAndSettle();

      final progress = profile.read('ru');
      expect(progress.words, hasLength(5));
      expect(progress.words[card]!.formRecognized, isTrue);
      expect(progress.words[card]!.recognized, isFalse);
      expect(progress.words[card]!.reviews, 0);
    }, skip: !languageLearningPilot);
  }
}

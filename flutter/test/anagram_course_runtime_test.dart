import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/draft_store.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/runtime.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/games/languages/bilingual.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _config = AnagramCourseConfig(
  kind: AnagramCourseKind.foreign,
  baseLanguage: 'ru',
  targetLanguage: 'en',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    await L.load('ru');
  });

  for (final entry in {
    AnagramMode.classic: 1,
    AnagramMode.all: 11,
    AnagramMode.cross: 16,
    AnagramMode.square: 21,
  }.entries) {
    testWidgets(
      'course ${entry.key.name}: real input completes only its own level',
      (tester) async {
        SharedPreferences.setMockInitialValues({'language': 'ru'});
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        await store.writeInt('${_config.progressId}.level', entry.value);
        await tester.pumpWidget(MaterialApp(home: _screen(entry.key, state)));
        await _start(tester);
        await _completeCurrentMode(tester, entry.key);
        expect(
          await store.readInt('${_config.progressId}.level'),
          entry.value + 1,
        );
        expect(
          await store.readInt('anagrams.level'),
          isNull,
          reason: 'legacy standalone progress must not change',
        );
        expect(
          await CourseDraftStore(state)
              .load(_config, entry.key, entry.value + 1),
          isNull,
          reason: 'a win must not leave a draft on the next level',
        );
      },
    );
  }

  for (final entry in {
    AnagramMode.classic: 1,
    AnagramMode.all: 11,
    AnagramMode.cross: 16,
    AnagramMode.square: 21,
  }.entries) {
    testWidgets('course ${entry.key.name}: real screen restores its draft', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeInt('${_config.progressId}.level', entry.value);
      await tester.pumpWidget(MaterialApp(home: _screen(entry.key, state)));
      await _start(tester);
      await _advanceOneTarget(tester, entry.key);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pumpWidget(MaterialApp(home: _screen(entry.key, state)));
      await _start(tester);
      switch (entry.key) {
        case AnagramMode.classic:
          expect(
            tester.widget<AnagramBoard>(find.byType(AnagramBoard)).picked,
            isNotEmpty,
          );
        case AnagramMode.all:
          expect(
            tester.widget<AllWordsBoard>(find.byType(AllWordsBoard)).found,
            isNotEmpty,
          );
        case AnagramMode.cross:
          expect(
            tester.widget<CrosswordBoard>(find.byType(CrosswordBoard)).revealed,
            isNotEmpty,
          );
        case AnagramMode.guess:
          throw StateError('Guess Word is outside course tests');
        case AnagramMode.square:
          expect(
            tester.widget<RingBoard>(find.byType(RingBoard)).solved,
            contains('top'),
          );
      }
    });
  }

  testWidgets('exhausted content returns to a retryable start without a win', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'ru',
      targetLanguage: 'ja',
    );
    final content = await AnagramCourseContent.load(config);
    expect(await content.deal(11), isNull, reason: 'fixture must be exhausted');
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${config.progressId}.level', 11);
    await tester.pumpWidget(
      MaterialApp(
        home: AllWordsScreen(state: state, courseConfig: config),
      ),
    );
    await _start(tester);
    expect(find.byKey(const Key('game-start')), findsOneWidget);
    expect(find.byKey(const Key('all-words-check')), findsNothing);
    expect(await store.readInt('${config.progressId}.level'), 11);
    expect(tester.takeException(), isNull);
  });

  test(
    'bilingual course follows the shared row and never targets the base',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
        secondLanguage: 'es',
      );
      final content = await AnagramCourseContent.load(config);
      final languages = <String>[];
      for (var level = 1; level <= 12; level++) {
        final deal = (await content.deal(level))!;
        expect(deal.language, rowForPair(level, 'en', 'es').last);
        expect(deal.language, isNot(config.baseLanguage));
        expect(deal.translations.length, deal.targets.length);
        languages.add(deal.language);
        await content.record(deal, level);
        expect((await content.deal(level))!.id, deal.id);
      }
      expect(languages.toSet(), {'en', 'es'});
    },
  );

  test('history records at most five recent stable deal IDs', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    expect(state, isNotNull);
    final history = CourseHistoryStore(_config);
    for (final id in ['a', 'b', 'c', 'd', 'e', 'f']) {
      await history.record(id);
    }
    expect(await history.recent(), ['b', 'c', 'd', 'e', 'f']);
  });
}

Widget _screen(AnagramMode mode, SharedState state) => switch (mode) {
  AnagramMode.classic => AnagramsScreen(state: state, courseConfig: _config),
  AnagramMode.all => AllWordsScreen(state: state, courseConfig: _config),
  AnagramMode.cross => CrosswordScreen(state: state, courseConfig: _config),
  AnagramMode.square => RingScreen(state: state, courseConfig: _config),
  AnagramMode.guess => throw StateError('Guess Word is outside course tests'),
};

Future<void> _start(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) break;
    }
  });
  final start = find.byKey(const Key('game-start'));
  expect(start, findsOneWidget);
  await tester.tap(start);
  await tester.pumpAndSettle();
}

Future<void> _completeCurrentMode(WidgetTester tester, AnagramMode mode) async {
  switch (mode) {
    case AnagramMode.classic:
      for (var round = 0; round < 3; round++) {
        final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
        await _spell(tester, board.letters, board.target);
      }
    case AnagramMode.all:
      final board = tester.widget<AllWordsBoard>(find.byType(AllWordsBoard));
      for (final target in board.pack.words) {
        await _spell(tester, board.letters, target);
        await tester.tap(find.byKey(const Key('all-words-check')));
        await tester.pumpAndSettle();
      }
    case AnagramMode.cross:
      final board = tester.widget<CrosswordBoard>(find.byType(CrosswordBoard));
      for (final placed in board.crossword.words) {
        await _spell(tester, board.letters, placed.word);
        await tester.tap(find.byKey(const Key('crossword-check')));
        await tester.pumpAndSettle();
      }
    case AnagramMode.guess:
      throw StateError('Guess Word is outside course tests');
    case AnagramMode.square:
      final board = tester.widget<RingBoard>(find.byType(RingBoard));
      for (final target in board.ring.words) {
        await _spell(tester, board.letters, target);
        await tester.tap(find.byKey(const Key('ring-check')));
        await tester.pumpAndSettle();
      }
  }
}

Future<void> _advanceOneTarget(WidgetTester tester, AnagramMode mode) async {
  switch (mode) {
    case AnagramMode.classic:
      await tester.tap(find.byKey(const Key('letter-0')));
      await tester.pump();
    case AnagramMode.all:
      final board = tester.widget<AllWordsBoard>(find.byType(AllWordsBoard));
      await _spell(tester, board.letters, board.pack.words.first);
      await tester.tap(find.byKey(const Key('all-words-check')));
      await tester.pumpAndSettle();
    case AnagramMode.cross:
      final board = tester.widget<CrosswordBoard>(find.byType(CrosswordBoard));
      await _spell(tester, board.letters, board.crossword.words.first.word);
      await tester.tap(find.byKey(const Key('crossword-check')));
      await tester.pumpAndSettle();
    case AnagramMode.guess:
      throw StateError('Guess Word is outside course tests');
    case AnagramMode.square:
      final board = tester.widget<RingBoard>(find.byType(RingBoard));
      await _spell(tester, board.letters, board.ring.top);
      await tester.tap(find.byKey(const Key('ring-check')));
      await tester.pumpAndSettle();
  }
}

Future<void> _spell(
  WidgetTester tester,
  List<String> letters,
  String word,
) async {
  final used = <int>{};
  final wanted = word.toUpperCase().characters;
  final available = letters.map((letter) => letter.toUpperCase()).toList();
  for (final character in wanted) {
    final index = available.indexed
        .where((entry) => !used.contains(entry.$1) && entry.$2 == character)
        .first
        .$1;
    used.add(index);
    await tester.tap(find.byKey(ValueKey('letter-$index')));
    await tester.pump();
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/catalog.dart';
import 'package:psygames_flutter/games/anagrams/course/draft_store.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/runtime.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/anagrams/setup_preview.dart';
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
          final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
          expect(board.picked, isNotEmpty);
          final deal = await AnagramCourseContent.load(_config)
              .then((content) => content.deal(entry.value));
          expect(
            board.target,
            deal!.targets[1].toUpperCase(),
            reason:
                'a classic course draft must resume at the current target, '
                'not the first one',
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

  testWidgets('course classic ignores a draft from another deal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${_config.progressId}.level', 1);
    await CourseDraftStore(state).save(
      _config,
      AnagramMode.classic,
      1,
      const CourseDraft(
        picked: [0],
        dealId: 'stale-deal',
        trial: 2,
        solvedCount: 2,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AnagramsScreen(state: state, courseConfig: _config),
      ),
    );
    await _start(tester);
    final deal = await AnagramCourseContent.load(_config)
        .then((content) => content.deal(1));
    final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
    expect(board.target, deal!.targets.first.toUpperCase());
    expect(board.picked, isEmpty);
  });

  testWidgets(
    'course classic: a fully lost round clears the draft, retry restarts the deal',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeInt('${_config.progressId}.level', 1);
      await tester.pumpWidget(
        MaterialApp(
          home: AnagramsScreen(state: state, courseConfig: _config),
        ),
      );
      await _start(tester);
      final content = await AnagramCourseContent.load(_config);
      final deal = (await content.deal(1))!;
      expect(deal.mode, AnagramMode.classic);
      final firstTarget = tester
          .widget<AnagramBoard>(find.byType(AnagramBoard))
          .target;
      // Полный проигрыш по существующим правилам: каждое слово пропущено.
      for (var round = 0; round < deal.targets.length; round++) {
        final skip = find.byIcon(Icons.skip_next_outlined).hitTestable();
        expect(skip, findsOneWidget);
        await tester.tap(skip);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      final next = find.byKey(const Key('level-result-next'));
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && next.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(next, findsOneWidget, reason: 'a lost round must offer a retry');
      expect(await store.readInt('${_config.progressId}.level'), 1);
      expect(
        await CourseDraftStore(state).load(_config, AnagramMode.classic, 1),
        isNull,
        reason: 'a finished round must not leave a resumable draft',
      );
      await tester.tap(next);
      // Штатный retry той же раздачи: новый экран на том же уровне, свой «Начать».
      final start = find.byKey(const Key('game-start')).hitTestable();
      await tester.runAsync(() async {
        for (var i = 0; i < 80 && start.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(start, findsOneWidget);
      await tester.tap(start);
      // Игровая доска — не превью настройки: ждём доску вне AnagramSetupExample.
      bool isGameBoard(Element e) =>
          e.findAncestorWidgetOfExactType<AnagramSetupExample>() == null;
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 80 && !find.byType(AnagramBoard).evaluate().any(isGameBoard);
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      final board = tester.widget<AnagramBoard>(
        find.byElementPredicate(
          (e) => e.widget is AnagramBoard && isGameBoard(e),
        ),
      );
      expect(
        board.target,
        firstTarget,
        reason: 'retry starts the same assigned deal from its first target',
      );
      expect(board.target, deal.targets.first.toUpperCase());
      expect(board.picked, isEmpty);
      expect(
        await CourseDraftStore(state).load(_config, AnagramMode.classic, 1),
        isNull,
        reason: 'a finished round must not leave a resumable draft',
      );
      expect(
        await store.readInt('anagrams.level'),
        isNull,
        reason: 'legacy standalone progress must not change',
      );
      expect(tester.takeException(), isNull);
    },
  );

  test('classic draft keeps deal position and reads legacy JSON', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = CourseDraftStore(state);
    const positioned = CourseDraft(
      picked: [1],
      dealId: 'deal-x',
      trial: 2,
      solvedCount: 1,
    );
    await store.save(_config, AnagramMode.classic, 1, positioned);
    final restored = await store.load(_config, AnagramMode.classic, 1);
    expect(restored?.picked, [1]);
    expect(restored?.dealId, 'deal-x');
    expect(restored?.trial, 2);
    expect(restored?.solvedCount, 1);
    await state.set(
      store.keyFor(_config, AnagramMode.classic, 1),
      '{"picked":[3],"found":[],"opened":{},"solved":[]}',
    );
    final legacy = await store.load(_config, AnagramMode.classic, 1);
    expect(legacy?.picked, [3]);
    expect(legacy?.dealId, isNull);
    expect(legacy?.trial, isNull);
    expect(legacy?.solvedCount, isNull);
  });

  testWidgets('exhausted content returns to a retryable start without a win', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'en',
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
    'en→ru course deals a constructible cross at 20 after full history',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'en',
        targetLanguage: 'ru',
      );
      final content = await AnagramCourseContent.load(config);
      final assigned = <AnagramDeal>[];
      for (var level = 1; level <= 19; level++) {
        final deal = await content.deal(level);
        expect(deal, isNotNull, reason: 'level $level must stay reachable');
        assigned.add(deal!);
        await content.record(deal, level);
        expect((await content.deal(level))!.id, deal.id);
      }
      final twenty = await content.deal(20);
      expect(
        twenty,
        isNotNull,
        reason: 'history must not starve the cross band',
      );
      expect(twenty!.mode, AnagramMode.cross);
      expect(content.catalog.isConstructible(twenty), isTrue);
      expect(twenty.id, isNot(assigned.last.id));
      expect(validateCourseLadder([...assigned, twenty]), isEmpty);
    },
  );

  test(
    'ru→ja keeps old assignments and plays every mode through level 26',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'ja',
      );
      final content = await AnagramCourseContent.load(config);
      final catalog = content.catalog;
      final seen = <String>{};
      var pastMode = AnagramMode.classic;
      for (var level = 1; level <= 26; level++) {
        final deal = await content.deal(level);
        expect(deal, isNotNull, reason: 'level $level must stay available');
        final expected = switch (level) {
          <= 10 => AnagramMode.classic,
          <= 15 => AnagramMode.all,
          <= 20 => AnagramMode.cross,
          <= 25 => AnagramMode.square,
          _ => AnagramMode.classic,
        };
        expect(deal!.mode, expected);
        expect(catalog.isConstructible(deal), isTrue);
        expect(
          deal.targets.every((w) => deal.translations[w]?.isNotEmpty == true),
          isTrue,
        );
        if (pastMode != deal.mode) seen.clear();
        expect(
          seen.add(deal.id),
          isTrue,
          reason: 'repeated board in ${deal.mode} at $level',
        );
        pastMode = deal.mode;
        await content.record(deal, level);
        expect(
          (await content.deal(level))!.id,
          deal.id,
          reason: 'assigned deals are replayed, not reassigned',
        );
      }
      expect(await content.terminalLevel(), isNull);
    },
  );

  test('supported course configurations keep their full ladder', () async {
    final configs = <AnagramCourseConfig>[
      for (final language in [
        'ar',
        'de',
        'en',
        'es',
        'fr',
        'it',
        'ja',
        'ko',
        'pt',
        'ru',
      ])
        AnagramCourseConfig(
          kind: AnagramCourseKind.native,
          baseLanguage: language,
          targetLanguage: language,
        ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'en',
        targetLanguage: 'ru',
      ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'es',
      ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'ar',
      ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'es',
        targetLanguage: 'en',
      ),
      const AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'de',
        targetLanguage: 'es',
      ),
    ];
    for (final config in configs) {
      SharedPreferences.setMockInitialValues({});
      final content = await AnagramCourseContent.load(config);
      expect(
        await content.terminalLevel(),
        isNull,
        reason: '${config.progressId} gained a structural gap',
      );
    }
  });

  testWidgets('terminal course shows an explicit end and never wins', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'en',
      targetLanguage: 'ja',
    );
    final content = await AnagramCourseContent.load(config);
    expect(await content.terminalLevel(), 11);
    expect(await content.deal(11), isNull);
    expect(await content.deal(26), isNull);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${config.progressId}.level', 11);
    await tester.pumpWidget(
      MaterialApp(
        home: AllWordsScreen(state: state, courseConfig: config),
      ),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 80; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) break;
      }
    });
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(L.t('anagramCourseEnd')), findsOneWidget);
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
      final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
      await _spell(tester, board.letters, board.target);
      await tester.pumpAndSettle();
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

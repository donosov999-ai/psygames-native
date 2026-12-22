import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/runtime.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const foreign = AnagramCourseConfig(
  kind: AnagramCourseKind.foreign,
  baseLanguage: 'ru',
  targetLanguage: 'en',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('xyz.luan/audioplayers.global/events'),
          (_) async => null,
        );
  });

  testWidgets('a real classic win at 10 routes Next 11 to All Words', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final oldEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = oldEffects);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${foreign.progressId}.level', 10);
    final content = await AnagramCourseContent.load(foreign);
    final deal = (await content.deal(10))!;
    expect(deal.mode, AnagramMode.classic);
    await t.pumpWidget(
      MaterialApp(
        home: AnagramsScreen(state: state, courseConfig: foreign),
      ),
    );
    await _wait(t, find.byKey(const Key('game-start')));
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    for (var round = 0; round < deal.targets.length; round++) {
      await _wait(t, find.byType(AnagramBoard));
      final board = t.widget<AnagramBoard>(find.byType(AnagramBoard));
      await _typeWord(t, board.letters, board.target);
    }
    final next = find.byKey(const Key('level-result-next'));
    await _wait(t, next);
    expect(await store.readInt('${foreign.progressId}.level'), 11);
    expect((await content.deal(11))!.mode, AnagramMode.all);
    t.widget<LevelResult>(find.byType(LevelResult)).onNext!.call();
    await t.pumpAndSettle();
    await _wait(t, find.byType(AllWordsBoard));
    expect(find.byType(AllWordsScreen), findsOneWidget);
    expect(find.byType(AnagramsScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a real All Words win at 15 routes Next 16 to Crossword', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final oldEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = oldEffects);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${foreign.progressId}.level', 15);
    final content = await AnagramCourseContent.load(foreign);
    final deal = (await content.deal(15))!;
    expect(deal.mode, AnagramMode.all);
    await t.pumpWidget(
      MaterialApp(
        home: AllWordsScreen(state: state, courseConfig: foreign),
      ),
    );
    await _wait(t, find.byKey(const Key('game-start')));
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    await _wait(t, find.byType(AllWordsBoard));
    final letters = t.widget<AllWordsBoard>(find.byType(AllWordsBoard)).letters;
    for (final word in deal.targets) {
      await _typeWord(t, letters, word);
      await t.tap(find.byKey(const ValueKey('all-words-check')));
      await t.pump();
    }
    final next = find.byKey(const Key('level-result-next'));
    await _wait(t, next);
    expect(await store.readInt('${foreign.progressId}.level'), 16);
    expect((await content.deal(16))!.mode, AnagramMode.cross);
    t.widget<LevelResult>(find.byType(LevelResult)).onNext!.call();
    await t.pumpAndSettle();
    await _wait(t, find.byType(CrosswordBoard));
    expect(find.byType(CrosswordScreen), findsOneWidget);
    expect(find.byType(AllWordsScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a real Crossword win at 20 routes Next 21 to Square', (t) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final oldEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = oldEffects);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${foreign.progressId}.level', 20);
    final content = await AnagramCourseContent.load(foreign);
    final deal = (await content.deal(20))!;
    expect(deal.mode, AnagramMode.cross);
    await t.pumpWidget(
      MaterialApp(
        home: CrosswordScreen(state: state, courseConfig: foreign),
      ),
    );
    await _wait(t, find.byKey(const Key('game-start')));
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    await _wait(t, find.byType(CrosswordBoard));
    final letters = t
        .widget<CrosswordBoard>(find.byType(CrosswordBoard))
        .letters;
    for (final word in deal.targets) {
      await _typeWord(t, letters, word);
      await t.tap(find.byKey(const ValueKey('crossword-check')));
      await t.pump();
    }
    final next = find.byKey(const Key('level-result-next'));
    await _wait(t, next);
    expect(await store.readInt('${foreign.progressId}.level'), 21);
    expect((await content.deal(21))!.mode, AnagramMode.square);
    t.widget<LevelResult>(find.byType(LevelResult)).onNext!.call();
    await t.pumpAndSettle();
    await _wait(t, find.byType(RingBoard));
    expect(find.byType(RingScreen), findsOneWidget);
    expect(find.byType(CrosswordScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final config in [
    foreign,
    const AnagramCourseConfig(
      kind: AnagramCourseKind.foreign,
      baseLanguage: 'ru',
      targetLanguage: 'ja',
    ),
  ]) {
    testWidgets(
      '${config.targetLanguage}: a real Square win at 25 routes Next 26 to Classic',
      (t) async {
        SharedPreferences.setMockInitialValues({'language': 'ru'});
        await L.load('ru');
        final oldEffects = LevelResult.effects;
        LevelResult.effects = false;
        addTearDown(() => LevelResult.effects = oldEffects);
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        await store.writeInt('${config.progressId}.level', 25);
        final content = await AnagramCourseContent.load(config);
        final deal = (await content.deal(25))!;
        expect(deal.mode, AnagramMode.square);
        await t.pumpWidget(
          MaterialApp(
            home: RingScreen(state: state, courseConfig: config),
          ),
        );
        await _wait(t, find.byKey(const Key('game-start')));
        await t.tap(find.byKey(const Key('game-start')));
        await t.pump();
        await _wait(t, find.byType(RingBoard));
        final letters = t.widget<RingBoard>(find.byType(RingBoard)).letters;
        for (final word in deal.targets) {
          await _typeWord(t, letters, word);
          await t.tap(find.byKey(const ValueKey('ring-check')));
          await t.pump();
        }
        final next = find.byKey(const Key('level-result-next'));
        await _wait(t, next);
        expect(await store.readInt('${config.progressId}.level'), 26);
        expect((await content.deal(26))!.mode, AnagramMode.classic);
        t.widget<LevelResult>(find.byType(LevelResult)).onNext!.call();
        await t.pumpAndSettle();
        await _wait(t, find.byType(AnagramBoard));
        expect(find.byType(AnagramsScreen), findsOneWidget);
        expect(find.byType(RingScreen), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('double Next after a classic win continues the course once', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final oldEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = oldEffects);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${foreign.progressId}.level', 10);
    final content = await AnagramCourseContent.load(foreign);
    final deal = (await content.deal(10))!;
    final routes = _RouteReplacements();
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [routes],
        home: AnagramsScreen(state: state, courseConfig: foreign),
      ),
    );
    await _wait(t, find.byKey(const Key('game-start')));
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    for (var round = 0; round < deal.targets.length; round++) {
      await _wait(t, find.byType(AnagramBoard));
      final board = t.widget<AnagramBoard>(find.byType(AnagramBoard));
      await _typeWord(t, board.letters, board.target);
    }
    await _wait(t, find.byKey(const Key('level-result-next')));
    final onNext = t.widget<LevelResult>(find.byType(LevelResult)).onNext!;
    onNext();
    onNext();
    await t.pumpAndSettle();
    await _wait(t, find.byType(AllWordsBoard));
    expect(find.byType(AllWordsScreen), findsOneWidget);
    expect(find.byType(AnagramsScreen), findsNothing);
    expect(
      routes.count,
      1,
      reason: 'double Next must not push two continuation routes',
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('double Next after an All Words win continues the course once', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
    final oldEffects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = oldEffects);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('${foreign.progressId}.level', 15);
    final content = await AnagramCourseContent.load(foreign);
    final deal = (await content.deal(15))!;
    final routes = _RouteReplacements();
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [routes],
        home: AllWordsScreen(state: state, courseConfig: foreign),
      ),
    );
    await _wait(t, find.byKey(const Key('game-start')));
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    await _wait(t, find.byType(AllWordsBoard));
    final letters = t.widget<AllWordsBoard>(find.byType(AllWordsBoard)).letters;
    for (final word in deal.targets) {
      await _typeWord(t, letters, word);
      await t.tap(find.byKey(const ValueKey('all-words-check')));
      await t.pump();
    }
    await _wait(t, find.byKey(const Key('level-result-next')));
    final onNext = t.widget<LevelResult>(find.byType(LevelResult)).onNext!;
    onNext();
    onNext();
    await t.pumpAndSettle();
    await _wait(t, find.byType(CrosswordBoard));
    expect(find.byType(CrosswordScreen), findsOneWidget);
    expect(find.byType(AllWordsScreen), findsNothing);
    expect(
      routes.count,
      1,
      reason: 'double Next must not push two continuation routes',
    );
    expect(t.takeException(), isNull);
  });
}

class _RouteReplacements extends NavigatorObserver {
  var count = 0;

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    count++;
  }
}

Future<void> _typeWord(
  WidgetTester t,
  List<String> letters,
  String word,
) async {
  final available = letters.map((letter) => letter.toUpperCase()).toList();
  final used = <int>{};
  for (final letter in word.toUpperCase().characters) {
    final index = available.indexed
        .firstWhere((entry) => entry.$2 == letter && !used.contains(entry.$1))
        .$1;
    used.add(index);
    await t.tap(find.byKey(ValueKey('letter-$index')));
    await t.pump();
  }
}

Future<void> _wait(WidgetTester t, Finder finder) async {
  for (var attempt = 0; attempt < 75; attempt++) {
    if (finder.evaluate().isNotEmpty) break;
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 30));
  }
  expect(finder, findsOneWidget);
}

@Tags(['course-ui'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/runtime.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_screen.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/ring_screen.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _foreign = AnagramCourseConfig(
  kind: AnagramCourseKind.foreign,
  baseLanguage: 'ru',
  targetLanguage: 'en',
);
const _native = AnagramCourseConfig(
  kind: AnagramCourseKind.native,
  baseLanguage: 'ru',
  targetLanguage: 'ru',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    await L.load('ru');
  });

  for (final entry in {
    AnagramMode.classic: 1,
    AnagramMode.all: 11,
    AnagramMode.cross: 16,
    AnagramMode.square: 21,
  }.entries) {
    testWidgets('foreign ${entry.key.name} visibly links every translation', (
      tester,
    ) async {
      await _pump(tester, entry.key, _foreign, entry.value);
      final content = await AnagramCourseContent.load(_foreign);
      final deal = (await content.deal(entry.value))!;
      switch (entry.key) {
        case AnagramMode.classic:
          final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
          final hint = tester.widget<Text>(
            find.byKey(const Key('anagram-translation-hint')),
          );
          expect(hint.data, deal.translations[board.target.toLowerCase()]);
        case AnagramMode.all:
          for (final target in deal.targets) {
            final hint = tester.widget<Text>(
              find.byKey(Key('all-words-translation-$target')),
            );
            expect(hint.data, deal.translations[target]);
          }
        case AnagramMode.cross:
          final board = tester.widget<CrosswordBoard>(
            find.byType(CrosswordBoard),
          );
          for (final placed in board.crossword.words) {
            final hint = tester.widget<Text>(
              find.byKey(Key('crossword-translation-${placed.word}')),
            );
            expect(
              hint.data,
              contains(deal.translations[placed.word.toLowerCase()]),
            );
            final row = find.ancestor(
              of: find.byKey(Key('crossword-translation-${placed.word}')),
              matching: find.byType(Row),
            );
            expect(
              find.descendant(
                of: row,
                matching: find.text('${placed.r + 1},${placed.c + 1}'),
              ),
              findsOneWidget,
            );
          }
        case AnagramMode.guess:
          throw StateError('Guess Word is outside course tests');
        case AnagramMode.square:
          final board = tester.widget<RingBoard>(find.byType(RingBoard));
          for (final entry in {
            'top': board.ring.top,
            'right': board.ring.right,
            'bottom': board.ring.bottom,
            'left': board.ring.left,
          }.entries) {
            final hint = tester.widget<Text>(
              find.byKey(Key('ring-translation-${entry.key}')),
            );
            expect(hint.data, contains(deal.translations[entry.value]));
          }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('native ${entry.key.name} has no translation widgets', (
      tester,
    ) async {
      await _pump(tester, entry.key, _native, entry.value);
      expect(find.byKey(const Key('anagram-translation-hint')), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is Key &&
              widget.key.toString().contains('-translation-'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'foreign ${entry.key.name} fits a short screen and large text',
      (tester) async {
        await _pump(
          tester,
          entry.key,
          _foreign,
          entry.value,
          size: const Size(360, 640),
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  AnagramMode mode,
  AnagramCourseConfig config,
  int level, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = await SharedState.open();
  await SharedLevelStore(state).writeInt('${config.progressId}.level', level);
  final screen = switch (mode) {
    AnagramMode.classic => AnagramsScreen(state: state, courseConfig: config),
    AnagramMode.all => AllWordsScreen(state: state, courseConfig: config),
    AnagramMode.cross => CrosswordScreen(state: state, courseConfig: config),
    AnagramMode.square => RingScreen(state: state, courseConfig: config),
    AnagramMode.guess => throw StateError('Guess Word is outside courses'),
  };
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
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
  await tester.pumpAndSettle();
}

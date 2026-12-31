import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_crossword/bank.dart';
import 'package:psygames_flutter/games/word_crossword/model.dart';
import 'package:psygames_flutter/games/word_crossword/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const filled = {
    (row: 1, column: 0): 'C',
    (row: 1, column: 1): 'A',
    (row: 1, column: 2): 'T',
    (row: 0, column: 1): 'B',
    (row: 2, column: 1): 'R',
  };

  test(
    'Scrabble rejects extra maximal runs even when the supplied words exist',
    () {
      const board = WordCrosswordBoard(
        height: 3,
        width: 3,
        words: ['CAT', 'BAR'],
      );
      expect(board.accepts(filled), isTrue);
      expect(board.accepts({...filled, (row: 0, column: 2): 'T'}), isFalse);
    },
  );

  test('diagramless requires exact numbered starts and rotational shape', () {
    const board = WordCrosswordBoard(
      height: 3,
      width: 3,
      words: ['CAT', 'BAR'],
      rotational: true,
      clues: {
        (start: (row: 0, column: 1), down: true, length: 3),
        (start: (row: 1, column: 0), down: false, length: 3),
      },
    );
    expect(board.accepts(filled), isTrue);
    const tooWide = WordCrosswordBoard(
      height: 3,
      width: 4,
      words: ['CAT', 'BAR'],
      rotational: true,
    );
    expect(tooWide.accepts(filled), isFalse);
  });

  for (final (id, bank) in [
    ('075', diagramlessBanks),
    ('243', scrabbleBanks),
  ]) {
    for (final entry in bank.entries) {
      test('WW-$id ${entry.key} authored fields have a unique layout', () {
        for (final board in entry.value) {
          final answers = board.solutions().toList();
          expect(answers, hasLength(1), reason: board.words.join(', '));
          final answer = answers.single;
          expect(board.accepts(answer), isTrue);
          final forced = answer.keys.firstWhere(
            (cell) => !board.givens.containsKey(cell),
          );
          expect(board.accepts({...answer}..remove(forced)), isFalse);
        }
      });
    }
  }

  for (final mode in [
    WordCrosswordMode.diagramless,
    WordCrosswordMode.scrabble,
    WordCrosswordMode.kropki,
  ]) {
    testWidgets(
      '${mode.name} resumes a placement and counts a completed field',
      (t) async {
        const locale = 'en';
        SharedPreferences.setMockInitialValues({'language': locale});
        await t.runAsync(() => L.load(locale));
        final state = await SharedState.open();
        final board = mode.bank(locale)!.first;
        final answer = board.solutions().single;
        final placements = board.runs(answer).toList();
        final key = SharedState.levelKey(
          mode.progressId(locale),
          state.activeProfile,
        );
        await t.binding.setSurfaceSize(const Size(312, 730));
        addTearDown(() => t.binding.setSurfaceSize(null));

        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          await t.ensureVisible(target);
          await t.tap(target);
          await t.pumpAndSettle();
        }

        Future<void> open() async {
          LevelLadder.newScreen();
          await t.pumpWidget(
            MaterialApp(
              theme: appShellTheme(state),
              home: WordCrosswordScreen(state: state, mode: mode),
            ),
          );
          await t.pumpAndSettle();
          await tap('game-start');
        }

        var down = false;
        Future<void> place(CrosswordRun word) async {
          await tap('word-crossword-word-${word.text}');
          if (word.down != down) {
            await tap('word-crossword-direction');
            down = !down;
          }
          await tap(
            'word-crossword-cell-${word.start.row}-${word.start.column}',
          );
        }

        await open();
        await place(placements.first);
        expect(state.get(key), isNull);
        expect(find.text('1/2'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        down = false;
        await open();
        expect(find.text('1/2'), findsOneWidget);
        await place(placements.last);
        expect(state.get(key), '2');
      },
    );
  }
}

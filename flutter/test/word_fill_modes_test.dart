import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/double_crossword/bank.dart';
import 'package:psygames_flutter/games/jump_crossword/bank.dart';
import 'package:psygames_flutter/games/word_fill/screen.dart';
import 'package:psygames_flutter/games/word_labyrinth/bank.dart';
import 'package:psygames_flutter/games/word_snakes/bank.dart';
import 'package:psygames_flutter/games/word_labyrinth/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (locale, bank) in doubleCrosswordBanks.entries.map(
    (e) => (e.key, e.value),
  )) {
    test('WW-092 $locale solves two touching crossword components', () {
      for (final board in bank) {
        final filled = board.solutions().single;
        expect(board.accepts(filled), isTrue);
        expect(board.accepts({...filled}..remove(filled.keys.first)), isFalse);
        final hidden = filled.keys.firstWhere(
          (cell) => !board.givens.containsKey(cell),
        );
        expect(
          board.accepts({...filled, hidden: board.shownLetters.first}),
          isFalse,
        );
      }
    });
  }

  for (final (locale, bank) in wordLabyrinthBanks.entries.map(
    (e) => (e.key, e.value),
  )) {
    test(
      'WW-294 $locale fills each spiral in order and skips blocked cells',
      () {
        for (final board in bank) {
          final filled = board.solutions().single;
          expect(board.accepts(filled), isTrue);
          expect(
            board.accepts({
              ...filled,
              board.blocked.first: filled.values.first,
            }),
            isFalse,
          );
        }
      },
    );
  }

  test(
    'WW-294 rejects a letter repeated in a row even across different spirals',
    () {
      const board = WordLabyrinthBoard(
        width: 4,
        height: 1,
        spirals: [
          [(row: 0, column: 0), (row: 0, column: 1)],
          [(row: 0, column: 2), (row: 0, column: 3)],
        ],
        words: ['AT', 'AM'],
        blocked: {},
        givens: {},
      );
      const filled = {
        (row: 0, column: 0): 'A',
        (row: 0, column: 1): 'T',
        (row: 0, column: 2): 'A',
        (row: 0, column: 3): 'M',
      };
      expect(board.accepts(filled), isFalse);
    },
  );

  for (final mode in WordFillMode.values) {
    for (final locale in ['ru', 'en']) {
      testWidgets('${mode.name} $locale resumes and counts on the last entry', (
        t,
      ) async {
        SharedPreferences.setMockInitialValues({'language': locale});
        await t.runAsync(() => L.load(locale));
        final state = await SharedState.open();
        final (answer, givens) = switch (mode) {
          WordFillMode.jumping => (
            jumpingCrosswordBanks[locale]!.first.solutions().single,
            jumpingCrosswordBanks[locale]!.first.givens,
          ),
          WordFillMode.doubleCrossword => (
            doubleCrosswordBanks[locale]!.first.solutions().single,
            doubleCrosswordBanks[locale]!.first.givens,
          ),
          WordFillMode.scrabbleSnakes => (
            scrabbleSnakesBanks[locale]!.first.solutions().single,
            scrabbleSnakesBanks[locale]!.first.starts,
          ),
          WordFillMode.labyrinth => (
            wordLabyrinthBanks[locale]!.first.solutions().single,
            wordLabyrinthBanks[locale]!.first.givens,
          ),
        };
        final progress = SharedState.levelKey(
          mode.progressId(locale),
          state.activeProfile,
        );
        final edits = answer.entries
            .where((entry) => !givens.containsKey(entry.key))
            .toList();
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
              home: WordFillScreen(state: state, mode: mode),
            ),
          );
          await t.pumpAndSettle();
          await tap('game-start');
        }

        await open();
        for (final (index, entry) in edits.indexed) {
          await tap('word-fill-cell-${entry.key.row}-${entry.key.column}');
          await tap('word-fill-letter-${entry.value}');
          if (index == 0) {
            expect(state.get(progress), isNull);
            await t.pumpWidget(const SizedBox());
            await open();
          }
        }
        expect(state.get(progress), '2');
      });
    }
  }
}

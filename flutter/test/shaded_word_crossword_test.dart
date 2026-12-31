import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_crossword/fragment_crossword.dart';
import 'package:psygames_flutter/games/word_crossword/screen.dart';
import 'package:psygames_flutter/games/word_crossword/shaded.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (locale, boards) in fragmentCrosswordBanks.entries.map(
    (e) => (e.key, e.value),
  )) {
    test('fragment completion key applies in both directions in $locale', () {
      for (final candidate in boards) {
        final board = candidate as FragmentCrosswordBoard;
        final answer = board.solutions().single;
        expect(board.accepts(answer), isTrue);
        final missing = FragmentCrosswordBoard(
          height: board.height,
          width: board.width,
          words: board.words,
          givens: board.givens,
          fragments: {...board.fragments}..remove(board.fragments.first),
          completions: board.completions,
        );
        expect(missing.accepts(answer), isFalse);
        final unmarked = board
            .blanks(answer)
            .union(answer.keys.toSet())
            .firstWhere((cell) => !board.fragments.contains(cell));
        final falseMark = FragmentCrosswordBoard(
          height: board.height,
          width: board.width,
          words: board.words,
          givens: board.givens,
          fragments: {...board.fragments, unmarked},
          completions: board.completions,
        );
        expect(falseMark.accepts(answer), isFalse);
      }
    });
  }

  for (final (locale, mode) in [
    ('ru', WordCrosswordMode.x),
    ('en', WordCrosswordMode.fragments),
  ]) {
    testWidgets('${mode.name} credits once after the final shade and resumes', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({'language': locale});
      await t.runAsync(() => L.load(locale));
      final state = await SharedState.open();
      final key = SharedState.levelKey(
        mode.progressId(locale),
        state.activeProfile,
      );
      final board = mode.bank(locale)!.first as ShadedCrosswordBoard;
      final answer = board.solutions().single;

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
            home: WordCrosswordScreen(state: state, mode: mode),
          ),
        );
        await t.pumpAndSettle();
        await tap('game-start');
      }

      await open();
      var down = false;
      for (final word in board.runs(answer)) {
        await tap('word-crossword-word-${word.text}');
        if (word.down != down) {
          await tap('word-crossword-direction');
          down = !down;
        }
        await tap('word-crossword-cell-${word.start.row}-${word.start.column}');
      }
      expect(state.get(key), isNull);
      final shade = board.blanks(answer).toList();
      await tap('word-crossword-shade');
      await tap('word-crossword-cell-${shade.first.row}-${shade.first.column}');
      await t.pumpWidget(const SizedBox());
      await open();
      await tap('word-crossword-shade');
      for (final cell in shade.skip(1)) {
        await tap('word-crossword-cell-${cell.row}-${cell.column}');
      }
      expect(state.get(key), '2');
    });
  }
}

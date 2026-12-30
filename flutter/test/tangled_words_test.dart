import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/letter_walk/screen.dart';
import 'package:psygames_flutter/games/letter_walk/tangled.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final entry in tangledWordsBanks.entries) {
    test('${entry.key} Tangled Words boards have one valid fill', () {
      for (final (index, board) in entry.value.indexed) {
        final answers = board.solutions().take(2).toList();
        expect(answers, hasLength(1), reason: '${entry.key} ${index + 1}');
        final solution = answers.single;
        expect(board.accepts(solution), isTrue);
        final unused = board.blanks.firstWhere(
          (cell) => !solution.containsKey(cell),
        );
        expect(
          board.accepts({...solution, unused: board.options.first}),
          isFalse,
        );
        expect(
          board.accepts({...solution}..remove(solution.keys.first)),
          isFalse,
        );
      }
    });
  }

  test(
    'WW-270 rejects a diagonal, wrong arrow, and a vowel outside a circle',
    () {
      const board = TangledWordsBoard(
        ['C..', '...'],
        ['CAT'],
        vowels: 'AEIOU',
        circles: {1},
        arrows: {0: TangledArrow.right},
      );
      expect(board.accepts({1: 'A', 2: 'T'}), isTrue);
      expect(board.accepts({1: 'A', 3: 'T'}), isFalse);
      expect(board.accepts({3: 'A', 4: 'T'}), isFalse);
      const badArrow = TangledWordsBoard(
        ['CAT', '...'],
        ['CAT'],
        vowels: 'AEIOU',
        circles: {1},
        arrows: {0: TangledArrow.down},
      );
      expect(badArrow.accepts({}), isFalse);
    },
  );

  for (final locale in tangledWordsBanks.keys) {
    testWidgets('WW-270 $locale resumes the draft and wins with empty cells', (
      tester,
    ) async {
      const mode = LetterWalkMode.tangled;
      SharedPreferences.setMockInitialValues({'language': locale});
      await tester.runAsync(() => L.load(locale));
      final state = await SharedState.open();
      final key = SharedState.levelKey(
        mode.progressId(locale),
        state.activeProfile,
      );

      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> open() async {
        LevelLadder.newScreen();
        await tester.pumpWidget(
          MaterialApp(
            home: LetterWalkScreen(state: state, mode: mode),
          ),
        );
        await tester.pumpAndSettle();
        await tap('game-start');
      }

      await open();
      final board = tangledWordsBanks[locale]!.first;
      final answer = board.solutions().single.entries.single;
      final wrong = board.options.firstWhere(
        (letter) => letter != answer.value,
      );
      await tap('letter-walk-cell-${answer.key}');
      await tap('letter-walk-letter-$wrong');
      expect(state.get(key), isNull);
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(
        find.descendant(
          of: find.byKey(ValueKey('letter-walk-cell-${answer.key}')),
          matching: find.text(wrong),
        ),
        findsOneWidget,
      );
      await tap('letter-walk-cell-${answer.key}');
      await tap('letter-walk-letter-${answer.value}');
      expect(state.get(key), '2');
      expect(find.text('…'), findsWidgets);
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/letter_walk/model.dart';
import 'package:psygames_flutter/games/letter_walk/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a walk can revisit a cell after moving to a different neighbour', () {
    const board = LetterWalkBoard(['MZ', 'ZM'], ['MZMZ']);
    expect(board.findWord('MZMZ', const {}), [0, 1, 0, 1]);
    expect(board.findWord('MM', const {}), [0, 3]);
  });

  test('consecutive equal letters require separate neighbouring cells', () {
    const board = LetterWalkBoard(['BAL', 'XXX'], ['BALL']);
    expect(board.findWord('BALL', const {}), isNull);
    const doubled = LetterWalkBoard(['BAL', 'XX.'], ['BALL']);
    expect(doubled.solutions().single, {5: 'L'});
    expect(doubled.accepts({0: 'L'}), isFalse);
  });

  for (final mode in letterWalkBanks.entries) {
    for (final locale in mode.value.entries) {
      test(
        '${mode.key} ${locale.key} has one completion per original field',
        () {
          expect(locale.value, hasLength(5));
          for (final board in locale.value) {
            final answer = board.solutions().single;
            expect(board.accepts(answer), isTrue);
            expect(
              board.accepts({...answer}..remove(answer.keys.first)),
              isFalse,
            );
          }
        },
      );
    }
  }

  for (final mode in [LetterWalkMode.boggle, LetterWalkMode.cocktail]) {
    testWidgets(
      '${mode.name} accepts a correction and advances its own ladder',
      (t) async {
        const locale = 'en';
        final other = mode == LetterWalkMode.boggle
            ? LetterWalkMode.cocktail
            : LetterWalkMode.boggle;
        final otherKey = SharedState.levelKey(
          other.progressId(locale),
          'nzt48',
        );
        SharedPreferences.setMockInitialValues({
          'language': locale,
          otherKey: '3',
        });
        await t.runAsync(() => L.load(locale));
        final state = await SharedState.open();
        final levelKey = SharedState.levelKey(
          mode.progressId(locale),
          state.activeProfile,
        );
        final board = mode.bank(locale)!.first;
        final answer = board.solutions().single;
        final wrong = board.options.firstWhere(
          (letter) => letter != answer.values.single,
        );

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
              home: LetterWalkScreen(state: state, mode: mode),
            ),
          );
          await t.pumpAndSettle();
          await tap('game-start');
        }

        await open();
        await tap('letter-walk-letter-$wrong');
        expect(state.get(levelKey), isNull);
        await t.pumpWidget(const SizedBox());
        await open();
        final value = find.descendant(
          of: find.byKey(ValueKey('letter-walk-cell-${answer.keys.single}')),
          matching: find.text(wrong),
        );
        expect(value, findsOneWidget);
        await tap('letter-walk-letter-${answer.values.single}');
        expect(state.get(levelKey), '2');
        expect(state.get(otherKey), '3');
        expect(find.byKey(const Key('level-result-next')), findsOneWidget);
      },
    );
  }
}

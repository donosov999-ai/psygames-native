import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/common_letters/model.dart';
import 'package:psygames_flutter/games/common_letters/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('repeated letters count only up to the smaller multiplicity', () {
    expect(sharedLetterCount('НОННА', 'НАНА'), 3);
    expect(sharedLetterCount('LETTER', 'TATTLE'), 4);
    expect(sharedLetterCount('BALL', 'BALLOON'), 4);
    expect(sharedLetterCount('e\u0301te\u0301', 'e\u0301te'), 2);
  });

  for (final entry in commonLettersBanks.entries) {
    test('${entry.key} graphs have one solution and reject a swap', () {
      for (final board in entry.value) {
        final solution = board.solutions().single;
        expect(board.accepts(solution), isTrue);
        expect(
          board.accepts({...solution, 0: solution[1]!, 1: solution[0]!}),
          isFalse,
        );
      }
    });
  }

  testWidgets(
    'wrong final layout is correctable and unfinished layout resumes',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await tester.runAsync(() => L.load('en'));
      final state = await SharedState.open();
      final board = commonLettersBanks['en']!.first;
      final solution = board.solutions().single;
      final levelKey = SharedState.levelKey(
        'common_letters',
        state.activeProfile,
      );

      Future<void> tap(Key key) async {
        final target = find.byKey(key);
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> open() async {
        LevelLadder.newScreen();
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(state),
            home: CommonLettersScreen(state: state),
          ),
        );
        await tester.pumpAndSettle();
        await tap(const Key('game-start'));
      }

      Future<void> place(int node, String word) async {
        await tap(ValueKey('common-letters-node-$node'));
        await tap(ValueKey('common-letters-word-$word'));
      }

      await open();
      await place(0, solution[1]!);
      await place(1, solution[0]!);
      expect(find.text('2/3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open();
      expect(find.text('2/3'), findsOneWidget);
      await place(2, solution[2]!);
      expect(state.get(levelKey), isNull);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'common-letters-error-',
              ),
        ),
        findsWidgets,
      );
      await place(0, solution[0]!);
      await place(1, solution[1]!);
      expect(state.get(levelKey), '2');
      expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    },
  );
}

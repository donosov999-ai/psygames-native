import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/letter_weights/model.dart';
import 'package:psygames_flutter/games/letter_weights/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'every occurrence counts and different letters take distinct values',
    () {
      const board = LetterWeightBoard(
        minValue: 1,
        maxValue: 3,
        totals: {'ДУДКА': 10},
      );
      expect(board.sum('ДУДКА', {'Д': 2, 'У': 1, 'К': 3, 'А': 2}), 10);
      expect(board.accepts({'Д': 2, 'У': 1, 'К': 3, 'А': 2}), isFalse);
    },
  );

  test('the authored totals can pin down one complete assignment', () {
    const board = LetterWeightBoard(
      minValue: 1,
      maxValue: 3,
      totals: {'КОК': 7, 'КОТ': 6, 'ТОТ': 5, 'ОКО': 5},
    );
    expect(board.solutions().single, {'К': 3, 'О': 1, 'Т': 2});
    expect(board.accepts({'К': 2, 'О': 3, 'Т': 1}), isFalse);
  });

  for (final entry in letterWeightBanks.entries) {
    test(
      '${entry.key} totals have one assignment across their whole range',
      () {
        for (final board in entry.value) {
          expect(board.accepts(board.solutions().single), isTrue);
        }
      },
    );
  }

  testWidgets('wrong sum stays editable and valid numeric inputs count once', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await t.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    final key = SharedState.levelKey('letter_weights', state.activeProfile);
    final board = letterWeightBanks['en']!.first;
    final answer = board.solutions().single;
    final letters = answer.keys.toList();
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
          home: LetterWeightsScreen(state: state),
        ),
      );
      await t.pumpAndSettle();
      await tap('game-start');
    }

    Future<void> assign(String letter, int value) async {
      await tap('letter-weights-cell-$letter');
      await tap('letter-weights-digit-$value');
    }

    await open();
    await assign(letters[0], answer[letters[1]]!);
    expect(find.byKey(const Key('letter-weights-error-EYE')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('1/3'), findsOneWidget);

    await assign(letters[1], answer[letters[0]]!);
    await assign(letters[2], answer[letters[2]]!);
    expect(state.get(key), isNull);
    expect(find.byKey(const Key('letter-weights-error-EYE')), findsOneWidget);
    await assign(letters[0], answer[letters[0]]!);
    await assign(letters[1], answer[letters[1]]!);
    expect(state.get(key), '2');
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mobile_balance/model.dart';
import 'package:psygames_flutter/games/mobile_balance/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const answers = [
    [20, 8, 12, 2, 6, 9, 3],
    [26, 18, 8, 6, 12, 2, 4, 3, 9],
  ];

  test('either mobile accepts the known solution and conserves weights', () {
    for (final (i, board) in MobileBalance.levels().indexed) {
      for (final (node, weight) in answers[i].indexed) {
        if (!board.given.containsKey(node)) {
          expect(board.setWeight(node, weight), isTrue);
        }
      }
      expect(board.solved, isTrue);
      expect(board.setWeight(0, null), isFalse);
      expect(board.setWeight(1, answers[i].last), isFalse);
      expect(board.setWeight(1, null), isTrue);
      expect(board.solved, isFalse);
    }
  });

  test('a correct total with incorrect torque is rejected', () {
    final board = MobileBalance.levels().first;
    expect(board.setWeight(1, 12), isTrue);
    expect(board.setWeight(2, 8), isTrue);
    expect(board.leverCorrect(0), isFalse);
  });

  testWidgets('placing the visible weights completes the first mobile', (
    tester,
  ) async {
    L.useForTest('en', {'mobileBalance': 'Balance Mobile'});
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: MobileBalanceScreen()));
    await tester.pumpAndSettle();
    for (final node in [1, 2, 4, 5, 6]) {
      final chip = find.widgetWithText(ChoiceChip, '${answers.first[node]}');
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pump();
      final target = find.byKey(ValueKey('mobile-weight-$node'));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pump();
    }
    expect(find.text('Every lever balances'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/exact_expression.dart';
import 'package:psygames_flutter/games/math_slider/paired_expressions.dart';
import 'package:psygames_flutter/games/math_slider/paired_expressions_screen.dart';
import 'package:psygames_flutter/games/math_slider/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const firstPattern = '?-??+?*?';
const secondPattern = '?+?*(??+?)';
// Source check for the open target, not a clue shipped in the mode.
const fullPattern = '?*?+?*??*?-?+?*???+??';

void main() {
  test(
    'exact parser respects grouping, precedence and rational arithmetic',
    () {
      expect(ExactExpression.evaluate('1+4*(15+9)').toString(), '97');
      expect(ExactExpression.evaluate('1/3+1/6').toString(), '1/2');
      expect(ExactExpression.evaluate('12/3/2').toString(), '2');
      expect(ExactExpression.evaluate('-(1+4)*2').toString(), '-10');
      for (final invalid in [
        '',
        '4+',
        '(4',
        '2(3)',
        '2)',
        '02',
        '1/(2-2)',
        '3.1',
      ]) {
        expect(ExactExpression.evaluate(invalid), isNull, reason: invalid);
      }
    },
  );

  test('both digit streams have exactly the same operator template', () {
    expect(
      PairedExpressions.spell(firstPattern, PairedExpressions.pi),
      '1-41+5*9',
    );
    expect(
      PairedExpressions.spell(firstPattern, PairedExpressions.e),
      '7-18+2*8',
    );
    expect(
      PairedExpressions.stages[0].result(firstPattern),
      PairedResult.solved,
    );
    expect(
      PairedExpressions.stages[1].result(secondPattern),
      PairedResult.solved,
    );
    expect(fullPattern.length, 21);
    expect(
      PairedExpressions.stages[2].result(fullPattern),
      PairedResult.solved,
    );
  });

  test(
    'one correct stream, an invalid expression and an overlong solution lose',
    () {
      final first = PairedExpressions.stages.first;
      expect(first.evaluate('?+?').pi.toString(), '5');
      expect(first.evaluate('?+?').e.toString(), '8');
      expect(first.result('?+?'), PairedResult.different);
      expect(first.result('(?'), PairedResult.invalid);
      expect(first.result('5'), PairedResult.invalid);
      expect(first.result('($firstPattern)'), PairedResult.overBudget);
    },
  );

  testWidgets(
    'Math Slider settings open the paired editor and accept its first target',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: MathSliderScreen(state: state)),
      );
      await tester.pumpAndSettle();
      final entry = find.text('Number from π and e');
      await Scrollable.ensureVisible(tester.element(entry), alignment: 0.55);
      await tester.pumpAndSettle();
      await tester.tap(entry.hitTestable());
      await tester.pumpAndSettle();
      // Кнопка ведёт на общий вход режима, партию начинает «Начать».
      await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
      await tester.pumpAndSettle();
      expect(find.byType(PairedExpressionsScreen), findsOneWidget);

      Future<void> tapKey(String key) async {
        final button = find.byKey(ValueKey(key));
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      for (final token in firstPattern.split('')) {
        await tapKey(
          token == '?' ? 'paired-next-digit' : 'paired-symbol-$token',
        );
      }
      expect(find.byKey(const Key('paired-check')), findsNothing);
      expect(find.text('Both lines are correct'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MathSliderScreen), findsOneWidget);
    },
  );
}

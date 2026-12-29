import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/math_slider/expression_strips_screen.dart';
import 'package:psygames_flutter/games/math_slider/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:psygames_flutter/games/math_slider/expression_strips.dart';

bool solve(ExpressionStrips deal, int column) {
  if (column == ExpressionStrips.columns) return deal.solved;
  if (column == 2 || column == 5) return solve(deal, column + 1);
  for (var i = 0; i < deal.rows; i++) {
    if (solve(deal, column + 1)) return true;
    deal.shift(column, 1);
  }
  return false;
}

void main() {
  testWidgets('personal Math Slider home opens and returns from strips', (
    tester,
  ) async {
    await tester.runAsync(() => L.load('en'));
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(home: MathSliderScreen(state: state)));
    await tester.pumpAndSettle();
    final entry = find.text('Arithmetic strips');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(ExpressionStripsScreen), findsOneWidget);
    expect(find.byTooltip('Up · 1'), findsNothing);
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Up · 1'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MathSliderScreen), findsOneWidget);
  });

  test('a move rotates one column without reordering the nine columns', () {
    final deal = ExpressionStrips(Random(4));
    final before = [
      for (var col = 0; col < ExpressionStrips.columns; col++)
        [for (var row = 0; row < deal.rows; row++) deal.symbol(row, col)],
    ];
    deal.shift(3, 1);
    for (var col = 0; col < ExpressionStrips.columns; col++) {
      for (var row = 0; row < deal.rows; row++) {
        final originalRow = col == 3 ? (row + 1) % deal.rows : row;
        expect(deal.symbol(row, col), before[col][originalRow]);
      }
    }

    expect(solve(deal, 0), isTrue);
    var broken = false;
    // At least one of the ones columns can be rotated out of a true result.
    for (final col in [1, 4, 8]) {
      deal.shift(col, 1);
      if (deal.score < deal.rows) {
        broken = true;
        expect(deal.solved, isFalse);
        break;
      }
      deal.shift(col, -1);
    }
    expect(broken, isTrue);
  });

  test('the challenge has a strict optimum of two out of three rows', () {
    final deal = ExpressionStrips.challenge();
    expect(deal.rows, 3);
    expect(deal.score, lessThan(2));
    expect(deal.solved, isFalse);
    final strips = [
      for (var col = 0; col < ExpressionStrips.columns; col++)
        [for (var row = 0; row < deal.rows; row++) deal.symbol(row, col)],
    ];
    var best = 0;
    for (var arrangement = 0; arrangement < 19683; arrangement++) {
      var remainder = arrangement;
      final offsets = List.generate(9, (_) {
        final offset = remainder % 3;
        remainder ~/= 3;
        return offset;
      });
      var score = 0;
      for (var row = 0; row < 3; row++) {
        final equation = List.generate(
          9,
          (col) => strips[col][(row + offsets[col]) % 3],
        ).join();
        final a = int.parse(equation.substring(0, 2));
        final b = int.parse(equation.substring(3, 5));
        final c = int.parse(equation.substring(6));
        final value = switch (equation[2]) {
          '+' => a + b,
          '−' => a - b,
          '×' => a * b,
          _ => throw StateError(equation),
        };
        if (value == c) score++;
      }
      best = max(best, score);
    }
    expect(best, 2);
    expect(deal.target, best);
    deal.shift(0, -1);
    expect(deal.score, 2);
    expect(deal.solved, isTrue);
  });

  test('deals begin unsolved and column rotations can solve every row', () {
    for (var seed = 0; seed < 40; seed++) {
      final deal = ExpressionStrips(Random(seed));
      expect(deal.solved, isFalse, reason: 'seed $seed');
      expect(solve(deal, 0), isTrue, reason: 'seed $seed');
      expect(deal.score, deal.rows);
    }
  });
}

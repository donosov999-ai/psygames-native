import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/growth_grid_screen.dart';
import 'package:psygames_flutter/games/diogen/segment_multiplication_screen.dart';
import 'package:psygames_flutter/games/math_slider/prime_combinations_screen.dart';
import 'package:psygames_flutter/games/sudoku/keypad.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GamePreset.clear();
    LevelLadder.newScreen();
  });

  Future<void> tap(WidgetTester t, String key) async {
    final button = find.byKey(ValueKey(key));
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pump();
  }

  testWidgets('growth grid keeps decimal digits and erases a draft from the end', (t) async {
    await t.pumpWidget(const MaterialApp(home: GrowthGridScreen()));
    await t.pumpAndSettle();
    await tap(t, 'growth-digit-2');
    await tap(t, 'growth-digit-5');
    expect(find.text('25'), findsOneWidget);
    await tap(t, 'erase');
    expect(find.text('25'), findsNothing);
    expect(find.text('2'), findsWidgets);
  });

  testWidgets('segments show errors and award the last correct digit', (t) async {
    await t.pumpWidget(const MaterialApp(home: SegmentMultiplicationScreen()));
    await t.pumpAndSettle();
    expect(find.byType(SudokuKeys), findsOneWidget);
    expect(find.byKey(const Key('segment-times-check')), findsNothing);
    await tap(t, 'segment-times-digit-3');
    expect(find.byType(LevelResult), findsNothing);
    for (final (row, word) in ['28', '9', '252', '252'].indexed) {
      for (final (col, digit) in word.split('').indexed) {
        await tap(t, 'segment-times-cell-$row-$col');
        await tap(t, 'segment-times-digit-$digit');
      }
    }
    await t.pumpAndSettle();
    expect(find.byType(LevelResult), findsOneWidget);
    expect(await SharedLevelStore(await SharedState.open()).readStars(
      'segment_multiplication',
    ), {1: 3});
  });

  testWidgets('prime score updates and the last digit awards the result', (t) async {
    await t.pumpWidget(const MaterialApp(home: PrimeCombinationsScreen()));
    await t.pumpAndSettle();
    expect(find.byType(SudokuKeys), findsOneWidget);
    expect(find.byKey(const Key('prime-combinations-check')), findsNothing);
    for (final (i, number) in ['25', '115', '121', '133'].indexed) {
      await tap(t, 'prime-combinations-slot-$i');
      for (final digit in number.split('')) {
        await tap(t, 'prime-combinations-digit-$digit');
      }
    }
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prime-combinations-solved')), findsOneWidget);
    expect(await SharedLevelStore(await SharedState.open()).readStars(
      'prime_combinations',
    ), {1: 3});
  });
}

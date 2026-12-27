import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/keypad.dart';

/// Раскладка общей клавиатуры цифр — стандарт игры, строка «Ввод чисел» в `GAME_STANDARDS.md`:
/// `1 2 3 4 5` сверху, `6 7 8 9 ⌫` снизу. Её берут все числовые игры, поэтому сдвиг одной
/// клавиши меняет привычку игрока сразу везде.
void main() {
  for (final width in [320.0, 390.0, 430.0, 820.0]) {
    testWidgets('🔴 цифры стоят в два привычных ряда · ширина $width', (t) async {
      t.view.physicalSize = Size(width, 700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SudokuKeys(n: 9, onDigit: (_) {}, onErase: () {}, onPaint: (_) {}),
        ),
      ));
      final rows = <double, List<(double, String)>>{};
      for (final key in [for (var v = 1; v <= 9; v++) 'digit$v', 'erase']) {
        final at = t.getCenter(find.byKey(Key(key)).hitTestable());
        (rows[at.dy] ??= []).add((at.dx, key));
      }
      final shown = [
        for (final y in rows.keys.toList()..sort())
          [for (final (_, key) in rows[y]!..sort((a, b) => a.$1.compareTo(b.$1))) key],
      ];
      expect(shown, [
        ['digit1', 'digit2', 'digit3', 'digit4', 'digit5'],
        ['digit6', 'digit7', 'digit8', 'digit9', 'erase'],
      ]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('zero goes before erase and keeps the classic zero code', (t) async {
    t.view.physicalSize = const Size(820, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final values = <int>[];
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SudokuKeys(
      n: 9, zero: true, onDigit: values.add, onErase: () {}, onPaint: (_) {},
    ))));
    final zero = find.byKey(const Key('digit0'));
    final erase = find.byKey(const Key('erase'));
    final seven = find.byKey(const Key('digit7'));
    expect(t.getCenter(seven).dy, t.getCenter(zero).dy);
    expect(t.getCenter(zero).dy, t.getCenter(erase).dy);
    expect(t.getCenter(zero).dx, lessThan(t.getCenter(erase).dx));
    await t.tap(zero);
    expect(values, [10]);
  });
}

// ЯПОНСКИЙ КРОССВОРД: НЕВЕРНАЯ КЛЕТКА ГОРИТ СРАЗУ (решение Дениса 07.12.2026).
//
// Мутация: `markMistakes` возвращает кадр без перекраски → краснеет «неверная клетка».
// Мутация: `solvedFrame` не отменяет решение → краснеет «доска после снятия решения прежняя».
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/mistakes.dart';

void main() {
  final libPath = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
  late TathamEngine engine;
  late int game;

  setUpAll(() {
    if (!File(libPath).existsSync()) {
      final res = Process.runSync('bash', ['tool/build_tatham.sh'], workingDirectory: Directory.current.path);
      if (!File(libPath).existsSync()) fail('движок не собран: bash tool/build_tatham.sh\n${res.stdout}\n${res.stderr}');
    }
    engine = TathamEngine.open(libPath);
    game = engine.indexOf('Pattern');
  });

  // Поле 5×5, зерно 7: решение первой строки — «. . # # .» (подсказка «2»).
  // Клетка (столбец c, строка 0) — центр (114 + 24·c, 114); внутренняя заливка (0,0) — «104 104 22 22».
  Map<String, int> deal() {
    expect(engine.start(game, '5x5', 7), isTrue);
    final before = engine.statePos;
    final solution = patternCells(solvedFrame(engine) ?? const []);
    expect(engine.statePos, before, reason: 'доска после снятия решения прежняя');
    expect(engine.status, 0, reason: 'партия не решена за игрока');
    expect(solution.length, 25);
    return solution;
  }

  test('пустая доска — ни одной ошибки', () {
    final solution = deal();
    expect(mistakeCount(engine.draw(), solution), 0);
    expect(markMistakes(engine.draw(), solution).where((s) => s.endsWith(' 7')), isEmpty);
  });

  test('неверная клетка горит цветом ошибки сразу после хода', () {
    final solution = deal();
    engine.tap(114, 114); // (0,0) по решению пустая — закрашиваю
    final marked = markMistakes(engine.draw(), solution);
    expect(marked, contains('R 104 104 22 22 7'));
    expect(mistakeCount(engine.draw(), solution), 1);
  });

  test('верная клетка не горит', () {
    final solution = deal();
    engine.tap(162, 114); // (2,0) по решению закрашена
    expect(mistakeCount(engine.draw(), solution), 0);
  });

  test('крестик на клетке, которая по решению закрашена, — тоже ошибка', () {
    final solution = deal();
    engine.tap(162, 114, right: true);
    expect(mistakeCount(engine.draw(), solution), 1);
  });

  test('лестница начинается с лёгкого поля 5×5', () {
    final modes = jsonDecode(File('assets/puzzles/modes.json').readAsStringSync()) as Map<String, dynamic>;
    final steps = [for (final s in modes['Pattern']['steps'] as List) (s as Map)['params']];
    expect(steps.first, '5x5');
    expect(steps.take(3), ['5x5', '7x7', '10x10']);
    for (final p in steps) {
      expect(engine.start(game, p as String, 61202), isTrue, reason: p);
    }
  });
}

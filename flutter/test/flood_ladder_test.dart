import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';

/// «Заливка» растёт до 30-го уровня (24.12.2026): раньше лестница кончалась на седьмом.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('с 7-го по 30-й уровень решение становится длиннее, поле — не мельче прежнего', () async {
    await PuzzleModes.load();
    final lib = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
    if (!File(lib).existsSync()) Process.runSync('bash', ['tool/build_tatham.sh']);
    final engine = TathamEngine.open(lib);
    final game = engine.indexOf('Flood');
    final steps = PuzzleModes.all['Flood']!.steps;
    expect(steps.length, 30);
    expect(steps.map((s) => s.params).toSet().length, 30);

    // Предел ходов считает сам движок: длина его решения (запас m0) — это и есть трудность.
    double plan(PuzzleStep s) {
      var sum = 0;
      for (var seed = 1; seed <= 30; seed += 1) {
        expect(engine.start(game, s.params, 9000 + seed), isTrue, reason: s.params);
        final status = engine.draw().firstWhere((l) => l.startsWith('T '));
        sum += int.parse(RegExp(r'(\d+)\D*$').firstMatch(status)!.group(1)!);
      }
      return sum / 30;
    }

    final plans = [for (final s in steps.skip(6)) plan(s)];
    for (var i = 1; i < plans.length; i += 1) {
      // Соседние ступени отличаются на 0,2–1,9 хода; разброс среднего по 30 полям — до 0,8.
      expect(plans[i], greaterThan(plans[i - 1] - .8), reason: 'уровень ${i + 7}: $plans');
      if (i >= 4) expect(plans[i], greaterThan(plans[i - 4]), reason: 'уровень ${i + 7}: $plans');
    }
    expect(plans.last, greaterThan(plans.first + 12));
    for (final s in steps) {
      expect(int.parse(s.params.split('x').first), lessThanOrEqualTo(16));
    }
  });
}

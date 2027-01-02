import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/quick_count/free.dart';
import 'package:psygames_flutter/games/quick_count/model.dart';

void main() {
  test('🔴 раздача «Вразброс» честная: ответ верен, есть среди кнопок, задания приходят по уровням', () {
    for (final level in [1, 7, 8, 13, 14, 19, 20, 24, 41, 100]) {
      final rnd = math.Random(level);
      final met = <CountTask>{};
      final correct = <int, int>{};
      for (var i = 0; i < 600; i += 1) {
        final d = drawFree(level, rnd);
        met.add(d.task);
        final own = d.own.fold(0, (a, b) => a + b), other = d.other.fold(0, (a, b) => a + b);
        expect(d.correct, switch (d.task) {
          CountTask.count || CountTask.sum => own,
          CountTask.colour => d.amber ? other : own,
          CountTask.more => other > own ? 1 : 0,
        });
        if (d.task == CountTask.more) {
          expect(own, isNot(other), reason: 'поровну — вопрос без ответа');
          correct[d.correct] = (correct[d.correct] ?? 0) + 1;
        }
        expect(d.window, contains(d.correct), reason: 'L$level ${d.task} ${d.window}');
        expect(d.window.length, d.task == CountTask.more ? 2 : lessThanOrEqualTo(answerMax));
        expect(d.window.length, greaterThan(1));
        expect(math.max(own, 0) + other, lessThanOrEqualTo(maxDots));
      }
      expect(met, freeTasks(level).toSet(), reason: 'L$level');
      if (correct.isNotEmpty) {
        expect(correct[0]! / (correct[0]! + correct[1]!), inInclusiveRange(.35, .65), reason: 'цвет не выдаёт ответ');
      }
    }
  });

  test('🔴 показ «Вразброс» с уровнем короче, но не опускается ниже 0,35 с', () {
    for (var level = 1; level < 300; level += 1) {
      expect(freeParams(level + 1).exposureMs, lessThanOrEqualTo(freeParams(level).exposureMs));
      expect(freeParams(level).exposureMs, greaterThanOrEqualTo(350));
    }
    for (var level = 1; level <= 5; level += 1) {
      expect(freeParams(level).exposureMs, exposureMsFor(level), reason: 'первые уровни не быстрее «Сетки»');
    }
  });

  test('🔴 шары «Вразброс» не слипаются и не выходят за поле', () {
    for (final (w, h) in [(280.0, 250.0), (378.0, 378.0), (378.0, 520.0)]) {
      for (final level in [1, 10, 20, 60]) {
        final r = freeRadius(level, w, h);
        for (var seed = 0; seed < 60; seed += 1) {
          final dots = freePlaces(freeParams(level).maxN, w, h, r, seed);
          for (var i = 0; i < dots.length; i += 1) {
            expect(dots[i].x >= r && dots[i].x <= w - r && dots[i].y >= r && dots[i].y <= h - r, isTrue);
            for (var j = i + 1; j < dots.length; j += 1) {
              final gap = math.sqrt(math.pow(dots[i].x - dots[j].x, 2) + math.pow(dots[i].y - dots[j].y, 2));
              expect(gap, greaterThan(r * 2.2), reason: 'L$level ${w}x$h раздача $seed: $i и $j');
            }
          }
        }
      }
    }
  });

  test('🔴 тройки разбора берут каждый шар ровно раз', () {
    for (var n = 0; n <= maxDots; n += 1) {
      final groups = countInThrees(freePlaces(n, 378, 378, 15, n));
      expect(groups.expand((g) => g).toSet(), hasLength(n));
      expect(groups.length, (n / 3).ceil());
    }
  });
}

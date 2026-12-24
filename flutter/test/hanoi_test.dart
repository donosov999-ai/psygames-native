import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hanoi/model.dart';
import 'package:psygames_flutter/games/hanoi/puzzle.dart';
import 'package:psygames_flutter/shell/board_solver.dart';

/// СВЕРКА «ХАНОЯ» С ЖИВЫМ TS.
///
/// Минимум ходов для 4+ стержней считается формулой Фрейма-Стюарта, а не
/// степенью двойки; звёзды и счёт меряются от него. Ответы выгружены прогоном
/// живого TS.
void main() {
  late Map<String, dynamic> ref;

  setUpAll(() {
    ref = jsonDecode(File('test/fixtures/hanoi-reference.json').readAsStringSync())
        as Map<String, dynamic>;
  });

  test('🔴 минимум ходов совпадает с живым TS на 60 сочетаниях', () {
    final bad = <String>[];
    for (final raw in ref['optimal'] as List) {
      final c = raw as Map<String, dynamic>;
      final got = frameStewart(c['n'] as int, c['pegs'] as int);
      if (got != c['moves']) bad.add('${c['n']} дисков на ${c['pegs']} стержнях: TS ${c['moves']}, Dart $got');
    }
    expect(bad, isEmpty, reason: bad.take(3).join('\n'));
  });

  test('🔴 то, ради чего формула: на четырёх стержнях решение КОРОЧЕ степени двойки', () {
    // Поставь 2ⁿ−1 для четырёх стержней — и эта проба покраснеет.
    expect(frameStewart(9, 3), 511);
    expect(frameStewart(9, 4), 41);
    expect(frameStewart(9, 5), 27);
    expect(frameStewart(12, 5), 47);
  });

  // Лестница приложения разошлась с веб-версией осознанно (отзыв d0df6377, 24.12.2026):
  // там с 13-го уровня одна и та же доска. Поэтому сверяется не с TS, а с правилом.
  test('🔴 каждый следующий уровень требует больше ходов — до самого конца лестницы', () {
    for (var level = 2; level <= hanoiLadder.length; level += 1) {
      expect(levelParams(level).minimum, greaterThan(levelParams(level - 1).minimum), reason: 'L$level не труднее L${level - 1}');
    }
    expect(hanoiLadder.length, greaterThan(100));
    expect(levelParams(hanoiLadder.length).minimum, 255);
  });

  test('🔴 соседние доски не повторяются и после конца лестницы', () {
    for (var level = 2; level <= 400; level += 1) {
      expect(HanoiState.start(level).toJson(), isNot(HanoiState.start(level - 1).toJson()), reason: 'L$level');
    }
  });

  test('🔴 кто застрял на одинаковых уровнях, получает доску труднее прежней', () {
    // Прежняя раздача с 13-го: 12 дисков на 5 стержнях, 47 ходов.
    for (var level = 13; level <= 400; level += 1) {
      expect(levelParams(level).minimum, greaterThan(47), reason: 'L$level');
    }
  });

  test('🔴 стартовая доска законна, и её минимум — настоящий (сверка полным перебором)', () {
    for (var level = 1; level <= 400; level += 1) {
      final p = levelParams(level), s = HanoiState.start(level);
      expect(s.pegs.length, p.pegs);
      expect(s.discs, p.discs);
      expect(s.minimumFromStart, p.minimum, reason: 'L$level');
      expect(s.solved, isFalse);
      expect([for (final peg in s.pegs) ...peg]..sort(), [for (var d = 1; d <= p.discs; d += 1) d]);
      for (final peg in s.pegs) {
        for (var k = 1; k < peg.length; k += 1) {
          expect(peg[k], lessThan(peg[k - 1]), reason: 'L$level: больший диск на меньшем');
        }
      }
      if (p.scattered) expect(s.pegs.where((peg) => peg.isNotEmpty).length, greaterThan(1), reason: 'L$level');
    }
    for (final level in [for (var l = 1; l <= 6; l += 1) l, 13, 14, 17, 25, 40, 55, 56, 90, hanoiLadder.length]) {
      expect(BoardSolver.solve(const HanoiPuzzle(), HanoiState.start(level)).length, levelParams(level).minimum, reason: 'L$level');
    }
  });

  test('🔴 подсказки ведут с любого уровня к победе ровно за минимум', () {
    for (var level = 1; level <= hanoiLadder.length; level += 1) {
      var s = HanoiState.start(level);
      final min = levelParams(level).minimum;
      expect(hanoiRoute(s).length, min, reason: 'L$level: разбор длиннее минимума');
      var moves = 0;
      while (!s.solved && moves <= min) {
        final m = hanoiRoute(s).first;   // как в игре: путь пересчитывается после каждого хода
        s = s.move(m.from, m.to)!;
        moves += 1;
      }
      expect(moves, min, reason: 'L$level: подсказки увели с кратчайшего пути');
    }
  });

  test('🔴 подсказка есть и посреди запутанной партии на 4–5 стержнях', () {
    final rnd = Random(7);
    for (var n = 0; n < 300; n += 1) {
      final pegCount = 4 + n % 2;
      final pegs = List.generate(pegCount, (_) => <int>[]);
      for (var d = 12; d >= 1; d -= 1) {
        pegs[rnd.nextInt(pegCount)].add(d);
      }
      var s = HanoiState(pegs, 12);
      for (final m in hanoiRoute(s)) {
        s = s.move(m.from, m.to)!;
      }
      expect(s.solved, isTrue, reason: '$pegs');
    }
  });

  test('🔴 карточки правил стоят ровно там, где правило действует', () {
    final games = (jsonDecode(File('assets/level_rules.json').readAsStringSync()) as Map)['games'] as Map;
    String? card(int level) {
      for (final r in games['hanoi'] as List) {
        if (level >= (r[0] as int) && (r[1] == null || level <= (r[1] as int))) return r[2] as String?;
      }
      return null;
    }
    for (var level = 1; level <= 400; level += 1) {
      final p = levelParams(level);
      expect(card(level), p.scattered ? 'scatter' : (p.pegs == 3 ? null : 'pegs${p.pegs}'), reason: 'L$level');
    }
  });

  test('предел шага зарядки прежний: новичку на трёх стержнях много дисков не дают', () {
    expect([for (final l in [1, 3, 4, 5, 9, 10, 13, 40]) masteredDiscs(l)], [3, 5, 6, 5, 9, 9, 12, 12]);
  });

  test('🔴 звёзды и счёт совпадают', () {
    for (final raw in ref['stars'] as List) {
      final s = raw as Map<String, dynamic>;
      expect(hanoiStars(s['moves'] as int, s['min'] as int), s['stars'],
          reason: 'ходов ${s['moves']} при минимуме ${s['min']}');
    }
    for (final raw in ref['scores'] as List) {
      final s = raw as Map<String, dynamic>;
      expect(hanoiScore(s['moves'] as int, s['min'] as int, s['seconds'] as int), s['score'],
          reason: 'счёт: ходов ${s['moves']}, минимум ${s['min']}, секунд ${s['seconds']}');
    }
  });

  test('🔴 правило хода: меньший диск на больший, и никогда наоборот', () {
    final s = HanoiState.start(1);
    expect(s.discs, 3);
    expect(s.pegs[0], [3, 2, 1], reason: 'снизу самый широкий');
    expect(s.pegs.length, 3);

    expect(s.canMove(0, 1), isTrue, reason: 'единицу на пустой — можно');
    expect(s.canMove(1, 0), isFalse, reason: 'с пустого брать нечего');
    final a = s.move(0, 1)!;               // 1 → второй
    final b = a.move(0, 2)!;               // 2 → третий
    expect(b.canMove(1, 2), isTrue, reason: 'единицу на двойку — можно');
    expect(b.canMove(2, 1), isFalse, reason: 'двойку на единицу — нельзя');
    expect(b.move(2, 1), isNull, reason: 'незаконный ход не меняет положение');
  });

  test('🔴 победа — когда все диски на ПОСЛЕДНЕМ стержне', () {
    // Три диска, три стержня: классическая последовательность из семи ходов.
    var s = HanoiState.start(1);
    const moves = [[0, 2], [0, 1], [2, 1], [0, 2], [1, 0], [1, 2], [0, 2]];
    for (final m in moves) {
      final next = s.move(m[0], m[1]);
      expect(next, isNotNull, reason: 'ход ${m[0]}→${m[1]} обязан быть законным');
      s = next!;
    }
    expect(s.solved, isTrue);
    expect(moves.length, frameStewart(3, 3), reason: 'и ровно за минимум');
    // Башня, собранная на СРЕДНЕМ стержне, победой не считается.
    final wrong = HanoiState([<int>[], [3, 2, 1], <int>[]], 3);
    expect(wrong.solved, isFalse);
  });
}

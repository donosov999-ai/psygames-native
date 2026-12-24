import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cake_place/model.dart';

PlaceLevel level(List<Plate> plates, {int cols = 3, int rows = 1, int goal = 1, Set<int> blocked = const {}}) =>
    PlaceLevel(level: 1, cols: cols, rows: rows, goal: goal, blocked: blocked, plates: plates, solution: const []);

PlaceGame play(PlaceGame g, List<(int, int)> moves) {
  for (final (slot, cell) in moves) {
    g = g.place(slot, cell)!.last;
  }
  return g;
}

void main() {
  test('куски съезжаются туда, где их больше, а поровну — на поставленную', () {
    final more = play(PlaceGame.start(level([[0, 0, 0, 1], [0, 2], [3]])), [(0, 0), (1, 1)]);
    expect(more.table, [[0, 0, 0, 0, 1], [2], []]);
    final equal = play(PlaceGame.start(level([[0, 1], [0, 2], [3]])), [(0, 0), (1, 1)]);
    expect(equal.table, [[1], [0, 0, 2], []]);
  });

  test('вся связанная цепочка собирается в одно место', () {
    final g = play(PlaceGame.start(level([[0, 0, 0], [0, 1], [0, 2]])), [(0, 0), (2, 2), (1, 1)]);
    expect(g.table, [[0, 0, 0, 0, 0], [1], [2]]);
  });

  test('полный круг уезжает, место свободно, партия выиграна', () {
    final g = play(PlaceGame.start(level([[0, 0, 0], [0, 0, 0], [1]])), [(0, 0), (1, 1)]);
    expect(g.done, 1);
    expect(g.table, [[], [], []]);
    expect(g.won, isTrue);
  });

  test('через занятое место куски не ходят, больше шести на тарелке не бывает', () {
    final apart = play(PlaceGame.start(level([[0, 0], [0], [1]], blocked: {1})), [(0, 0), (1, 2)]);
    expect(apart.table, [[0, 0], [], [0]]);
    expect(PlaceGame.start(level([[0]], blocked: {1})).place(0, 1), isNull);
    final full = play(PlaceGame.start(level([[0, 0, 0, 1, 1], [0, 0, 2], [3]])), [(0, 0), (1, 1)]);
    expect(full.table, [[0, 0, 0, 0, 1, 1], [0, 2], []]);
  });

  test('стол полон или тарелки кончились — проигрыш, а не вечный тупик', () {
    final full = play(PlaceGame.start(level([[0], [1], [2], [3]])), [(0, 0), (1, 1), (2, 2)]);
    expect(full.lost, isTrue);
    final empty = play(PlaceGame.start(level([[0], [1]])), [(0, 0), (1, 1)]);
    expect((empty.left, empty.lost), (0, true));
  });

  final bank = PlaceLevelSet.fromJsonString(File('assets/levels/cake_place.json').readAsStringSync());

  test('60 уровней: каждый проходится записанным решением, куски не теряются', () {
    expect([for (final l in bank.levels) l.level], [for (var i = 1; i <= 60; i++) i]);
    for (final l in bank.levels) {
      var g = PlaceGame.start(l);
      var put = 0;
      for (var i = 0; i < l.solution.length; i += 2) {
        expect(g.won || g.lost, isFalse, reason: 'L${l.level}, ход ${i ~/ 2}');
        put += g.handPlate(l.solution[i])!.length;
        final frames = g.place(l.solution[i], l.solution[i + 1]);
        expect(frames, isNotNull, reason: 'L${l.level}, ход ${i ~/ 2}');
        g = frames!.last;
        final onTable = g.table.fold(0, (s, p) => s + p.length);
        expect(onTable + g.done * circle, put, reason: 'L${l.level}: куски потерялись');
        expect(g.table.every((p) => p.length <= circle), isTrue);
      }
      expect(g.won, isTrue, reason: 'L${l.level}');
      expect(placeStars(g.used, l.reference), 3, reason: 'L${l.level}');
    }
  });

  test('уровни растут: цель, стол и виды не убывают', () {
    int kinds(PlaceLevel l) => l.plates.expand((p) => p).toSet().length;
    for (var i = 1; i < bank.levels.length; i++) {
      final a = bank.levels[i - 1], b = bank.levels[i];
      expect(b.goal >= a.goal && b.cells >= a.cells && kinds(b) >= kinds(a), isTrue, reason: 'L${b.level}');
    }
  });

  test('сохранённая партия читается обратно, порченая — нет', () {
    final l = bank.levels[9];
    final g = play(PlaceGame.start(l), [(l.solution[0], l.solution[1])]);
    final back = PlaceGame.fromJson(l, g.toJson());
    expect(back.toJson(), g.toJson());
    expect(() => PlaceGame.fromJson(l, {...g.toJson(), 'table': <Object>[]}), throwsFormatException);
  });
}

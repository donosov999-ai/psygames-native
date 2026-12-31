import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';

/// Поле пишется рисунком: «#» закрашена, «.» светлая, цифра — число.
LoopBoard _board(
  int w,
  int h, {
  List<LoopClue> clues = const [],
  String regions = '',
  Set<int> blocked = const {},
}) => LoopBoard(w: w, h: h, clues: clues, regions: regions, blocked: blocked);

List<int> _fill(String rows) => [
  for (final c in rows.replaceAll(' ', '').split(''))
    switch (c) {
      '#' => 1,
      '.' => 2,
      '_' => 0,
      _ => int.parse(c),
    },
];

bool _ok(LogicRule rule, LoopBoard b, String rows) =>
    LogicJudge(rule, b).ok(_fill(rows));

LoopClue _num(int at, int n, [String kind = 'num']) => LoopClue(kind, at, n: n);
LoopClue _text(String kind, int at, String text) =>
    LoopClue(kind, at, text: text);

void main() {
  void rule(LogicRule r, String what, LoopBoard b, String good, String bad) =>
      test('${r.ww} ${r.slug}: $what', () {
        expect(_ok(r, b, good), isTrue, reason: 'верный пример');
        expect(_ok(r, b, bad), isFalse, reason: 'ближайший неверный');
      });

  // Примеры посчитаны руками по источникам правил, а не генератором.
  rule(
    LogicRule.yinYang,
    'отдельный белый остров запрещён',
    _board(3, 3),
    '### #.# ...',
    '### #.# ##.',
  );
  rule(
    LogicRule.yinYang,
    'одноцветный квадрат запрещён',
    _board(3, 3),
    '### #.. ###',
    '##. ##. ...',
  );
  rule(
    LogicRule.tapa,
    'группа 3 идёт через начало круга, три одиночки — нет',
    _board(3, 3, clues: [_text('tapa', 4, '3')]),
    '##. #.. ...',
    '#.# ..# ...',
  );
  rule(
    LogicRule.heyawake,
    'светлый ряд через одну границу можно, через две — нет',
    _board(3, 2, regions: 'ABCABC', clues: [_num(0, 1, 'cnt')]),
    '..# #..',
    '... #.#',
  );
  rule(
    LogicRule.kurotto,
    'группа из 4 считается один раз, угол не считается',
    _board(3, 3, clues: [_num(4, 4, 'round')]),
    '.## ..# ..#',
    '#.# #.. #..',
  );
  rule(
    LogicRule.physarum,
    'размер группы плюс соседи по восьми сторонам',
    _board(3, 2, clues: [_num(1, 7)]),
    '##. ##.',
    '### #.#',
  );
  rule(
    LogicRule.physarum,
    'группы связаны хотя бы углом',
    _board(4, 2),
    '#..# .##.',
    '#..# #..#',
  );
  rule(
    LogicRule.cave,
    'число считает себя; закрашенная группа выходит к краю',
    _board(3, 3, clues: [_num(0, 5)]),
    '... .## ...',
    '... .#. ...',
  );
  final coral = _board(
    7,
    3,
    blocked: {for (var x = 0; x < 7; x++) x, 7, 14},
    clues: [_text('lin', 7, '2.3')],
  );
  rule(
    LogicRule.coral,
    'порядок длин не задан',
    coral,
    '_______ _###.## _..###.',
    '_______ _##..## _.####.',
  );
  rule(
    LogicRule.islandNations,
    'у соседних областей размеры разные',
    _board(4, 2, regions: 'AABBAABB'),
    '#..# ...#',
    '#..# ....',
  );
  rule(
    LogicRule.islands,
    'за другим числом клетки не видны',
    _board(5, 1, clues: [_num(0, 1), _num(2, 2)]),
    '####.',
    '#####',
  );
  rule(
    LogicRule.litsSize,
    'касаются только фигуры разного размера',
    _board(4, 2, regions: 'AABBAABB'),
    '.### ....',
    '#### ....',
  );
  rule(
    LogicRule.creek,
    'узел считает четыре клетки, светлые связаны',
    _board(3, 2, clues: [_num(5, 2, 'cor')]),
    '##. ...',
    '.## #..',
  );
  final stream = _board(
    6,
    2,
    blocked: {for (var x = 0; x < 6; x++) x, 6},
    clues: [_text('lin', 6, '?.*')],
  );
  rule(
    LogicRule.streams,
    '«*» — хоть ни одного отрезка, «?» — ровно один',
    stream,
    '______ _..##.',
    '______ _.....',
  );
  rule(
    LogicRule.lakes,
    'в озере одно число, равное размеру',
    _board(4, 2, clues: [_num(0, 4), _num(7, 2)]),
    '..#. ..#.',
    '..#. ....',
  );
  rule(
    LogicRule.oasis,
    'через другой круг пройти нельзя',
    _board(
      5,
      1,
      clues: [_num(0, 1, 'round'), _num(2, 2, 'round'), _num(4, 1, 'round')],
    ),
    '.....',
    '...#.',
  );
  LoopBoard digits(String s) => _board(
    s.length,
    1,
    clues: [for (final (i, c) in s.split('').indexed) _num(i, int.parse(c))],
  );
  rule(
    LogicRule.futari,
    'два одинаковых можно, три — нет',
    digits('21221'),
    '#....',
    '.....',
  );
  rule(
    LogicRule.noFour,
    'три подряд можно, четыре наискосок — нет',
    _board(4, 4),
    '#.## .#.. #.#. .##.',
    '#.## .#.. #.#. .#.#',
  );
  rule(
    LogicRule.stars,
    'звёзды не касаются углом',
    _board(4, 4),
    '#.#. ____ ____ ____',
    '#.#. .#__ ____ ____',
  );
  rule(
    LogicRule.ripple,
    'между двойками две клетки, не одна',
    _board(5, 1, regions: 'AABBB'),
    '21321',
    '12321',
  );
  rule(
    LogicRule.suguru,
    'через границу областей угол тоже касание',
    _board(4, 2, regions: 'AABBAABB'),
    '_2__ ___2',
    '_2__ __2_',
  );
  rule(
    LogicRule.neighbours,
    'касание углом — тоже соседство',
    _board(2, 2, regions: 'ABCD'),
    '12 34',
    '12 31',
  );
  rule(
    LogicRule.sukoro,
    'считаются соседи по стороне; 5 — пустая',
    _board(3, 1),
    '121',
    '125',
  );
  final sums = _board(
    5,
    5,
    blocked: {
      for (var i = 0; i < 5; i++) ...[i, i * 5],
    },
    clues: [_text('lin', 5, '0')],
  );
  rule(
    LogicRule.doppelblock,
    'складывается только то, что между чёрными',
    sums,
    '_____ _1332 _____ _____ _____',
    '_____ _3123 _____ _____ _____',
  );
  rule(
    LogicRule.nemo,
    'стрелка ведёт к первой чёрной',
    _board(4, 4, clues: [_text('arr', 0, 'r')]),
    '2133 ____ ____ ____',
    '2313 ____ ____ ____',
  );

  test('ректо: ширина плюс высота, а не площадь', () {
    final g = LoopGrid(3, 2);
    final all = joinsOf(g, [0, 1, 2, 3, 4, 5]);
    expect(
      RegionRule.recto.solved(_board(3, 2, clues: [_num(0, 5)]), all),
      isTrue,
    );
    expect(
      RegionRule.recto.solved(_board(3, 2, clues: [_num(0, 6)]), all),
      isFalse,
    );
  });
  test('араф: площадь строго между двумя числами', () {
    final all = joinsOf(LoopGrid(2, 2), [0, 1, 2, 3]);
    bool fits(int a, int z) => RegionRule.araf.solved(
      _board(2, 2, clues: [_num(0, a), _num(3, z)]),
      all,
    );
    expect(fits(2, 6), isTrue);
    expect(fits(4, 6), isFalse);
    expect(fits(2, 4), isFalse);
  });

  // Перебор верит судье на недоделанном поле. Если тот назовёт ошибкой верное
  // начало, единственность окажется ложной, поэтому это проверено отдельно.
  test('верная часть ответа никогда не названа ошибкой', () {
    final rnd = Random(312);
    for (final rule in LogicRule.values) {
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        final judge = LogicJudge(rule, b);
        final full = [
          for (final v in rule.answer(b).cells)
            v != 0
                ? v
                : rule.fill == LogicFill.shade
                ? 2
                : rule.blank,
        ];
        expect(judge.ok(full), isTrue, reason: '${rule.slug} ${b.encode()}');
        for (var k = 0; k < 60; k++) {
          final part = [...full], hide = rnd.nextDouble();
          for (var c = 0; c < part.length; c++) {
            if (!judge.fixed[c] && rnd.nextDouble() < hide) {
              for (final x in rule.together(b, c)) {
                part[x] = 0;
              }
            }
          }
          expect(judge.ok(part), isTrue, reason: '${rule.slug} $part');
        }
      }
    }
  });

  test('соседнее поле с одной-двумя чужими клетками не принимается', () {
    final log = StringBuffer(), rnd = Random(77);
    for (final rule in LogicRule.values.skip(LogicRule.aqre.index)) {
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        final full = [
          for (final v in rule.answer(b).cells)
            v != 0
                ? v
                : rule.fill == LogicFill.shade
                ? 2
                : rule.blank,
        ];
        final top = rule.fill == LogicFill.digits ? rule.most(b, 0) : 2;
        final near = <List<int>>[full];
        final judge = LogicJudge(rule, b);
        List<int> change(List<int> v, int c) {
          final values = [
            for (var k = 1; k <= top; k++) k,
            if (rule.blank > 0) rule.blank,
          ]..remove(v[c]);
          final x = values[rnd.nextInt(values.length)], next = [...v];
          for (final z in rule.together(b, c)) {
            next[z] = x;
          }
          return next;
        }

        final free = [
          for (var c = 0; c < full.length; c++)
            if (judge.inside[c] && !judge.fixed[c]) c,
        ];
        for (final c in free) {
          near.add(change(full, c));
          for (var k = 0; k < 3; k++) {
            near.add(
              change(near[near.length - 1], free[rnd.nextInt(free.length)]),
            );
          }
        }
        for (final v in near) {
          if (judge.ok(v) && v.join() != full.join()) {
            fail('${rule.slug}: второй ответ ${b.encode()}');
          }
        }
        // Без части подсказок верных полей больше: виден и согласный ответ.
        for (final part in [1.0, .5, .0]) {
          if (part < 1 && (rule.printed || rule == LogicRule.go)) continue;
          final less = LoopBoard(
            w: b.grid.w,
            h: b.grid.h,
            regions: b.regions,
            blocked: b.blocked,
            clues: [
              for (final c in b.clues)
                if (rnd.nextDouble() < part) c,
            ],
          );
          final own = LogicJudge(rule, less);
          for (final v in near) {
            log.writeln(
              '${rule.slug}\t${less.encode()}\t${v.join('.')}\t${own.ok(v) ? 1 : 0}',
            );
          }
        }
      }
    }
    const dump = String.fromEnvironment('LOGIC_VERDICTS');
    if (dump.isNotEmpty) File(dump).writeAsStringSync('$log');
  });

  test(
    'WW-020: одна группа не ответ ни у одной доски — трактовка не важна',
    () {
      // Буклет запрещает отдельный блок. Сеть из единственной группы он прямо
      // не описывает, поэтому у всех досок групп не меньше двух.
      const r = LogicRule.physarum;
      for (final b in [worldLessonBoard(r), ...worldBoards(r)]) {
        final v = r.answer(b).cells,
            left = {
              for (var c = 0; c < v.length; c++)
                if (v[c] == 1) c,
            };
        var groups = 0;
        while (left.isNotEmpty) {
          groups++;
          final queue = [left.first];
          left.remove(left.first);
          while (queue.isNotEmpty) {
            for (final n in b.grid.neighbours(queue.removeLast())) {
              if (left.remove(n)) queue.add(n);
            }
          }
        }
        expect(groups, greaterThan(1), reason: b.encode());
      }
    },
  );
  rule(
    LogicRule.physarum,
    'разные группы сходятся углом, а не через пустую клетку',
    _board(5, 2),
    '#..## .##..',
    '#...# .##..',
  );
  rule(
    LogicRule.archipelago,
    'новому острову не должно остаться места',
    _board(3, 3),
    '.#. ... #.#',
    '... .#. ...',
  );
  test('WW-184: наша версия начинает с чистого моря, заданных волн нет', () {
    const r = LogicRule.archipelago;
    for (final b in [worldLessonBoard(r), ...worldBoards(r)]) {
      expect(b.shaded, isEmpty);
      expect(b.clues.every((c) => c.kind == 'lin'), isTrue);
    }
  });

  test('полный перебор малых полей даёт тот же единственный ответ', () {
    var seen = 0;
    for (final rule in LogicRule.values) {
      if (rule.fill == LogicFill.digits ||
          rule.blank > 0 ||
          rule == LogicRule.pavement) {
        continue; // Здесь у клетки не два значения или решают областью.
      }
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        final judge = LogicJudge(rule, b), from = judge.seed();
        final free = [
          for (var c = 0; c < from.length; c++)
            if (from[c] == 0 && judge.inside[c]) c,
        ];
        if (free.length > 16) continue;
        seen++;
        var found = 0;
        for (var bits = 0; bits < 1 << free.length; bits++) {
          final v = [...from];
          for (var k = 0; k < free.length; k++) {
            v[free[k]] = bits >> k & 1 == 1 ? 1 : 2;
          }
          if (judge.ok(v)) found++;
        }
        expect(found, 1, reason: '${rule.slug} ${b.encode()}');
      }
    }
    expect(seen, greaterThan(20));
  });
}

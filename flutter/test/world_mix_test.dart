import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';

/// Поле рисунком: «#» закрашена, «.» светлая, «*» — особый знак (3).
List<int> _fill(String rows) => [
  for (final c in rows.replaceAll(' ', '').split(''))
    switch (c) {
      '#' => 1,
      '.' => 2,
      '*' => 3,
      '_' => 0,
      _ => int.parse(c),
    },
];

void main() {
  void rule(MixRule r, String what, LoopBoard b, String good, String bad) =>
      test('${r.ww} ${r.slug}: $what', () {
        expect(MixJudge(r, b).solves(_fill(good)), isTrue, reason: 'верный');
        expect(MixJudge(r, b).solves(_fill(bad)), isFalse, reason: 'неверный');
      });
  LoopBoard board(
    int w,
    int h, {
    List<LoopClue> clues = const [],
    String regions = '',
    Set<int> blocked = const {},
    List<String> words = const ['0'],
    int number = 0,
  }) => LoopBoard(
    w: w,
    h: h,
    clues: clues,
    regions: regions,
    blocked: blocked,
    words: words,
    number: number,
  );

  // Примеры посчитаны руками, генератор в них не участвует.
  rule(
    MixRule.windows,
    'в окне закрашенные рядом, а не наискосок',
    board(3, 3, regions: 'AA.AA....'),
    '### ..# ###',
    '#.# .## ###',
  );
  rule(
    MixRule.blackHoles,
    'дыра считается за три, в ряду она одна',
    board(3, 3, clues: [const LoopClue('tapa', 4, text: '14')]),
    '##* *.# #*#',
    '##* *.* #*#',
  );
  rule(
    MixRule.oneWall,
    'число считает чужие клетки строки и столбца',
    board(3, 3, clues: [const LoopClue('num', 0, n: 2)]),
    '### .## .##',
    '### .## ###',
  );
  rule(
    MixRule.binaryStars,
    'точка лежит посередине между двумя звёздами',
    board(4, 4, clues: [const LoopClue('mid', 11)]),
    '.#.. ...# #... ..#.',
    '..#. #... ...# .#..',
  );
  rule(
    MixRule.bars,
    'засов считается, только если тянется от числа',
    board(3, 1, blocked: {0}, clues: [const LoopClue('num', 0, n: 1)]),
    '_12',
    '_11',
  );
  rule(
    MixRule.snakesLand,
    'число равно длине змеи',
    board(4, 2, clues: [const LoopClue('num', 0, n: 3)]),
    '...# ####',
    '..## ####',
  );
  rule(
    MixRule.doubleYin,
    'одноцветный квадрат запрещён внутри одной задачи',
    board(4, 2),
    '1234 1234',
    '1134 1134',
  );
  rule(
    MixRule.tawamurenga,
    'под закрашенной сотой нужна закрашенная',
    board(3, 2),
    '#.. #..',
    '#.. ..#',
  );
  rule(
    MixRule.orbits,
    'цифра в кольце — сумма цифр на концах лучей',
    board(3, 3, clues: [const LoopClue('orb', 0, text: '1-4')]),
    '312 231 123',
    '321 132 213',
  );
  rule(
    MixRule.snail,
    'буквы идут по спирали по порядку',
    board(3, 3, number: 2),
    '123 231 312',
    '213 132 321',
  );
  rule(
    MixRule.traitorNumbers,
    'нарушено ровно одно правило, а не два',
    board(
      5,
      5,
      blocked: {
        for (var i = 0; i < 5; i++) ...[i, i * 5, 20 + i, i * 5 + 4],
      },
      clues: [
        const LoopClue('out', 1, n: 2),
        const LoopClue('cage', 6, text: 'r'),
      ],
    ),
    '_____ _123_ _231_ _312_ _____',
    '_____ _132_ _213_ _321_ _____',
  );

  test('верный ответ с любыми стёртыми клетками не называется ошибкой', () {
    final rnd = Random(12);
    for (final r in MixRule.values) {
      for (final b in worldBoards(r).take(4)) {
        final j = r.judge(b), rest = r.idle(b);
        final full = [
          for (final (c, x) in r.answer(b).cells.indexed)
            x == 0 && j.inside[c] ? rest : x,
        ];
        for (var t = 0; t < 12; t++) {
          final p = rnd.nextDouble();
          final (cells, clues) = j.explain([
            for (final x in full) rnd.nextDouble() < p ? 0 : x,
          ]);
          expect(cells, isEmpty, reason: '${r.slug} ${b.encode()}');
          expect(clues, isEmpty, reason: '${r.slug} ${b.encode()}');
        }
      }
    }
  });

  test('каждая подсказка нужна: другой ответ она отвергает', () {
    // Перебор без подсказок игрока находит второй ответ, с ними — один.
    for (final r in MixRule.values) {
      final b = worldLessonBoard(r);
      final got = MixSolver(MixJudge(r, b), steps: 4000).run(2);
      expect(got, hasLength(1), reason: r.slug);
      final cells = [for (final x in got!.single) x == r.idle(b) ? 0 : x];
      expect(r.isSolved(b, WorldState(cells: cells)), isTrue, reason: r.slug);
    }
  });

  test('второе нажатие ставит особый знак, цифру набирают клавишей', () {
    final b = worldLessonBoard(MixRule.kakuroStars);
    final at = MixRule.kakuroStars.answer(b).cells.indexOf(10);
    final s = MixRule.kakuroStars.start(b);
    final (same, picked) = MixRule.kakuroStars.tap(b, s, at, null)!;
    expect(same.same(s), isTrue);
    expect(MixRule.kakuroStars.tap(b, s, at, picked)!.$1.cells[at], 10);
  });
}

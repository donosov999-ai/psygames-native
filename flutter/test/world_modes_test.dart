import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/cells.dart';
import 'package:psygames_flutter/games/world_loops/families.dart';
import 'package:psygames_flutter/games/world_loops/field.dart';
import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/paths.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';
import 'package:psygames_flutter/games/world_loops/rules.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';
import 'package:psygames_flutter/games/world_loops/trails.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';

/// Правила чемпионатных режимов без экрана: ответ принят, всё остальное — нет.
void main() {
  test('значок каждого режима известен хабу, а не заменён общим', () {
    final lost = [
      for (final mode in worldModes)
        if (!hubIcons.containsKey(worldIcon(mode))) mode.slug,
    ];
    expect(lost, isEmpty);
  });

  test('номера ведомости, адреса и сохранения не повторяются', () {
    for (final of in <String Function(WorldMode)>[
      (m) => m.ww,
      (m) => m.route,
      (m) => m.gameId,
      (m) => m.titleKey,
    ]) {
      expect(worldModes.map(of).toSet().length, worldModes.length);
    }
    final placed = [
      ...worldLoopFamily,
      ...worldLineFamily,
      ...worldCutFamily,
      ...worldNumberFamily,
      ...worldRectangleFamily,
      ...worldShadeFamily,
      ...worldDigitFamily,
      ...worldRegionLogicFamily,
      ...worldLineLogicFamily,
      ...worldSudokuFamily,
      ...worldFieldFamily,
    ];
    expect(placed.toSet(), worldModes.toSet());
    expect(placed.length, worldModes.length);
  });

  for (final mode in worldModes) {
    test('${mode.ww} ${mode.slug}: ответ верен, испорченный ответ — нет', () {
      final boards = worldBoards(mode);
      expect(boards.length, greaterThanOrEqualTo(5));
      expect(boards.map((b) => b.encode()).toSet().length, boards.length);
      expect(
        boards.map((b) => b.encode()),
        isNot(contains(worldLessonBoard(mode).encode())),
        reason: 'доска разбора не должна быть уровнем',
      );
      for (final b in [worldLessonBoard(mode), ...boards]) {
        final start = mode.start(b), answer = mode.answer(b);
        expect(mode.isSolved(b, start), isFalse);
        expect(mode.isReady(b, answer), isTrue);
        expect(mode.isSolved(b, answer), isTrue, reason: b.encode());
        expect(mode.brokenClues(b, answer), isEmpty);
        expect(mode.brokenCells(b, answer), isEmpty);

        // Разбор и подсказка приходят к тому же ответу.
        var s = start;
        for (final step in mode.steps(b)) {
          expect(mode.isSolved(b, s), isFalse);
          // Недоделанная доска не называется ошибкой.
          expect(mode.isReady(b, s), isFalse, reason: b.encode());
          s = step(s);
        }
        expect(s.same(answer), isTrue);
        s = start;
        for (var i = 0; !mode.isSolved(b, s); i++) {
          expect(i, lessThan(80));
          s = mode.hint(b, s);
        }

        // Любая одиночная порча ответа не засчитывается.
        if (mode.ink == WorldInk.line || mode.ink == WorldInk.regions) {
          for (var e = 0; e < b.grid.edgeCount; e++) {
            final (a, z) = b.grid.ends(e);
            if (mode.ink == WorldInk.regions) {
              final owner = regionList(b.grid, answer.edges);
              if (owner.any((r) => r.contains(a) && r.contains(z))) continue;
            }
            final wrong = WorldState(edges: answer.edges ^ 1 << e);
            expect(mode.isSolved(b, wrong), isFalse);
          }
        } else if (mode.ink == WorldInk.trail) {
          final path = answer.cells;
          for (var n = 1; n < path.length; n++) {
            expect(
              mode.isSolved(b, WorldState(cells: path.sublist(0, n))),
              isFalse,
            );
          }
        } else if (mode is KnotRule) {
          for (var c = 0; c < b.grid.size; c++) {
            for (final bit in const [1, 2, 4, 8, 16]) {
              final wrong = answer.withCell(c, answer.cells[c] ^ bit);
              if (mode.alike(b, answer, wrong)) continue;
              expect(mode.isSolved(b, wrong), isFalse, reason: '$c $bit');
            }
          }
        } else {
          for (var c = 0; c < b.grid.size; c++) {
            if (b.blocked.contains(c)) continue;
            for (final v
                in mode.ink == WorldInk.shade
                    ? const [0, 1]
                    : const [0, 1, 2]) {
              if (answer.cells[c] == v) continue;
              // У гибридов пустая клетка и «здесь пусто» — один ответ.
              if (mode is MixRule &&
                  answer.cells[c] == 0 &&
                  v == mode.idle(b)) {
                continue;
              }
              expect(mode.isSolved(b, answer.withCell(c, v)), isFalse);
            }
          }
        }
      }
    });
  }

  // Свои примеры на правило: по одному верному и неверному случаю,
  // посчитанному руками, а не генератором.
  test('спираль поворачивает только направо и не удлиняется', () {
    final g = LoopGrid(4, 4);
    expect(spiralOk(g, [0, 1, 2, 3, 7, 11, 10]), isTrue); // 3, 2, 1
    expect(spiralOk(g, [0, 4, 5]), isFalse); // Вниз, затем налево.
    expect(spiralOk(g, [0, 1, 5, 9]), isFalse); // 1, затем 2.
  });

  test('уголок узнаётся по одному сгибу', () {
    final g = LoopGrid(4, 4);
    expect(cornerOf(g, [0, 4, 8, 9]), 8);
    expect(cornerOf(g, [0, 1, 2]), isNull); // Прямая.
    expect(cornerOf(g, [0, 1, 5, 6]), isNull); // Два сгиба.
    expect(cornerOf(g, [0, 1, 4, 5]), isNull); // Квадрат.
  });

  test('WW-240: число на краю не перекрывает стрелку или круг', () {
    const badge = {
      'l': Offset(.17, .5),
      'r': Offset(.83, .5),
      'u': Offset(.5, .17),
      'd': Offset(.5, .83),
    };
    const mode = RegionRule.sashiganeDeshon;
    var crowded = 0;
    for (final b in [worldLessonBoard(mode), ...worldBoards(mode)]) {
      for (final clue in b.clues.where(
        (c) => c.kind == 'arrow' || c.kind == 'round',
      )) {
        final sides = {
          for (final edge in b.clues)
            if (edge.kind == 'edge' && edgeCell(b.grid, edge) == clue.at)
              edge.text,
        };
        if (sides.isNotEmpty) crowded++;
        final rect = sashiganeClueBounds(
          sides,
          clue.kind == 'arrow' ? .5 : .58,
        );
        for (final d in sides) {
          final outside = Rect.fromCenter(
            center: badge[d]!,
            width: .33,
            height: .31,
          );
          expect(rect.overlaps(outside), isFalse, reason: '${clue.at}: $d');
        }
      }
    }
    expect(crowded, greaterThan(0));
  });

  test('пять форм с поворотом одинаковы, а разные — нет', () {
    final g = LoopGrid(5, 5);
    expect(freeShape(g, [0, 5, 10, 11]), freeShape(g, [0, 1, 2, 5]));
    expect(freeShape(g, [0, 1, 5, 6]), isNot(freeShape(g, [0, 1, 2, 5])));
    expect(pentominoNames.values.toSet().length, 12);
  });

  test('действия над областью считаются с большего числа', () {
    expect(mathResults([1, 16, 8]), contains((2, '÷')));
    expect(mathResults([3, 9]), contains((6, '−')));
    expect(mathResults([3, 8]).map((r) => r.$2), isNot(contains('÷')));
  });

  test('диагональ режет клетку пополам, а оборванная не режет поле', () {
    final g = LoopGrid(2, 2);
    // Угол у верхней левой клетки отрезан одной чертой от края до края.
    expect(slashRegions(g, [1, 0, 0, 0]).length, 2);
    expect(slashRegions(g, [0, 0, 0, 0]).length, 1);
    expect(slashRegions(g, [1, 2, 2, 1]).length, 5); // Ромб и четыре угла.
  });

  test('знаки на сотах идут по кругу, путь не касается себя', () {
    LoopBoard board(String second) => LoopBoard(
      w: 4,
      h: 1,
      clues: [
        const LoopClue('start', 0),
        const LoopClue('let', 1, text: 'A'),
        LoopClue('let', 2, text: second),
        const LoopClue('finish', 3),
      ],
    );
    const path = WorldState(cells: [0, 1, 2, 3]);
    expect(TrailRule.hexPath.isSolved(board('B'), path), isTrue);
    expect(TrailRule.hexPath.isSolved(board('C'), path), isFalse);
    // Три соты вокруг одной вершины соседствуют все сразу.
    final g = LoopBoard(w: 2, h: 2);
    expect(TrailRule.hexPath.touching(g, [0, 1, 2]), isNotEmpty);
  });

  test('«Нагастра»: граница только с солнцем, диагональ только со звездой', () {
    LoopBoard board(List<LoopClue> own, String regions) => LoopBoard(
      w: 3,
      h: 2,
      regions: regions,
      clues: [const LoopClue('start', 0), ...own, const LoopClue('finish', 5)],
    );
    const flat = WorldState(cells: [0, 1, 5]); // Вправо, затем наискосок.
    const star = [LoopClue('star', 1)], mine = [LoopClue('mine', 1)];
    expect(TrailRule.nagastra.isSolved(board(star, 'AAAAAA'), flat), isTrue);
    expect(TrailRule.nagastra.isSolved(board(mine, 'AAAAAA'), flat), isFalse);
    expect(TrailRule.nagastra.isSolved(board(star, 'ABBABB'), flat), isFalse);
  });

  test('петля: замок различает внутри и снаружи', () {
    // Петля по краю 3×3, белый камень в середине — внутри.
    final g = LoopGrid(3, 3);
    var ring = 0;
    for (final (a, z) in const [
      (0, 1),
      (1, 2),
      (2, 5),
      (5, 8),
      (8, 7),
      (7, 6),
      (6, 3),
      (3, 0),
    ]) {
      ring |= 1 << g.between(a, z);
    }
    LoopBoard board(String kind) =>
        LoopBoard(w: 3, h: 3, blocked: const {4}, clues: [LoopClue(kind, 4)]);
    expect(LoopRule.castleWall.solved(board('in'), ring), isTrue);
    expect(LoopRule.castleWall.solved(board('out'), ring), isFalse);
  });

  test('каждое число ответа есть на клавиатуре, ноль — где он ход', () {
    final zeros = <String>{};
    for (final mode in worldModes) {
      for (final b in [worldLessonBoard(mode), ...worldBoards(mode)]) {
        if (mode is SudokuRule) {
          final keys = mode.digits(b).toSet();
          final fixed = {
            for (var c = 0; c < b.grid.size; c++)
              if (mode.fixed(b, c)) c,
          };
          final v = mode.answer(b).cells;
          for (var c = 0; c < b.grid.size; c++) {
            if (v[c] == 0 || fixed.contains(c)) continue;
            final face = sudokuFace(v[c]);
            expect(keys, contains(face), reason: '${mode.slug} $c');
            if (face == 10) zeros.add(mode.slug);
          }
          expect(mode.zero, keys.contains(10), reason: mode.slug);
        } else if (mode is MixRule && mode.typed) {
          final v = mode.answer(b).cells;
          for (var c = 0; c < b.grid.size; c++) {
            if (v[c] == 0 || b.blocked.contains(c) || b.shaded.contains(c)) {
              continue;
            }
            if (v[c] == mode.idle(b) || v[c] == mode.special(b, c)) continue;
            if (!mode.keyed(b, c)) continue;
            expect(v[c], inInclusiveRange(1, mode.keys(b)), reason: mode.slug);
            if (mode.label(b, v[c]) == '0') zeros.add(mode.slug);
          }
        }
      }
    }
    // «Числа крест-накрест» и «Пары крестом»: ноля нет и в самих списках.
    for (final mode in const [MixRule.crissCross, MixRule.doubleCross]) {
      for (final b in [worldLessonBoard(mode), ...worldBoards(mode)]) {
        expect(b.words.skip(1).any((w) => w.contains('0')), isFalse);
      }
    }
    expect(zeros, containsAll(['sudoku-zero-dots', 'sudoku-zero-arrow']));
    // ignore: avoid_print
    print('ноль — ход: $zeros');
  });

  test('закраска: светлая клетка бывает и без подсказки на ней', () {
    // Иначе поле решается без единой мысли: закрась всё, что не подписано.
    final empty = <String>[];
    for (final mode in worldModes) {
      if (mode.ink != WorldInk.shade) continue;
      for (final b in [worldLessonBoard(mode), ...worldBoards(mode)]) {
        bool given(int c) =>
            b.blocked.contains(c) ||
            switch (mode) {
              final LogicRule m => m.fixed(b, c),
              final MixRule m => m.judge(b).fixed[c] > 0,
              _ => false,
            };
        final v = mode.answer(b).cells;
        final free = [
          for (var c = 0; c < b.grid.size; c++)
            if (v[c] != 1 && !given(c)) c,
        ];
        if (free.isEmpty) empty.add('${mode.slug} ${b.encode()}');
      }
    }
    expect(empty, isEmpty);
  });
}

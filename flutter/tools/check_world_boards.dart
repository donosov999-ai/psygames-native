// Сверка банка досок без Flutter: dart run tools/check_world_boards.dart
// Ответ принят, начало и любая одиночная порча — нет, подсказки ведут к победе.
import 'dart:io';

import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';

Iterable<String> check(WorldMode mode, LoopBoard b) sync* {
  final start = mode.start(b), answer = mode.answer(b);
  if (mode.isSolved(b, start)) yield 'пустое поле засчитано';
  if (!mode.isSolved(b, answer)) yield 'ответ не засчитан';
  var s = start;
  for (final step in mode.steps(b)) {
    if (mode.isSolved(b, s)) yield 'победа раньше ответа';
    if (mode.isReady(b, s)) yield 'недоделанная доска названа ошибкой';
    s = step(s);
  }
  if ((mode is LogicRule || mode is SudokuRule || mode is MixRule) && mode.steps(b).length < 4) {
    yield 'играть нечего: ходов ${mode.steps(b).length}';
  }
  if (!s.same(answer)) yield 'разбор не приходит к ответу';
  s = start;
  for (var i = 0; i < 120 && !mode.isSolved(b, s); i++) {
    s = mode.hint(b, s);
  }
  if (!mode.isSolved(b, s)) yield 'подсказки не приходят к ответу';
  for (final wrong in spoilt(mode, b, answer)) {
    if (mode.isSolved(b, wrong)) {
      yield 'испорченный ответ засчитан';
      break;
    }
  }
}

/// Все правки ответа в одном месте.
Iterable<WorldState> spoilt(
  WorldMode mode,
  LoopBoard b,
  WorldState answer,
) sync* {
  switch (mode.ink) {
    case WorldInk.line || WorldInk.regions:
      final owner = mode.ink == WorldInk.regions
          ? regionList(b.grid, answer.edges)
          : const <List<int>>[];
      for (var e = 0; e < b.grid.edgeCount; e++) {
        final (a, z) = b.grid.ends(e);
        if (owner.any((r) => r.contains(a) && r.contains(z))) continue;
        yield WorldState(edges: answer.edges ^ 1 << e);
      }
    case WorldInk.knot:
      // Каждая связь и каждая пометка, снятые или добавленные.
      for (var c = 0; c < b.grid.size; c++) {
        for (final bit in const [1, 2, 4, 8, 16]) {
          final next = answer.withCell(c, answer.cells[c] ^ bit);
          if (!(mode as KnotRule).alike(b, answer, next)) yield next;
        }
      }
    case WorldInk.trail:
      yield WorldState(cells: answer.cells.sublist(0, answer.cells.length - 1));
    default:
      for (var c = 0; c < b.grid.size; c++) {
        if (b.blocked.contains(c)) continue;
        for (final v
            in mode.ink == WorldInk.shade ? const [0, 1] : const [0, 1, 2]) {
          // Пустая и «здесь пусто» у гибридов — один и тот же ответ.
          if (mode is MixRule && answer.cells[c] == 0 && v == mode.idle(b)) {
            continue;
          }
          if (answer.cells[c] != v) yield answer.withCell(c, v);
        }
      }
  }
}

void main() {
  var bad = 0;
  for (final mode in worldModes) {
    List<LoopBoard> boards;
    try {
      boards = [worldLessonBoard(mode), ...worldBoards(mode)];
    } catch (_) {
      stdout.writeln('${mode.ww} ${mode.slug}: досок нет');
      bad++;
      continue;
    }
    if (boards.length < 6) {
      stdout.writeln('${mode.ww} ${mode.slug}: уровней ${boards.length - 1}');
      bad++;
    }
    for (final (i, b) in boards.indexed) {
      for (final fault in check(mode, b)) {
        stdout.writeln('${mode.ww} ${mode.slug} доска $i: $fault');
        bad++;
      }
    }
  }
  stdout.writeln('режимов ${worldModes.length}, замечаний $bad');
  exitCode = bad == 0 ? 0 : 1;
}

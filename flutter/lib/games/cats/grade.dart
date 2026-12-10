/// МЕРА ТРУДНОСТИ «КОШЕК»: самый сильный приём, без которого карту логикой не решить.
///
/// 🔴 ЗАЧЕМ (задача a7987915). Лестница «Кошек» растила размер поля: 6×6 → 10×10, по
/// ступени на три уровня. Размер — не трудность: 10×10 с ровными областями решается в
/// лоб, а 8×8 с длинной «змеёй» заставляет рассуждать. Ту же ошибку мы уже делали на
/// лестнице судоку (там тоже росло число дырок, а не нужный приём) и лечили мерой —
/// `gradePuzzle` в `frontend/src/services/sudoku-grade.ts`: tier / steps / cost. Здесь
/// та же форма.
///
/// Приёмы — ступени меры, от узкого к широкому, в том порядке, в каком их пробует
/// человек (и решатель: после каждого хода снова с первой ступени):
///   1 · одно место — в цвете, строке или столбце осталась одна клетка;
///   2 · запирание — все места цвета лежат в одной строке (столбце): остальная строка
///       пуста; и наоборот — все места строки в одном цвете: остальной цвет пуст;
///   3 · группа — k цветов заперты в k строках (столбцах): остальные клетки этих
///       строк пусты; так же k строк в k цветах и k строк в k столбцах;
///   4 · касание — кошка в клетке съела бы ВСЕ места какого-то цвета, строки или
///       столбца: значит, в этой клетке её нет;
///   5 · перебор — ни один приём не двигает. Это честная ступень, а не провал меры:
///       она говорит «здесь без проб не обойтись».
///
/// ⚠️ Перебор меряется, но не исполняется: ход «наугад» берётся из разгадки (как в
/// разборе, `lesson.dart`), иначе мера зависела бы от удачи догадки.
library;

import 'rules.dart';

/// Приём — ступень меры. Номер ступени = `index + 1`.
enum CatsStep { single, confine, group, touch, trial, chain, nestedChain }

/// Итог меры.
class CatsGrade {
  const CatsGrade({required this.tier, required this.steps, required this.cost, required this.uses, this.solved = true});

  /// Самый сильный понадобившийся приём, 1…7.
  final int tier;

  /// Сколько раз пришлось применить приём (ход или вычёркивание).
  final int steps;

  /// Сумма ступеней всех применений: при равной [tier] различает карты по объёму работы.
  final int cost;

  /// Сколько раз применён каждый приём.
  final Map<CatsStep, int> uses;

  /// Решается ли логикой без проб.
  bool get logical => tier < 5 && solved;

  final bool solved;
}

/// Измерить карту. Карта обязана иметь единственное решение — иначе логика встанет, и
/// мера честно скажет «перебор».
CatsGrade gradeCats(CatsBoard board) => _solveCats(board);

/// Measure the deductions without ever consulting the stored answer.
CatsGrade gradeCatsWithProof(CatsBoard board) => _solveCats(board, proofOnly: true);

/// One proved placement and the deductions made before reaching it.
typedef CatsHint = ({
  int cell,
  int unit,
  Set<CatsStep> deductions,
  int? rejected,
  bool rejectedAfterSplit,
  int steps,
});

/// Pencil marks are personal notes and may be incorrect, so only revealed cats
/// constrain a hint. This path never reads the stored solution.
CatsHint? explainNextCat(CatsBoard board, Set<CatCell> revealed) {
  CatsHint? result;
  _solveCats(board, proofOnly: true, revealed: revealed, onHint: (hint) => result = hint);
  return result;
}

CatsGrade _solveCats(
  CatsBoard board, {
  bool proofOnly = false,
  Set<CatCell> revealed = const {},
  void Function(CatsHint)? onHint,
}) {
  final n = board.n;
  final cells = n * n;
  final cand = List<bool>.filled(cells, true);
  final cat = List<bool>.filled(cells, false);
  final uses = {for (final s in CatsStep.values) s: 0};
  var tier = 1, steps = 0, cost = 0, placed = 0;

  int rowOf(int i) => i ~/ n;
  int colOf(int i) => i % n;
  int regionOf(int i) => board.regionAt(i ~/ n, i % n);

  // Семьи единиц: в каждой строке, столбце и цвете ровно одна кошка.
  final rows = [for (var r = 0; r < n; r++) [for (var c = 0; c < n; c++) r * n + c]];
  final cols = [for (var c = 0; c < n; c++) [for (var r = 0; r < n; r++) r * n + c]];
  final regions = [for (var g = 0; g < n; g++) <int>[]];
  for (var i = 0; i < cells; i++) {
    regions[regionOf(i)].add(i);
  }
  final units = [...rows, ...cols, ...regions];

  bool done(List<int> unit) => unit.any((i) => cat[i]);
  List<int> live(List<int> unit) => [for (final i in unit) if (cand[i]) i];

  /// Кошка в [i] исключает [j]: та же строка, столбец, цвет или касание.
  bool kills(int i, int j) =>
      i != j &&
      (rowOf(i) == rowOf(j) ||
          colOf(i) == colOf(j) ||
          regionOf(i) == regionOf(j) ||
          ((rowOf(i) - rowOf(j)).abs() <= 1 && (colOf(i) - colOf(j)).abs() <= 1));

  void place(int i) {
    cat[i] = true;
    cand[i] = false;
    placed++;
    for (var j = 0; j < cells; j++) {
      if (cand[j] && kills(i, j)) cand[j] = false;
    }
  }

  for (final cell in revealed) {
    place(cell);
  }
  var forcedUnit = 0;
  var forcedCell = 0;
  int? firstRejected;
  var firstRejectedAfterSplit = false;

  void use(CatsStep s) {
    uses[s] = uses[s]! + 1;
    steps++;
    cost += s.index + 1;
    if (s.index + 1 > tier) tier = s.index + 1;
  }

  bool single() {
    for (final (index, u) in units.indexed) {
      if (done(u)) continue;
      final l = live(u);
      if (l.length == 1) {
        forcedUnit = index;
        forcedCell = l.first;
        place(l.first);
        use(CatsStep.single);
        return true;
      }
    }
    return false;
  }

  /// Запирание (k = 1) и группы (k ≥ 2) для пары семей: k открытых единиц из [a] лежат
  /// местами ровно в k единицах из [b] — значит, эти k кошек и займут эти k единиц, и
  /// прочие места в них пусты.
  bool lockFamily(List<List<int>> a, int Function(int) bIndex, int k) {
    final open = [for (final unit in a) if (!done(unit)) live(unit)]
        .where((cells) => cells.isNotEmpty)
        .toList();
    if (k >= open.length) return false;
    final masks = [
      for (final cells in open)
        cells.fold(0, (mask, cell) => mask | (1 << bIndex(cell))),
    ];
    final picked = <int>[];

    int countBits(int mask) {
      var count = 0;
      while (mask != 0) {
        mask &= mask - 1;
        count++;
      }
      return count;
    }

    bool walk(int from, int mask) {
      if (picked.length == k) {
        if (countBits(mask) != k) return false;
        var removed = false;
        for (final (index, cells) in open.indexed) {
          if (picked.contains(index)) continue;
          for (final cell in cells) {
            if ((mask & (1 << bIndex(cell))) != 0) {
              cand[cell] = false;
              removed = true;
            }
          }
        }
        return removed;
      }
      final lastStart = open.length - (k - picked.length);
      for (var index = from; index <= lastStart; index++) {
        final nextMask = mask | masks[index];
        if (countBits(nextMask) > k) continue;
        picked.add(index);
        if (walk(index + 1, nextMask)) return true;
        picked.removeLast();
      }
      return false;
    }

    return walk(0, 0);
  }

  bool lock(int k) {
    final families = <(List<List<int>>, int Function(int))>[
      (regions, rowOf), (regions, colOf),
      (rows, regionOf), (cols, regionOf),
      (rows, colOf), (cols, rowOf),
    ];
    for (final (a, b) in families) {
      if (lockFamily(a, b, k)) {
        use(k == 1 ? CatsStep.confine : CatsStep.group);
        return true;
      }
    }
    return false;
  }

  bool touch() {
    for (var i = 0; i < cells; i++) {
      if (!cand[i]) continue;
      for (final u in units) {
        if (done(u) || u.contains(i)) continue;
        final l = live(u);
        if (l.isNotEmpty && l.every((j) => kills(i, j))) {
          cand[i] = false;
          use(CatsStep.touch);
          return true;
        }
      }
    }
    return false;
  }

  // Reject an assumption only when every branch considered leads to a
  // row, column or region with no available cell. After forced placements,
  // the advanced proof explores both options in the first two-cell unit.
  bool contradicts(int candidate, int branches) {
    bool check(int cell, List<bool> possible, List<bool> taken, int depth) {
      void assume(int cell) {
        taken[cell] = true;
        possible[cell] = false;
        for (var j = 0; j < cells; j++) {
          if (possible[j] && kills(cell, j)) possible[j] = false;
        }
      }

      assume(cell);
      for (var pass = 0; pass <= n; pass++) {
        int? forced;
        List<int>? pair;
        for (final unit in units) {
          if (unit.any((cell) => taken[cell])) continue;
          final remaining = [for (final cell in unit) if (possible[cell]) cell];
          if (remaining.isEmpty) return true;
          if (remaining.length == 1) forced ??= remaining.first;
          if (remaining.length == 2) pair ??= remaining;
        }
        if (forced != null) {
          assume(forced);
          continue;
        }
        return depth > 0 &&
            pair != null &&
            pair.every((choice) => check(
              choice,
              List<bool>.of(possible),
              List<bool>.of(taken),
              depth - 1,
            ));
      }
      return false;
    }

    return check(candidate, List<bool>.of(cand), List<bool>.of(cat), branches);
  }

  void trial() {
    final cell = (board.solutionCells.where((i) => !cat[i]).toList()..sort()).first;
    place(cell);
    use(CatsStep.trial);
  }

  // Потолок итераций: каждый проход либо ставит кошку, либо вычёркивает клетку.
  for (var guard = 0; placed < n && guard < cells * 2 + n; guard++) {
    if (single()) {
      if (onHint != null) {
        onHint((
          cell: forcedCell,
          unit: forcedUnit,
          rejected: firstRejected,
          rejectedAfterSplit: firstRejectedAfterSplit,
          steps: steps,
          deductions: {
            for (final entry in uses.entries)
              if (entry.key != CatsStep.single && entry.value > 0) entry.key,
          },
        ));
        break;
      }
      continue;
    }
    if (lock(1)) continue;
    var moved = false;
    for (var k = 2; k < n && !moved; k++) {
      moved = lock(k);
    }
    if (moved) continue;
    if (touch()) continue;
    if (!proofOnly) {
      trial();
      continue;
    }
    int? rejected;
    var rejectionStep = CatsStep.trial;
    const contradictionSteps = [CatsStep.trial, CatsStep.chain, CatsStep.nestedChain];
    for (final (branches, step) in contradictionSteps.indexed) {
      for (var i = 0; i < cells; i++) {
        if (cand[i] && contradicts(i, branches)) {
          rejected = i;
          rejectionStep = step;
          break;
        }
      }
      if (rejected != null) break;
    }
    if (rejected == null) break;
    if (firstRejected == null) {
      firstRejected = rejected;
      firstRejectedAfterSplit = rejectionStep != CatsStep.trial;
    }
    cand[rejected] = false;
    use(rejectionStep);
  }
  assert(proofOnly || (placed == n && board.solutionCells.every((i) => cat[i])),
      'grade did not reach the solution');
  return CatsGrade(tier: tier, steps: steps, cost: cost, uses: uses, solved: placed == n);
}

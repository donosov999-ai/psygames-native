import 'dart:math';

import '../puzzles/engine.dart';
import '../puzzles/ladder.dart' show PuzzleModes;
import 'levels.dart';
import 'modes.dart';
import 'one_map.dart';
import 'resume.dart';
import 'rules.dart';

/// Доски единой карты классики (Денис, 24.12.2026): размеры, банк и движок Тэтхэма.
/// Движок только раздаёт доску; играют её на экране судоку, как любую другую.
class ClassicBoards {
  ClassicBoards(this._sizes, this._bank, {this.enginePath});

  final SideModes _sizes;
  final SudokuLevels _bank;
  final String? enginePath;

  static const _soloMode = 'Solo';
  TathamEngine? _engine;
  int _solo = -1;

  bool _open() {
    if (_solo >= 0) return true;
    try {
      final engine = _engine ??= TathamEngine.openPlatform(path: enginePath);
      _solo = engine.indexOf(_soloMode);
    } catch (_) {
      // Библиотеки нет (настольная проба) — играем доски банка той же трудности.
    }
    return _solo >= 0;
  }

  /// Доска места [position]. Одно [seed] — одна доска. [authored] — первая раздача
  /// ступени: у шести ступеней Тэтхэма она закреплена в его лестнице.
  SideBoard? board(int position, {required int seed, bool authored = false}) {
    final entry = classicOneMap[(position - 1).clamp(0, classicOneMap.length - 1)];
    if (entry.size) return _sizes.boardFor(SideMode.classic, entry.level, seed: seed);
    if (entry.level == 0) {
      final step = PuzzleModes.all[_soloMode]?.steps.elementAtOrNull(entry.tatham! - 1);
      if (step != null) {
        final deal = _deal(position, step.params, authored ? step.seed ?? seed : seed);
        if (deal != null) return deal;
      }
    }
    final row = _bank.bankBoard(entry.rating!, seed: seed);
    return row == null ? null : _side(position, row.puzzle, row.solution);
  }

  SideBoard? _deal(int position, String params, int seed) {
    if (!_open() || !_engine!.start(_solo, params, seed)) return null;
    final save = _engine!.saveGame();
    final puzzle = save == null ? null : soloGrid(_field(save, 'DESC') ?? '');
    final solution = puzzle == null ? null : solveGrid(puzzle, 9, 3, 3);
    return solution == null ? null : _side(position, puzzle!, solution);
  }

  static SideBoard _side(int position, List<List<int>> puzzle, List<List<int>> solution) => SideBoard(
    step: position, n: 9, br: 3, bc: 3, puzzle: puzzle, solution: solution,
    geometry: const BoardGeometry(), geometryJson: const {},
  );
}

/// Строка записи движка: «ИМЯ     :длина:значение».
Iterable<(String, String)> _fields(String save) => RegExp(r'^([A-Z]+) *:\d+:(.*)$', multiLine: true)
    .allMatches(save).map((m) => (m[1]!, m[2]!));

String? _field(String save, String name) =>
    _fields(save).where((f) => f.$1 == name).map((f) => f.$2).firstOrNull;

/// Поле 9×9 из описания Solo: буквы — пропуски (a = 1 … z = 26), «_» разделяет цифры.
List<List<int>>? soloGrid(String desc) {
  final cells = <int>[];
  for (final token in RegExp(r'[a-z]|\d+|.').allMatches(desc).map((m) => m[0]!)) {
    if (token == '_') continue;
    final digit = int.tryParse(token);
    if (digit != null) {
      if (digit < 1 || digit > 9) return null;
      cells.add(digit);
    } else {
      final gap = token.codeUnitAt(0) - 96;
      if (gap < 1 || gap > 26) return null;
      cells.addAll(List.filled(gap, 0));
    }
  }
  return cells.length != 81 ? null : [for (var r = 0; r < 9; r++) cells.sublist(r * 9, r * 9 + 9)];
}

/// Незаконченная партия «Судоку Тэтхэма» 9×9 — снимком нашего экрана. Ходы лежат в записи
/// движка строками: «Rx,y,n» — цифра, «Px,y,n» — пометка, «M» — все пометки.
Map<String, Object?>? soloResume(Map<String, Object?>? saved, int position) {
  final save = saved?['snapshot'];
  final elapsed = saved?['elapsedMs'];
  if (save is! String || elapsed is! int || saved?['lesson'] == true) return null;
  final step = PuzzleModes.all[ClassicBoards._soloMode]?.steps
      .elementAtOrNull((classicOneMap[position - 1].tatham ?? 0) - 1);
  if (step == null || _field(save, 'PARAMS') != step.params) return null;
  final puzzle = soloGrid(_field(save, 'DESC') ?? '');
  final solution = puzzle == null ? null : solveGrid(puzzle, 9, 3, 3);
  if (solution == null) return null;
  final grid = [for (final row in puzzle!) [...row]];
  final marks = [for (var r = 0; r < 9; r++) List.filled(9, 0)];
  final done = max(0, (int.tryParse(_field(save, 'STATEPOS') ?? '') ?? 1) - 1);
  final moves = _fields(save).where((f) => const {'MOVE', 'SOLVE', 'RESTART'}.contains(f.$1)).take(done);
  for (final (kind, move) in moves) {
    if (kind == 'SOLVE' || move.startsWith('S')) return null;
    if (kind == 'RESTART') {
      for (var r = 0; r < 9; r++) {
        grid[r] = [...puzzle[r]];
        marks[r] = List.filled(9, 0);
      }
    } else if (move.startsWith('M')) {
      for (var r = 0; r < 9; r++) {
        for (var c = 0; c < 9; c++) {
          if (grid[r][c] == 0) marks[r][c] = 511;
        }
      }
    } else {
      final m = RegExp(r'^([PR])(\d),(\d),(\d)$').firstMatch(move);
      if (m == null) return null;
      final c = int.parse(m[2]!), r = int.parse(m[3]!), v = int.parse(m[4]!);
      if (r > 8 || c > 8) return null;
      if (m[1] == 'P' && v > 0) {
        marks[r][c] ^= 1 << (v - 1);
      } else {
        grid[r][c] = v;
        marks[r][c] = 0;
      }
    }
  }
  if ('$grid' == '$solution') return null;
  return sudokuSnapshot(
    mode: SideMode.classic.name, level: position, road: 'normal', variant: 'none',
    n: 9, br: 3, bc: 3, puzzle: puzzle, solution: solution, grid: grid,
    given: [for (final row in puzzle) [for (final v in row) v != 0]],
    colors: [for (var r = 0; r < 9; r++) List.filled(9, 0)], marks: marks,
    geometry: const {}, errors: 0, hintUses: 0, hintMax: 0, backtracks: 0,
    elapsed: elapsed ~/ 1000, moves: const [],
  );
}

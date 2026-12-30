import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'levels.dart';
import 'modes.dart';
import 'rules.dart';

/// Доски, которых нет в лестнице: уровни режима после её ступеней.
const sudokuVariantAsset = 'assets/levels/sudoku-variant-modes.json';

/// Уровней в каждом режиме-варианте: ступени лестницы и новые, посложнее.
const sudokuVariantLevels = 10;

/// Доски режима-варианта. Первые уровни — те же ступени лестницы (их же данные, второй копии
/// нет), дальше свои. Лестница и её прогресс от режима не зависят.
Future<SideModes> loadVariantBoards(SideMode mode, [SudokuLevels? ladder]) async {
  final levels = ladder ?? await SudokuLevels.load();
  final steps = <int, List<SideBoard>>{};
  for (final (i, level) in variantLadderLevels(levels, mode).indexed) {
    steps[i + 1] = [
      for (var k = 0; k < levels.boardsFor(level); k++)
        if (levels.boardAt(level, k) case final b?)
          SideBoard(
            step: i + 1, n: b.n, br: b.br, bc: b.bc,
            puzzle: b.puzzle, solution: b.solution,
            geometry: b.geometry, geometryJson: b.geometryJson, tier: b.tier,
          ),
    ];
  }
  final json = jsonDecode(await rootBundle.loadString(sudokuVariantAsset)) as Map<String, Object?>;
  final own = (json['modes'] as Map)[mode.name] as List? ?? const [];
  for (final row in own.cast<Map<String, Object?>>()) {
    final n = (row['n'] as num).toInt(), step = (row['step'] as num).toInt();
    final geometry = (row['geometry'] as Map).cast<String, Object?>();
    (steps[step] ??= []).add(SideBoard(
      step: step, n: n,
      br: (row['br'] as num).toInt(), bc: (row['bc'] as num).toInt(),
      puzzle: SudokuLevels.parseCells(row['puzzle'] as String, n),
      solution: SudokuLevels.parseCells(row['solution'] as String, n),
      geometry: BoardGeometry.fromJson(geometry), geometryJson: geometry,
      tier: (row['tier'] as num?)?.toInt(),
    ));
  }
  return SideModes.of({mode.name: steps});
}

/// Ступени лестницы с этим правилом, по порядку.
List<int> variantLadderLevels(SudokuLevels ladder, SideMode mode) => [
  for (var level = 1; level <= ladder.lastLevel; level++)
    if (ladder.config(level).variant == mode.name) level,
];

SudokuBoard variantAsLadder(SideMode mode, SideBoard side) => SudokuBoard(
  level: side.step, n: side.n, br: side.br, bc: side.bc, variant: mode.name,
  puzzle: side.puzzle, solution: side.solution,
  geometry: side.geometry, geometryJson: side.geometryJson, tier: side.tier,
);

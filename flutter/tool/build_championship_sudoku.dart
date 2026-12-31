// Run from flutter: dart tool/build_championship_sudoku.dart [--check]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/sudoku/championship/puzzle.dart';

List<int> sudokuSolution(int n, int height, Random random) {
  final width = n ~/ height;
  List<int> shuffled(int length) =>
      List.generate(length, (i) => i)..shuffle(random);
  final rows = [
    for (final band in shuffled(width))
      for (final row in shuffled(height)) band * height + row,
  ];
  final columns = [
    for (final stack in shuffled(height))
      for (final col in shuffled(width)) stack * width + col,
  ];
  final digits = shuffled(n);
  return [
    for (final row in rows)
      for (final column in columns)
        digits[(row * width + row ~/ height + column) % n] + 1,
  ];
}

ChampionshipPuzzle generate(ChampionshipVariant variant, int level) {
  final random = Random(726021 + variant.index * 1009 + level);
  late ChampionshipPuzzle puzzle;
  late List<int> solution;
  switch (variant) {
    case ChampionshipVariant.linked:
      solution = [
        for (var grid = 0; grid < 3; grid++) ...sudokuSolution(6, 2, random),
      ];
      puzzle = ChampionshipPuzzle(
        variant: variant,
        givens: solution,
        leftMask: List.generate(36, (i) => solution[i] == solution[36 + i] - 1),
        rightMask: List.generate(
          36,
          (i) => solution[72 + i] == solution[36 + i] + 1,
        ),
      );
    case ChampionshipVariant.flower:
      puzzle = ChampionshipPuzzle(variant: variant, givens: List.filled(49, 0));
      solution = puzzle.solve(limit: 1, random: random).single;
    case ChampionshipVariant.polyomino:
      final size = level + 1;
      var islands = <List<int>>[];
      for (var attempt = 0; attempt < 1000 && islands.isEmpty; attempt++) {
        solution = sudokuSolution(9, 3, random);
        islands = parityComponents(solution, size);
      }
      if (islands.isEmpty) {
        throw StateError('Could not build a size $size island');
      }
      puzzle = ChampionshipPuzzle(
        variant: variant,
        givens: solution,
        islandSize: size,
        islands: islands,
      );
  }

  final clues = solution.toList();
  final order = List.generate(clues.length, (i) => i)..shuffle(random);
  // The starter's only blank exercises the characteristic rule.
  final firstMarked = switch (variant) {
    ChampionshipVariant.linked => puzzle.leftMask.indexOf(true),
    ChampionshipVariant.flower => 0,
    ChampionshipVariant.polyomino => puzzle.islands.first.first,
  };
  if (level == 1 && firstMarked >= 0) {
    order.remove(firstMarked);
    order.insert(0, firstMarked);
  }
  final target = level == 1
      ? 1
      : switch (variant) {
          ChampionshipVariant.linked => 52,
          ChampionshipVariant.flower => 28,
          ChampionshipVariant.polyomino => 30 + level * 2,
        };
  var removed = 0;
  for (final cell in order) {
    clues[cell] = 0;
    if (puzzle.withGivens(clues).solve().length != 1) {
      clues[cell] = solution[cell];
    } else if (++removed == target) {
      break;
    }
  }
  final result = puzzle.withGivens(clues);
  if (removed != target ||
      !result.isSolved(solution) ||
      result.solve().length != 1) {
    throw StateError('Failed to certify ${variant.id} $level');
  }
  return result;
}

void main(List<String> args) {
  final bank = {
    for (final variant in ChampionshipVariant.values)
      variant.id: [
        for (
          var level = 1;
          level <= (variant == ChampionshipVariant.polyomino ? 4 : 2);
          level++
        )
          generate(variant, level).toJson(),
      ],
  };
  final data = '${const JsonEncoder.withIndent('  ').convert(bank)}\n';
  final file = File('assets/levels/sudoku-championship.json');
  if (args.contains('--check')) {
    if (file.readAsStringSync() != data) {
      throw StateError('Championship Sudoku bank is stale');
    }
  } else {
    file.writeAsStringSync(data);
  }
}

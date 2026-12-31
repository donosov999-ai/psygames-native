import 'cells.dart';
import 'knot.dart';
import 'logic.dart';
import 'mix.dart';
import 'mode.dart';
import 'paths.dart';
import 'regions.dart';
import 'rules.dart';
import 'sudoku_rules.dart';
import 'trails.dart';

/// Все чемпионатные режимы раздела, по семьям движка.
const worldModes = <WorldMode>[
  ...LoopRule.values,
  ...PathRule.values,
  ...RegionRule.values,
  ...CellRule.values,
  ...TrailRule.values,
  ...LogicRule.values,
  ...SudokuRule.values,
  ...MixRule.values,
  ...KnotRule.values,
];

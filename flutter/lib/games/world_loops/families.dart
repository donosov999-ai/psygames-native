import 'cells.dart';
import 'logic.dart';
import 'mode.dart';
import 'paths.dart';
import 'regions.dart';
import 'rules.dart';
import 'sudoku_rules.dart';
import 'trails.dart';

/// Куда режимы встали в «Пространстве». Состав семей утверждает Денис: здесь
/// только присоединение к уже существующим, новых семей не заведено.
const worldLoopFamily = <WorldMode>[
  ...LoopRule.values,
  PathRule.doubleCountry,
  PathRule.permaculture,
  PathRule.ringring,
];
const worldLineFamily = <WorldMode>[
  PathRule.mintonette,
  PathRule.hungarianLink,
  PathRule.urumiSpirals,
  PathRule.curveData,
  PathRule.snakePit,
  PathRule.persistence,
  PathRule.golemGrad,
  ...TrailRule.values,
];
final worldCutFamily = <WorldMode>[
  for (final mode in RegionRule.values)
    if (!worldRectangleFamily.contains(mode)) mode,
  CellRule.slashPack,
  CellRule.sashikabe,
  CellRule.pentopia,
  CellRule.quadPentopia,
  CellRule.juosan,
];
const worldNumberFamily = <WorldMode>[
  CellRule.hidato,
  CellRule.knightHidato,
  CellRule.mathPath,
  CellRule.meandering,
];


/// Хаб «Судоку»: логика на клетках. Две новые семьи и прибавка к уже
/// существующим «Прямоугольникам»; отдельных карточек нет.
const worldRectangleFamily = <WorldMode>[RegionRule.recto, RegionRule.araf];
final worldShadeFamily = <WorldMode>[
  for (final mode in LogicRule.values)
    if (mode.fill != LogicFill.digits) mode,
];
final worldDigitFamily = <WorldMode>[
  for (final mode in LogicRule.values)
    if (mode.fill == LogicFill.digits) mode,
];

const worldSudokuFamily = <WorldMode>[...SudokuRule.values];

String worldIcon(WorldMode mode) => switch (mode.ink) {
  WorldInk.trail => 'map',
  WorldInk.line => 'git-network',
  WorldInk.regions => 'cut',
  WorldInk.numbers => 'numeric',
  WorldInk.dashes => 'apps',
  WorldInk.slashes => 'cut',
  WorldInk.shade || WorldInk.stones => 'contrast',
};

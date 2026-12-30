import 'cells.dart';
import 'mode.dart';
import 'paths.dart';
import 'regions.dart';
import 'rules.dart';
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
const worldCutFamily = <WorldMode>[
  ...RegionRule.values,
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

String worldIcon(WorldMode mode) => switch (mode.ink) {
  WorldInk.trail => 'map',
  WorldInk.line => 'git-network',
  WorldInk.regions => 'cut',
  WorldInk.numbers => 'numeric',
  WorldInk.dashes => 'apps',
  WorldInk.slashes => 'cut',
  WorldInk.shade || WorldInk.stones => 'contrast',
};

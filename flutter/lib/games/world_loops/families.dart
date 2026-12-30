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

String worldIcon(WorldMode mode) => switch (mode) {
  SudokuRule.entropic => 'analytics',
  SudokuRule.missingArrow => 'arrow-forward',
  SudokuRule.missingThermo => 'trending-up',
  SudokuRule.noThree => 'reorder-four',
  SudokuRule.apartLine => 'polygon',
  SudokuRule.tunnel => 'train',
  SudokuRule.slot => 'sync',
  SudokuRule.trishula => 'git-merge',
  SudokuRule.consecutive => 'link',
  SudokuRule.transparent => 'ellipse',
  SudokuRule.termination => 'flag',
  SudokuRule.squares => 'square-outline',
  SudokuRule.enemies => 'shield',
  SudokuRule.friends => 'happy',
  SudokuRule.sameNeighbours => 'copy',
  SudokuRule.mirror => 'git-compare',
  SudokuRule.escape => 'navigate',
  SudokuRule.diagonalApart => 'shuffle',
  SudokuRule.search6 => 'search',
  SudokuRule.weighted => 'calculator',
  SudokuRule.sandwich => 'layers',
  LogicRule.tapa => 'grid',
  LogicRule.heyawake => 'home',
  LogicRule.kurotto => 'ellipse',
  LogicRule.physarum => 'git-branch',
  LogicRule.cave => 'eye',
  LogicRule.coral => 'leaf',
  LogicRule.islandNations => 'flag',
  LogicRule.islands => 'map',
  LogicRule.litsSize => 'extension-puzzle',
  LogicRule.creek => 'cloud',
  LogicRule.streams => 'share-social',
  LogicRule.lakes => 'water',
  LogicRule.oasis => 'flower-outline',
  LogicRule.futari => 'link',
  LogicRule.noFour => 'warning',
  LogicRule.stars => 'planet',
  LogicRule.ripple => 'sync',
  LogicRule.suguru => 'numeric',
  LogicRule.neighbours => 'git-compare',
  LogicRule.sukoro => 'calculator',
  LogicRule.doppelblock => 'apps',
  LogicRule.nemo => 'navigate',
  _ => _inkIcon(mode.ink),
};

String _inkIcon(WorldInk ink) => switch (ink) {
  WorldInk.trail => 'map',
  WorldInk.line => 'git-network',
  WorldInk.regions => 'cut',
  WorldInk.numbers => 'numeric',
  WorldInk.dashes => 'apps',
  WorldInk.slashes => 'cut',
  WorldInk.shade || WorldInk.stones => 'contrast',
};

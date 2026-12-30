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
  SudokuRule.outside => 'arrow-forward',
  SudokuRule.outside234 => 'list-outline',
  SudokuRule.antiOutside => 'eye-off',
  SudokuRule.firstParity => 'contrast',
  SudokuRule.beforeNine => 'chevron-forward',
  SudokuRule.maximin => 'swap-vertical',
  SudokuRule.minimax => 'add-circle',
  SudokuRule.nextNine => 'git-compare',
  SudokuRule.nextX => 'search',
  SudokuRule.distances => 'swap-horizontal',
  SudokuRule.unordered => 'shuffle',
  SudokuRule.primeRun => 'flash',
  SudokuRule.indexOne => 'locate',
  SudokuRule.magicSword => 'shield',
  SudokuRule.rossini => 'musical-note',
  SudokuRule.pole => 'flag',
  SudokuRule.antiDiagonal => 'cut',
  SudokuRule.multiDiagonal => 'git-network',
  SudokuRule.queen => 'diamond',
  SudokuRule.disguisedQueen => 'person',
  SudokuRule.antiWindoku => 'browsers',
  SudokuRule.labyrinth => 'maze',
  SudokuRule.ticTacToe => 'grid',
  SudokuRule.fractal => 'layers',
  SudokuRule.touchy => 'hand-left',
  SudokuRule.topBottom => 'swap-vertical',
  SudokuRule.parityDomino => 'contrast',
  SudokuRule.inequality => 'funnel',
  SudokuRule.relation => 'shuffle',
  SudokuRule.repeated => 'repeat',
  SudokuRule.battenburg => 'cafe',
  SudokuRule.differences => 'remove-circle',
  SudokuRule.exclusion => 'skull',
  SudokuRule.equalSums => 'magnet',
  SudokuRule.plusMinus => 'add-circle',
  SudokuRule.dotSum => 'disc',
  SudokuRule.products => 'calculator',
  SudokuRule.divisor => 'pizza',
  SudokuRule.diagonalBars => 'link',
  SudokuRule.sameParity => 'color-fill',
  SudokuRule.antiXv => 'warning',
  SudokuRule.fortress => 'business',
  SudokuRule.sameProduct => 'flask',
  SudokuRule.sameSum => 'basket',
  SudokuRule.sequences => 'trending-up',
  SudokuRule.upperRight => 'triangle',
  SudokuRule.selfJoint => 'home',
  SudokuRule.alive => 'keypad',
  SudokuRule.disparity => 'contrast',
  SudokuRule.leader => 'paw',
  SudokuRule.insideTowers => 'business',
  SudokuRule.pointing => 'navigate',
  SudokuRule.pointNext => 'arrow-forward',
  SudokuRule.sumDetector => 'eye',
  SudokuRule.hundred => 'numeric',
  SudokuRule.hundredDisjoint => 'apps',
  SudokuRule.hundredEdge => 'scan',
  SudokuRule.hundredDiagonal => 'cut',
  SudokuRule.hundredOutside => 'list-outline',
  SudokuRule.hundredInequality => 'funnel',
  SudokuRule.hundredSequence => 'trending-up',
  SudokuRule.hundredTowers => 'business',
  SudokuRule.coded => 'text',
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

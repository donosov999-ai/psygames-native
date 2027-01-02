import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const countingFamilies = <HubFamily>[
  HubFamily('familyCountFast', [
    HubModeSection('familyCountFast', [
      '/games/math-sprint',
      '/games/math-sprint?mode=flash-sum',
      '/games/math-sprint?mode=decimal-roots',
      '/games/math-sprint?mode=signed-expressions',
      '/games/math-sprint?mode=digit-filter',
      '/games/math-sprint?mode=fraction-compare',
      '/games/math-sprint?mode=largest-result',
      '/games/math-sprint?mode=closest-denominator',
      '/games/math-sprint?mode=fraction-sum',
      '/games/math-sprint?mode=product-root',
      '/games/math-sprint?mode=division-remainder',
      '/games/math-sprint?mode=product-check',
      '/games/calendar-weekday',
      '/games/math-slider',
      '/games/counter',
      '/games/number-bonds',
      '/games/counter?mode=mixed',
      '/games/darts',
      '/games/pattern',
      '/games/mobile-balance',
    ]),
  ], labels: {'/games/counter': 'suiteSum'}, prefixes: {
    '/games/counter?mode=mixed': 'suiteSum',
  }),
  HubFamily('familyNumberGrid', [
    HubModeSection('familySums', [
      '/games/kakuro',
      '/games/kakurasu',
      '/games/products',
      '/games/largest-number',
      '/games/summon',
      '/games/counter?mode=number-groups-hex',
      '/games/counter?mode=number-groups-polygons',
      '/games/counter?mode=number-star',
      '/games/counter?mode=shooting-gallery',
    ]),
    HubModeSection('familyRows', [
      '/games/arithmetic-square',
      '/games/math-slider?mode=arithmetic-grid',
      '/games/tomtom',
      '/games/invisible-mathrax',
      '/games/counter?mode=growth-grid',
      '/games/dice-poker',
      '/games/number-triplets',
    ]),
    HubModeSection('familyPyramids', [
      '/games/number-pyramid',
      '/games/balanced-parity',
      '/games/suguru-dice',
      '/games/poker-divider',
      '/games/pattern?mode=increasing-walk',
    ]),
  ]),
  HubFamily('familyNumberPuzzles', [
    HubModeSection('familySticks', [
      '/games/matchstick-math',
      '/games/matchstick-math?mode=roman',
      '/games/broken-calculator',
      '/games/broken-calculator?mode=segment-multiplication',
      '/games/long-division',
      '/games/puzzles?mode=Guess',
    ]),
    HubModeSection('familyExpressions', [
      '/games/math-slider?mode=bracket-extrema',
      '/games/math-slider?mode=expression-strips',
      '/games/math-slider?mode=equal-expression-strips',
      '/games/math-slider?mode=approximate-pi',
      '/games/math-slider?mode=arithmetic-target',
      '/games/math-slider?mode=paired-expressions',
      '/games/math-slider?mode=prime-combinations',
      '/games/math-slider?mode=optic-glasses',
    ]),
  ]),
  HubFamily('puzzlesMines', [
    HubModeSection('puzzlesMines', [
      '/games/puzzles?mode=Mines',
      '/games/colored-mines',
      '/games/mine-field',
      '/games/linesweeper',
      '/games/linesweeper-pair',
      '/games/puzzles?mode=Mines&variant=magic-mines',
      '/games/puzzles?mode=Mines&variant=number-neighbors',
      '/games/puzzles?mode=Mines&variant=hex-mine-loop',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const countingFamilyKeys = <String>[
  'familyCountFast',
  'familyNumberGrid',
  'familySums',
  'familyRows',
  'familyPyramids',
  'familyNumberPuzzles',
  'familySticks',
  'familyExpressions',
  'puzzlesMines',
];

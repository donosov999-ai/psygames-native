enum DiogenGame {
  tentPairs(
    'tent-pairs',
    'diogenTentPairs',
    'diogenTentPairsRule',
    '/games/puzzles?mode=Tents',
  ),
  coloredMines(
    'colored-mines',
    'diogenColoredMines',
    'diogenColoredMinesRule',
    '/games/puzzles?mode=Mines',
  ),
  towerProduct(
    'tower-product',
    'diogenTowerProduct',
    'diogenTowerProductRule',
    '/games/puzzles?mode=Towers',
  ),
  stripMagnets(
    'strip-magnets',
    'diogenStripMagnets',
    'diogenStripMagnetsRule',
    '/games/puzzles?mode=Magnets',
  ),
  robot('program-robot', 'diogenRobot', 'diogenRobotRule', null, true),
  calculator('broken-calculator', 'diogenCalculator', 'diogenCalculatorRule'),
  rollingMaze(
    'rolling-maze',
    'diogenRollingMaze',
    'diogenRollingMazeRule',
    null,
    true,
  ),
  circles('counting-circles', 'diogenCircles', 'diogenCirclesRule'),
  minimax(
    'tower-minimax',
    'diogenMinimax',
    'diogenMinimaxRule',
    '/games/puzzles?mode=Towers',
  ),
  creasing(
    'sudoku-creasing',
    'diogenCreasing',
    'diogenCreasingRule',
    '/games/sudoku-classic',
  ),
  stripe(
    'sudoku-alternating-stripes',
    'diogenStripe',
    'diogenStripeRule',
    '/games/sudoku-classic',
  ),
  flame(
    'sudoku-flame-path',
    'diogenFlame',
    'diogenFlameRule',
    '/games/sudoku-classic',
  ),
  pinocchio(
    'sudoku-pinocchio',
    'diogenPinocchio',
    'diogenPinocchioRule',
    '/games/sudoku-classic',
  ),
  clone(
    'sudoku-clone',
    'diogenClone',
    'diogenCloneRule',
    '/games/sudoku-classic',
  ),
  antiClone(
    'sudoku-anti-clone',
    'diogenAntiClone',
    'diogenAntiCloneRule',
    '/games/sudoku-classic',
  );

  const DiogenGame(
    this.slug,
    this.nameKey,
    this.ruleKey, [
    this.parent,
    this.hasNativeLesson = false,
  ]);

  final String slug;
  final String nameKey;
  final String ruleKey;
  final String? parent;
  final bool hasNativeLesson;
  String get route => '/games/$slug';
  String get gameId => slug.replaceAll('-', '_');
}

const diogenKeys = <String>[
  'diogenTentPairs',
  'diogenTentPairsRule',
  'diogenColoredMines',
  'diogenColoredMinesRule',
  'diogenTowerProduct',
  'diogenTowerProductRule',
  'diogenStripMagnets',
  'diogenStripMagnetsRule',
  'diogenRobot',
  'diogenRobotRule',
  'diogenCalculator',
  'diogenCalculatorRule',
  'diogenRollingMaze',
  'diogenRollingMazeRule',
  'diogenCircles',
  'diogenCirclesRule',
  'diogenMinimax',
  'diogenMinimaxRule',
  'diogenCreasing',
  'diogenCreasingRule',
  'diogenStripe',
  'diogenStripeRule',
  'diogenFlame',
  'diogenFlameRule',
  'diogenPinocchio',
  'diogenPinocchioRule',
  'diogenClone',
  'diogenCloneRule',
  'diogenAntiClone',
  'diogenAntiCloneRule',
  'diogenGardensRule',
];

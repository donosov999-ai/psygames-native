import '../../shell/hub_screen.dart';

/// Тропы названы по своим разделам (решение Дениса 01.01.2027). Ключи стоят данными, этот
/// список собирает их в словарь.
const hubTrailKeys = <String>[
  'trailSudoku', 'trailPuzzles', 'trailMemory', 'trailSpace', 'trailAttention', 'trailWords',
  'trailMnemonics', 'trailHearing', 'trailRelax', 'trailLanguages',
];

const sudokuTrailCard = HubCard(
  route: '/games/sudoku',
  icon: 'apps',
  nameKey: 'trailSudoku',
  descKey: 'levelMap',
  type: null,
  levelKey: 'sudoku',
);

const classicalSudokuCard = HubCard(
  route: '/games/sudoku-classic',
  icon: 'apps',
  nameKey: 'sudokuClassicStandalone',
  descKey: 'sudokuDesc',
  type: null,
  levelKey: 'sudoku_classic',
);

const spanTrailCard = HubCard(
  route: '/games/span-trail',
  icon: 'apps',
  nameKey: 'trailMemory',
  descKey: 'levelMap',
  type: null,
  levelKey: 'span_grid_trail',
);

const spatialTrailCard = HubCard(
  route: '/games/spatial-trail',
  icon: 'apps',
  nameKey: 'trailSpace',
  descKey: 'levelMap',
  type: null,
);

const attentionTrailCard = HubCard(
  route: '/games/attention-trail',
  icon: 'apps',
  nameKey: 'trailAttention',
  descKey: 'levelMap',
  type: null,
  levelKey: 'attention_trail',
);

const objectTrackerCard = HubCard(
  route: '/games/object-tracker',
  icon: 'locate',
  nameKey: 'objectTracker',
  descKey: 'objectTrackerDesc',
  type: null,
);

const wordsTrailCard = HubCard(
  route: '/games/words-trail',
  icon: 'apps',
  nameKey: 'trailWords',
  descKey: 'levelMap',
  type: null,
);

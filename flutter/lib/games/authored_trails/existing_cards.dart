import '../../shell/hub_screen.dart';

const sudokuTrailCard = HubCard(
  route: '/games/sudoku',
  icon: 'apps',
  nameKey: 'sudokuTrailTitle',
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
  nameKey: 'spanGroup',
  descKey: 'levelMap',
  type: null,
  levelKey: 'span_grid_trail',
);

const spatialTrailCard = HubCard(
  route: '/games/spatial-trail',
  icon: 'apps',
  nameKey: 'spatialGroup',
  descKey: 'levelMap',
  type: null,
);

const attentionTrailCard = HubCard(
  route: '/games/attention-trail',
  icon: 'apps',
  nameKey: 'attentionConflict',
  descKey: 'levelMap',
  type: null,
  levelKey: 'attention_trail',
);

const wordsTrailCard = HubCard(
  route: '/games/words-trail',
  icon: 'apps',
  nameKey: 'wordsGroup',
  descKey: 'levelMap',
  type: null,
);

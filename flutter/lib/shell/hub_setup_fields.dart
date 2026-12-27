import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../games/animal_queue/model.dart';
import '../games/animal_queue/screen.dart' show AnimalQueueBoard;
import '../games/cake_place/board.dart';
import '../games/cake_place/model.dart';
import '../games/cake_sort/board.dart';
import '../games/cake_sort/level_bank.dart';
import '../games/card_solitaire/klondike.dart';
import '../games/card_layout/screen.dart' show CardLayoutPreview;
import '../games/pentomino/screen.dart' show PentominoPreview;
import '../games/card_solitaire/screen.dart' show KlondikeBoard, KlondikeSeeds;
import '../games/dots_connect/board.dart';
import '../games/dots_connect/level_bank.dart';
import '../games/dots_connect/model.dart';
import '../games/hanoi/board.dart';
import '../games/hanoi/model.dart' show HanoiState;
import '../games/kids_sort/screen.dart' show KidsSortSetupField;
import '../games/sort_tubes/board.dart';
import '../games/sort_tubes/level_bank.dart';
import '../games/submarines/screen.dart' show SubmarinesSetupField;
import '../games/tower_london/board.dart';
import '../games/tower_london/level_bank.dart';
import '../games/visual_search/screen.dart' show VisualSearchSetupField;
import 'l10n.dart';
import 'setup_scroll.dart';

/// A passive sample supplied by the game. It can select a board, but it does
/// not instantiate the game screen, attach handlers or write the level.
typedef HubSetupField = ({
  int? lastLevel,
  Widget Function(int level) board,
});

Future<HubSetupField?> loadHubSetupField(String path) async {
  switch (path) {
    case '/games/dots-connect':
      final bank = await loadDotsLevelBank();
      if (bank.levels.isEmpty) return null;
      return (
        lastLevel: bank.levels.length,
        board: (level) {
          final puzzle = bank.byLevel(level);
          return Semantics(
            label: '${L.t('dotsConnect')} · ${puzzle.size}×${puzzle.size}',
            child: DotsBoard(
              key: ValueKey('dots-preview-$level'),
              level: puzzle,
              game: DotsGame(puzzle),
              fieldHeight: GameSetupPreview.height,
            ),
          );
        },
      );
    case '/games/submarines':
      return (
        lastLevel: null,
        board: (level) => SubmarinesSetupField(
          key: ValueKey('submarines-preview-$level'),
          level: level,
        ),
      );
    case '/games/water-sort':
      return _loadTubes(TubeSkin.water);
    case '/games/ball-sort':
      return _loadTubes(TubeSkin.balls);
    case '/games/nut-sort':
      return _loadTubes(TubeSkin.nuts);
    case '/games/cake-sort':
      return _loadCakeTable(CakeSkin.cake);
    case '/games/pizza-sort':
      return _loadCakeTable(CakeSkin.pizza);
    case '/games/cake-place':
      final levels = PlaceLevelSet.fromJsonString(
          await rootBundle.loadString('assets/levels/cake_place.json'));
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 390,
          height: 420,
          board: PlaceTable(
            key: ValueKey('cake-place-preview-$level'),
            game: PlaceGame.start(levels.byLevel(level)),
            height: 420,
            selected: null,
          ),
        ),
      );
    case '/games/card-layout':
      return (lastLevel: 1, board: (_) => const CardLayoutPreview());
    case '/games/pentomino':
      return (lastLevel: 1, board: (_) => const PentominoPreview());
    case '/games/card-solitaire':
      final seeds = await KlondikeSeeds.load();
      return (
        lastLevel: null,
        board: (level) {
          final deal = seeds.forLevel(level);
          return _fitBoard(
            width: 390,
            height: 420,
            board: KlondikeBoard(
              key: ValueKey('card-solitaire-preview-$level'),
              game: Klondike.deal(deal.seed, drawCount: deal.draw),
              height: 420,
            ),
          );
        },
      );
    case '/games/hanoi':
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 430,
          height: 224,
          board: HanoiBoard(
            key: ValueKey('hanoi-preview-$level'),
            state: HanoiState.start(level),
            fieldHeight: 224,
            selected: null,
          ),
        ),
      );
    case '/games/tower-london':
      final bank = await loadTowerLondonLevelBank();
      if (bank.levels.isEmpty) return null;
      return (
        lastLevel: null,
        board: (level) {
          final puzzle = bank.byLevel(level).puzzles.first;
          return _fitBoard(
            width: 430,
            height: 240,
            board: TolBoard(
              key: ValueKey('tower-london-preview-$level'),
              state: puzzle.start.copy(),
              goal: puzzle.goal,
              fieldHeight: 240,
              selected: null,
            ),
          );
        },
      );
    case '/games/animal-queue':
      final samples = <int, AnimalQueue>{};
      return (
        lastLevel: null,
        board: (int level) => _fitBoard(
          width: 630,
          height: 380,
          board: AnimalQueueBoard(
            key: ValueKey('animal-queue-preview-$level'),
            game: samples.putIfAbsent(
              level,
              () => generateQueue(level, Random(700 + level), attempts: 1).game,
            ),
          ),
        ),
      );
    case '/games/kids-sort':
      return (
        lastLevel: null,
        board: (level) => KidsSortSetupField(
          key: ValueKey('kids-sort-preview-$level'),
          level: level,
        ),
      );
    case '/games/visual-search':
      return (
        lastLevel: null,
        board: (level) => _fitBoard(
          width: 468,
          height: 380,
          board: VisualSearchSetupField(
            key: ValueKey('visual-search-preview-$level'),
            level: level,
          ),
        ),
      );
    default:
      return null;
  }
}

Widget _fitBoard({required double width, required double height, required Widget board}) =>
    Padding(
      padding: const EdgeInsets.all(4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(width: width, height: height, child: board),
      ),
    );

Future<HubSetupField?> _loadCakeTable(CakeSkin skin) async {
  final bank = await loadCakeLevelBank();
  if (bank.levels.isEmpty) return null;
  return (
    lastLevel: null,
    board: (level) {
      const renderHeight = 340.0;
      final puzzle = bank.byLevel(level);
      return Padding(
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 590,
            height: renderHeight,
            child: CakeTable(
              key: ValueKey('cake-preview-${skin.name}-$level'),
              board: puzzle.freshBoard(),
              fieldHeight: renderHeight,
              skin: skin,
              selected: null,
              selectedType: null,
            ),
          ),
        ),
      );
    },
  );
}

Future<HubSetupField?> _loadTubes(TubeSkin skin) async {
  final assets = await loadTubeLevelBank();
  if (assets.bank.levels.isEmpty || assets.palette.isEmpty) return null;
  return (
    // Like the real game, later levels cycle through the authored bank tail.
    lastLevel: null,
    board: (level) {
      final puzzle = assets.bank.byLevel(level);
      // Vessels keep their minimum tap size in a real round. Render the whole
      // passive board at full size and fit it into the preview card.
      const renderHeight = 390.0;
      return Padding(
        padding: const EdgeInsets.all(6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 620,
            height: renderHeight,
            child: TubesField(
              key: ValueKey('tubes-preview-${skin.name}-$level'),
              field: puzzle.freshField(),
              fieldHeight: renderHeight,
              skin: skin,
              palette: assets.palette,
              hidden: puzzle.hidden,
              selected: null,
            ),
          ),
        ),
      );
    },
  );
}

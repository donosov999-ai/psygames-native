import 'package:flutter/material.dart';

import '../games/dots_connect/board.dart';
import '../games/dots_connect/level_bank.dart';
import '../games/dots_connect/model.dart';
import '../games/sort_tubes/board.dart';
import '../games/sort_tubes/level_bank.dart';
import '../games/submarines/screen.dart' show SubmarinesSetupField;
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
    default:
      return null;
  }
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

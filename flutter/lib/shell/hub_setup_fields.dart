import 'package:flutter/material.dart';

import '../games/dots_connect/board.dart';
import '../games/dots_connect/level_bank.dart';
import '../games/dots_connect/model.dart';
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
    default:
      return null;
  }
}

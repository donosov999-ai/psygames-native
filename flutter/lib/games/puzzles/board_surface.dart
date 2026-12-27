import 'package:flutter/material.dart';

import '../../shell/board_tile_style.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'frame.dart' show NumberedTileMode;

NumberedTileMode? puzzleNumberedTiles(String engineName) =>
    switch (engineName) {
      'Twiddle' => NumberedTileMode.twiddle,
      'Fifteen' => NumberedTileMode.fifteen,
      _ => null,
    };

Map<int, Color> puzzleSurfaceColours(BuildContext context, String engineName) {
  if (puzzleNumberedTiles(engineName) != null) {
    return {0: BoardTileStyle.of(context).colors.cellAlt};
  }
  if (!GamePlaySurface.usesCrystal(context)) return const {};
  return puzzleBoardSurface(
    engineName,
    GamePlaySurface.paperOf(context),
    Theme.of(context).brightness,
  );
}

Map<int, Color> gardensSurfaceColours(BuildContext context) {
  final roles = GameColors.of(context);
  // Rectangles' overlay uses separate slots for walls, grid and area labels.
  return {
    0: roles.cell,
    1: roles.cellAlt,
    2: roles.boardLineStrong,
    3: roles.onCell,
    4: roles.boardLine,
    5: roles.wrongInk,
    6: roles.inkPlaced,
    7: roles.wrongFill,
  };
}

/// Tatham palette roles for decorative board surfaces, checked per mode.
/// Ink, clues, gems and success/error colors keep the original value.
Map<int, Color> puzzleBoardSurface(
  String mode,
  Color paper,
  Brightness brightness,
) {
  final edgeInk = brightness == Brightness.dark
      ? GameColors.auroraDark.boardLine
      : GameColors.crystalBoard(
          GameColors.auroraLight,
          brightness,
        ).boardLineStrong;
  final ridge = Color.lerp(paper, edgeInk, .28)!;
  final tint = Color.lerp(paper, edgeInk, .09)!;
  final relief = Color.lerp(paper, edgeInk, .18)!;
  final puzzleInk = GameColors.auroraLight;
  final undecided = Color.lerp(paper, puzzleInk.boardLineStrong, .32)!;
  // Unknown cells and unrevealed tiles must still differ from both white and black.
  final unmarked = Color.lerp(
    GameColors.auroraDark.stimulusField,
    GameColors.auroraDark.link,
    .52,
  )!;
  return switch (mode) {
    'Pegs' || 'Signpost' || 'Magnets' || 'Pearl' => {0: paper, 2: ridge},
    'Inertia' => {0: paper, 3: ridge, 8: relief},
    'Sokoban' => {0: paper, 7: ridge, 10: ridge, 11: relief},
    'Twiddle' => {
      0: paper,
      3: Color.lerp(paper, Colors.white, .65)!,
      4: ridge,
      5: tint,
    },
    'Sixteen' || 'Fifteen' || 'Bridges' => {0: paper, 3: ridge},
    'Mines' => {0: paper, 1: tint, 21: ridge},
    'Pattern' => {
      0: paper, 1: paper, 2: puzzleInk.onCell, 3: puzzleInk.onCell,
      4: undecided,
      // Paper and undecided fill are both light even under night chrome.
      // Keep boundaries darker than either so an empty grid stays legible.
      5: Color.lerp(paper, puzzleInk.onCell, .70)!,
      6: puzzleInk.selected,
      7: puzzleInk.wrong, 8: puzzleInk.link,
    },
    'Mosaic' => {
      0: paper, 1: undecided, 2: ridge, 3: puzzleInk.onCell,
      4: paper, 6: puzzleInk.wrong, 7: puzzleInk.selected,
    },
    'Guess' => {0: paper, 5: Color.lerp(paper, edgeInk, .58)!},
    'Black Box' => {
      0: paper,
      1: unmarked,
      2: Color.lerp(unmarked, paper, .34)!,
      6: ridge,
      7: relief,
    },
    'Unruly' => _unrulySurface(paper, brightness),
    'Slide' => {0: paper, 2: ridge, 3: tint, 5: relief},
    'Flood' || 'Same Game' => {0: paper, 13: ridge},
    'Slant' => {0: paper, 7: paper},
    'Solo' => {0: paper, 1: tint},
    'Unequal' => {0: paper, 7: ridge},
    'Untangle' => {0: tint, 1: paper},
    'Train Tracks' => {
      0: paper, // empty cell
      1: relief, // cell with track
      2: tint, // lines around cells and at the perimeter
      5: unmarked, // user's steel-blue rail; printed track clues stay black
    },
    'Flip' => {0: paper, 1: GameColors.auroraDark.boardLine, 2: paper},
    'Tents' => {
      0: paper,
      2: Color.lerp(paper, GameColors.aurora(brightness).correct, .23)!,
    },
    'Rectangles' ||
    'Map' ||
    'Net' ||
    'Netslide' ||
    'Cube' ||
    'Range' ||
    'Palisade' ||
    'Light Up' ||
    'Dominosa' ||
    'Loopy' ||
    'Galaxies' ||
    'Towers' ||
    'Keen' ||
    'Singles' ||
    'Filling' ||
    'Undead' => {0: paper},
    _ => const {},
  };
}

Map<int, Color> _unrulySurface(Color paper, Brightness brightness) {
  final theme = GameColors.aurora(brightness);
  final board = GameColors.crystalBoard(theme, brightness);
  final day = GameColors.crystalBoard(GameColors.auroraLight, Brightness.light);
  final night = GameColors.crystalBoard(GameColors.auroraDark, Brightness.dark);
  final dark = brightness == Brightness.dark;
  // The rules still call the two marks white and black. Keep their polarity
  // in both themes; neutral cells get a separate, quiet crystal tint.
  final white = day.cell;
  final black = night.cell;
  final blank = dark
      ? Color.lerp(night.cellAlt, night.boardLine, .78)!
      : Color.lerp(day.cellAlt, day.boardLineStrong, .25)!;
  return {
    0: dark ? night.cellAlt : paper,
    1: dark
        ? Color.lerp(night.boardLine, theme.notesInk, .44)!
        : Color.lerp(board.boardLine, board.boardLineStrong, .5)!,
    2: blank,
    3: white,
    4: day.cellAlt,
    5: Color.lerp(white, day.boardLineStrong, .52)!,
    6: black,
    7: night.boardLine,
    8: Color.lerp(black, night.boardLineStrong, .46)!,
    9: theme.selected,
    10: theme.wrong,
  };
}

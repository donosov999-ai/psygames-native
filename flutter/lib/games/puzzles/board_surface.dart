import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';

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
      4: undecided, 5: ridge, 6: puzzleInk.selected,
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
    'Unruly' => {0: paper, 2: unmarked, 3: tint, 5: ridge},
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
    'Rectangles' ||
    'Map' ||
    'Net' ||
    'Netslide' ||
    'Cube' ||
    'Range' ||
    'Palisade' ||
    'Light Up' ||
    'Tents' ||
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

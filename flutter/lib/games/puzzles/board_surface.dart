import 'package:flutter/material.dart';

import '../../shell/board_tile_style.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import 'frame.dart';

bool isPuzzleLoop(String mode) => mode == 'Loopy' || mode == 'Pearl';

const _loopClueInk = 20;
const _loopVertexInk = 21;
const _pearlDarkInk = 22;
const _pearlRimInk = 23;
const _magnetConflictSign = 21;

PuzzleFrame puzzleStyledFrame(
  BuildContext context,
  String mode,
  PuzzleFrame frame,
) {
  if (!GamePlaySurface.usesCrystal(context)) return frame;
  if (mode == 'Magnets') return styleMagnetFrame(frame);
  if (mode == 'Dominosa') return styleDominosaFrame(frame);
  return isPuzzleLoop(mode) ? styleLoopFrame(mode, frame) : frame;
}

/// «Домино» рисует числа на сплошной бумаге, и где чья клетка, видно только после первой кости
/// (отчёт 3a9402ab, 01.01.2027: «плохо выделяются клетки»). Пустой клетке — тонкая рамка; координаты
/// и нажатия остаются движку.
PuzzleFrame styleDominosaFrame(PuzzleFrame frame) => PuzzleFrame([
  for (final op in frame.ops) ...[
    op,
    if (op case OpRect(:final x, :final y, :final w, :final h, colour: 0) when w == h && x > 0 && y > 0)
      OpPoly(-1, _cellGrid, [x, y, x + w, y, x + w, y + h, x, y + h]),
  ],
], frame.unknown);

const _cellGrid = 61;

/// Tatham uses slot 4 for both clue errors (on paper) and pole errors (on
/// saturated ink). Separate only the sign primitives so both stay legible.
PuzzleFrame styleMagnetFrame(PuzzleFrame frame) => PuzzleFrame([
  for (final op in frame.ops)
    switch (op) {
      OpRect(:final x, :final y, :final w, :final h, colour: 4) => OpRect(
        x,
        y,
        w,
        h,
        _magnetConflictSign,
      ),
      OpLine(
        :final x1,
        :final y1,
        :final x2,
        :final y2,
        :final width,
        colour: 4,
      ) =>
        OpLine(x1, y1, x2, y2, _magnetConflictSign, width),
      _ => op,
    },
], frame.unknown);

/// Paint-only adaptation. Coordinates, clue geometry and puzzle input stay
/// in Tatham; the line weight and the appearance of the markers are ours.
PuzzleFrame styleLoopFrame(String mode, PuzzleFrame frame) {
  if (!isPuzzleLoop(mode)) return frame;
  PuzzleOp? restyle(PuzzleOp op) {
    if (mode == 'Loopy') {
      return switch (op) {
        OpLine(
          :final x1,
          :final y1,
          :final x2,
          :final y2,
          :final colour,
          :final width,
        ) =>
          OpLine(x1, y1, x2, y2, colour, switch (colour) {
            2 || 6 => 1,
            _ => (width ?? 1) * .79,
          }),
        OpCircle(:final cx, :final cy, :final r, fill: 1, outline: 1) =>
          OpCircle(
            cx,
            cy,
            (r * .45).round().clamp(0, r),
            _loopVertexInk,
            _loopVertexInk,
          ),
        OpText(
          :final x,
          :final y,
          :final size,
          :final align,
          colour: 1 || 5,
          :final text,
        ) =>
          OpText(x, y, size, align, _loopClueInk, text),
        _ => op,
      };
    }
    if (op
        case OpCircle(:final cx, :final cy, :final r, :final fill, outline: 3)
        when fill == 3 || fill == 4) {
      return OpCircle(
        cx,
        cy,
        (r * .84).round(),
        fill == 3 ? _pearlDarkInk : 4,
        _pearlRimInk,
      );
    }
    if (op case OpRect(:final x, :final y, :final w, :final h, :final colour)
        when const {3, 5, 7, 8, 9}.contains(colour) && w > 1 && h > 1) {
      final cx = x + w ~/ 2, cy = y + h ~/ 2;
      final weight = (w < h ? w : h) * .49;
      // The painter's rounded ends already meet at the center of each cell.
      if (w == h) return null;
      if (w > h) return OpLine(x, cy, x + w - 1, cy, colour, weight);
      return OpLine(cx, y, cx, y + h - 1, colour, weight);
    }
    return op;
  }

  return PuzzleFrame(
    frame.ops.map(restyle).whereType<PuzzleOp>().toList(growable: false),
    frame.unknown,
  );
}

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
/// Other modes keep their native ink, clues, gems and feedback colors.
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
  final loopTheme = GameColors.aurora(brightness);
  final loopBoard = GameColors.crystalBoard(loopTheme, brightness);
  return switch (mode) {
    'Pegs' || 'Signpost' => {0: paper, 2: ridge},
    // Native magnets.c palette: background, empty, clue/error, cursor,
    // crossed-out clue, neutral, minus, plus, and exclusion note.
    'Magnets' => {
      0: paper,
      2: ridge,
      3: puzzleInk.onCell,
      4: puzzleInk.wrongInk,
      5: paper,
      6: puzzleInk.notesInk,
      7: MagnetPolePalette.neutral,
      8: MagnetPolePalette.negative,
      9: MagnetPolePalette.positive,
      10: MagnetPolePalette.exclusionInk,
      _magnetConflictSign: MagnetPolePalette.conflictSignInk,
    },
    'Loopy' => {
      0: loopBoard.cell,
      1: loopTheme.inkPlaced,
      2: loopBoard.boardLine,
      3: loopTheme.correct,
      4: loopTheme.wrongInk,
      5: loopTheme.onCell,
      6: Color.lerp(loopBoard.cell, loopBoard.boardLine, .48)!,
      _loopClueInk: loopTheme.onCell,
      _loopVertexInk: Color.lerp(loopBoard.boardLine, loopTheme.onCell, .52)!,
    },
    'Pearl' => {
      0: loopBoard.cell,
      1: loopBoard.cellAlt,
      2: loopBoard.cellAlt,
      3: loopTheme.inkPlaced,
      4: Colors.white,
      5: loopTheme.wrongInk,
      6: loopBoard.boardLine,
      7: loopTheme.correct,
      8: loopTheme.inkPlaced,
      9: loopBoard.boardLine,
      _pearlDarkInk: GameColors.auroraDark.stimulusField,
      _pearlRimInk: brightness == Brightness.dark
          ? loopTheme.onCell
          : GameColors.auroraDark.stimulusField,
    },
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
      0: paper,
      1: undecided,
      2: ridge,
      3: puzzleInk.onCell,
      4: paper,
      6: puzzleInk.wrong,
      7: puzzleInk.selected,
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
    'Dominosa' => {0: paper, _cellGrid: Color.lerp(paper, edgeInk, .42)!},
    'Rectangles' ||
    'Map' ||
    'Net' ||
    'Netslide' ||
    'Cube' ||
    'Range' ||
    'Palisade' ||
    'Light Up' ||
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

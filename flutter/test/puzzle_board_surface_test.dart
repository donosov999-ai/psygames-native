import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/board_surface.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/shell/game_colors.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every Tatham mode opts into a themed board surface', () async {
    await PuzzleModes.load();
    expect(PuzzleModes.all, hasLength(42));
    for (final mode in PuzzleModes.all.keys) {
      for (final brightness in Brightness.values) {
        final colours = puzzleBoardSurface(mode, Colors.white, brightness);
        expect(colours[0], isNotNull, reason: mode);
      }
    }
  });

  test('Rail clues and laid tracks stay distinct on both cell backgrounds', () {
    for (final brightness in Brightness.values) {
      final colours = puzzleBoardSurface(
        'Train Tracks',
        Colors.white,
        brightness,
      );
      expect(colours.keys, unorderedEquals([0, 1, 2, 5]));
      expect(colours[0], isNot(colours[1]));
      expect(contrast(colours[5]!, colours[0]!), greaterThan(3));
      expect(contrast(colours[5]!, colours[1]!), greaterThan(3));
      expect(contrast(colours[5]!, Colors.black), greaterThan(3));
    }
  });

  test('Both loops share visible route, grid and error colors', () {
    for (final brightness in Brightness.values) {
      final loopy = puzzleBoardSurface('Loopy', Colors.white, brightness);
      final pearl = puzzleBoardSurface('Pearl', Colors.white, brightness);
      expect(loopy[0], pearl[0]);
      expect(loopy[1], pearl[3]);
      expect(loopy[2], pearl[6]);
      expect(loopy[4], pearl[5]);
      expect(contrast(loopy[1]!, loopy[0]!), greaterThan(4.5));
      expect(contrast(loopy[4]!, loopy[0]!), greaterThan(4.5));
      expect(contrast(loopy[2]!, loopy[0]!), greaterThan(1.6));
    }
  });

  test(
    'Loop styles keep hit geometry but reduce the weight of unused edges',
    () {
      const frame = PuzzleFrame([
        OpLine(1, 2, 45, 2, 2, 7),
        OpLine(1, 2, 1, 45, 1, 7),
      ], []);
      final lines = styleLoopFrame('Loopy', frame).ops.cast<OpLine>();
      expect(lines.first.width, 1);
      expect(lines.last.width, greaterThan(5));
      expect(
        (lines.first.x1, lines.first.y1, lines.first.x2, lines.first.y2),
        (1, 2, 45, 2),
      );
      expect(styleLoopFrame('Bridges', frame), same(frame));
    },
  );

  test('Pearl rounds a route without moving the clue', () {
    const frame = PuzzleFrame([
      OpRect(4, 10, 42, 11, 3),
      OpRect(4, 10, 11, 11, 3),
      OpCircle(9, 15, 8, 4, 3),
    ], []);
    final styled = styleLoopFrame('Pearl', frame);
    expect(styled.ops, hasLength(2));
    final segment = styled.ops.first as OpLine;
    expect((segment.x1, segment.y1, segment.x2, segment.y2), (4, 15, 45, 15));
    expect(segment.width, lessThan(6));
    final clue = styled.ops.last as OpCircle;
    expect((clue.cx, clue.cy, clue.fill), (9, 15, 4));
  });

  test(
    'Mosaic and Nonogram keep blank, filled and unmarked cells distinct',
    () {
      for (final brightness in Brightness.values) {
        for (final (mode, blankId, filledId, unmarkedId) in [
          ('Mosaic', 4, 3, 1),
          ('Pattern', 1, 2, 4),
        ]) {
          final colors = puzzleBoardSurface(mode, Colors.white, brightness);
          expect(
            contrast(colors[blankId]!, colors[unmarkedId]!),
            greaterThan(1.4),
          );
          expect(
            contrast(colors[unmarkedId]!, colors[filledId]!),
            greaterThan(4.5),
          );
        }
      }
    },
  );

  test(
    'Nonogram grid has 3:1 contrast on blank and unmarked cells in both themes',
    () {
      for (final brightness in Brightness.values) {
        final paper = brightness == Brightness.dark
            ? Color.lerp(Colors.white, GameColors.auroraDark.link, .13)!
            : GameColors.crystalBoard(GameColors.auroraLight, brightness).cell;
        final colors = puzzleBoardSurface('Pattern', paper, brightness);
        expect(contrast(colors[5]!, colors[1]!), greaterThanOrEqualTo(3));
        expect(contrast(colors[5]!, colors[4]!), greaterThanOrEqualTo(3));
      }
    },
  );

  test(
    'Unruly keeps white, black, blank and clue borders distinct in both themes',
    () {
      for (final brightness in Brightness.values) {
        final colours = puzzleBoardSurface(
          'Unruly',
          brightness == Brightness.light ? Colors.white : Colors.black,
          brightness,
        );
        final blank = colours[2]!;
        final white = colours[3]!;
        final black = colours[6]!;
        expect(white.computeLuminance(), greaterThan(blank.computeLuminance()));
        expect(blank.computeLuminance(), greaterThan(black.computeLuminance()));
        expect(contrast(white, blank), greaterThan(1.5));
        expect(contrast(blank, black), greaterThan(1.5));
        expect(contrast(white, colours[5]!), greaterThan(2));
        expect(contrast(black, colours[8]!), greaterThan(2));
        expect(colours[9], isNot(colours[10]));
      }
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuboid_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/games/spatial_prime_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_snakes/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../spatial_snake_modes_test.dart' show solveSnake, tapCuboidSquare;
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_SNAKES_CAPTURE_DIR');

void main() {
  testWidgets('snake routes show the actual colored path in both themes', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    for (final theme in Brightness.values) {
      final light = theme == Brightness.light;
      final suffix = light ? '' : '-dark';
      for (final (route, name, puzzle) in [
        (
          hiddenSnakeRoute,
          'hidden',
          SnakePuzzle(SnakeMode.hidden, hiddenSnakeBoards.first),
        ),
        (
          stripedSnakeRoute,
          'striped',
          SnakePuzzle(SnakeMode.striped, stripedSnakeBoards.first),
        ),
        (
          countedLoopRoute,
          'counted',
          SnakePuzzle(SnakeMode.loop, countedLoopBoards.first),
        ),
      ]) {
        await shots.open(route, theme);
        if (light) await shots.save('$name-start');
        expect(find.text(L.t('check')), findsNothing);
        final path = solveSnake(puzzle)!;
        final previewLength = path.length > 5 ? 5 : path.length - 1;
        for (final cell
            in path.take(previewLength).skip(puzzle.closed ? 0 : 1)) {
          await shots.tap('spatial-snake-$cell');
        }
        await shots.save('$name-path$suffix');
        if (light && !puzzle.closed) {
          for (final cell in path.skip(previewLength)) {
            await shots.tap('spatial-snake-$cell');
          }
          await shots.save('$name-win');
        }
      }
      await shots.open(sectionSnakeRoute, theme);
      for (final cell in [0, 1, 2, 3, 8, 9, 14]) {
        await shots.tap('loop-editor-cell-$cell');
        if (light && cell == 0) await shots.save('section-start');
      }
      await shots.save('section-path$suffix');

      await shots.open(primeSnakesRoute, theme);
      if (light) await shots.save('prime-start');
      expect(find.text(L.t('check')), findsNothing);
      for (final (prime, cells) in [
        (5, [0, 1, 2, 3, 5]),
        (2, [6, 7]),
        (3, [4, 8]),
      ]) {
        await shots.tap('prime-snakes-length-$prime');
        for (final cell in cells) {
          await shots.tap('spatial-prime-snake-$cell');
        }
      }
      await shots.save('prime-path$suffix');

      final state = await shots.open(cuboidSnakesRoute, theme);
      if (light) await shots.save('cuboid-start');
      expect(find.text(L.t('check')), findsNothing);
      for (final square in [27, 26, 15, 8, 9, 1, 20, 21]) {
        await tapCuboidSquare(t, cuboidSnakeBoards.first, square);
      }
      await shots.save('cuboid-path$suffix');
      if (light) {
        await tapCuboidSquare(t, cuboidSnakeBoards.first, 17);
        expect(state.get('psygames_${cuboidSnakesKey}_level___shared__'), '2');
        await shots.save('cuboid-win');
      }
    }
  }, skip: _out.isEmpty);
}

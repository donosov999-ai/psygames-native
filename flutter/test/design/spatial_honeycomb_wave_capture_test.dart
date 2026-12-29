import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/hex_routes.dart';
import 'package:psygames_flutter/games/spatial_hex_loops/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/hex_arrows.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_HONEYCOMB_CAPTURE_DIR');

void main() {
  testWidgets('five honeycomb boards show learned actions in both themes', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    for (final theme in Brightness.values) {
      final light = theme == Brightness.light;
      final suffix = light ? '' : '-dark';
      for (final (name, route, key, lines) in [
        (
          'loops',
          honeycombLoopsRoute,
          honeycombLoopsKey,
          [5, 6, 37, 39, 12, 45, 14, 46, 20, 21, 30, 31],
        ),
        (
          'marked',
          markedHexLoopRoute,
          markedHexLoopKey,
          [9, 13], // The other four cells are fixed number tiles.
        ),
      ]) {
        final state = await shots.open(route, theme);
        if (light) await shots.save('$name-start');
        expect(find.text(L.t('check')), findsNothing);
        final previewLength = lines.length > 7 ? 7 : lines.length - 1;
        for (final cell in lines.take(previewLength)) {
          await shots.tap('hex-loop-$cell');
        }
        await shots.save('$name-work$suffix');
        if (light) {
          for (final cell in lines.skip(previewLength)) {
            await shots.tap('hex-loop-$cell');
          }
          expect(state.get('psygames_${key}_level___shared__'), '2');
          await shots.save('$name-win');
        }
      }
      await shots.open(hexCycleRoute, theme);
      if (light) await shots.save('cycle-start');
      await shots.tap('hex-route-0');
      await shots.tap('hex-route-1');
      await shots.save('cycle-work$suffix');
      if (light) {
        await shots.tap('hex-route-7');
        await shots.save('cycle-win');
      }
      await shots.open(hexRallyRoute, theme);
      if (light) await shots.save('rally-start');
      await shots.tap('hex-route-3');
      await shots.save('rally-work$suffix');
      if (light) {
        await shots.tap('hex-route-11');
        await shots.save('rally-win');
      }
      final arrows = await shots.open(hexArrowsRoute, theme);
      if (light) await shots.save('arrows-start');
      const pivot = 4;
      await shots.tap('hex-arrows-$pivot');
      expect(
        arrows.get('psygames_${hexArrowsLevelKey}_level___shared__'),
        isNull,
      );
      await shots.save('arrows-work$suffix');
      if (light) {
        final board = hexArrowBoards.first;
        final turn = [1, 2, 3, 4, 5].firstWhere(
          (n) =>
              hexArrowsAligned(rotateHexArrows(board, board.start, pivot, n)!),
        );
        await shots.tap('hex-arrows-turn-$turn');
        expect(
          arrows.get('psygames_${hexArrowsLevelKey}_level___shared__'),
          '2',
        );
        await shots.save('arrows-win');
      }
    }
  }, skip: _out.isEmpty);
}

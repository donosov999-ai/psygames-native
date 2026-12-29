import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/cardinal_routes.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/games/spatial_unique_route/screen.dart';
import 'package:psygames_flutter/games/spatial_winds/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_CARDINAL_CAPTURE_DIR');

void main() {
  testWidgets('five route boards show moves and automatic wins', (t) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    for (final brightness in Brightness.values) {
      final light = brightness == Brightness.light;
      final suffix = light ? '' : '-dark';
      for (final (name, route, cells) in [
        ('stones', stoneRoute, [1, 2, 5, 8]),
        ('maze', columnMazeRoute, [3, 6, 7, 4, 5, 2]),
      ]) {
        await shots.open(route, brightness);
        if (light) await shots.save('$name-start');
        for (final cell in cells.take(cells.length - 1)) {
          await shots.tap('cardinal-route-$cell');
        }
        await shots.save('$name-work$suffix');
        if (light) {
          await shots.tap('cardinal-route-${cells.last}');
          await shots.save('$name-win');
        }
      }

      await shots.open(fourWindsRoute, brightness);
      if (light) await shots.save('winds-start');
      for (final cell in [1, 0, 2, 7, 6, 3, 8]) {
        await shots.tap('spatial-wind-$cell');
      }
      await shots.save('winds-work$suffix');
      if (light) {
        await shots.tap('spatial-wind-5');
        await shots.save('winds-win');
      }

      await shots.open(arrowLoopRoute, brightness);
      if (light) await shots.save('arrows-start');
      expect(find.text(L.t('check')), findsNothing);
      for (final cell in [0, 3, 4, 5, 2, 1]) {
        await shots.tap('spatial-arrow-loop-$cell');
      }
      await shots.tap('arrow-loop-digit-mode');
      for (final (cell, digit) in const [1, 0, 2, 2, 0].indexed) {
        await shots.tap('spatial-arrow-loop-$cell');
        await shots.tap('arrow-loop-digit-$digit');
      }
      await shots.tap('spatial-arrow-loop-5');
      await shots.save('arrows-work$suffix');
      if (light) {
        await shots.tap('arrow-loop-digit-1');
        await shots.save('arrows-win');
      }

      await shots.open(uniqueRoute, brightness);
      if (light) await shots.save('unique-start');
      await shots.tap('unique-route-cell-0');
      await shots.tap('unique-route-cell-3');
      await shots.save('unique-work$suffix');
      if (light) {
        await shots.tap('unique-route-tool-end');
        await shots.tap('unique-route-cell-1');
        await shots.save('unique-win');
      }
    }
  }, skip: _out.isEmpty);
}

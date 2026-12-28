import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_ARROW_CAPTURE_DIR');

void main() {
  testWidgets('089 shows the route, the active ray and automatic finish', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    for (final theme in Brightness.values) {
      final suffix = theme == Brightness.dark ? '-dark' : '';
      await shots.open(arrowLoopRoute, theme);
      expect(find.text(L.t('check')), findsNothing);
      if (theme == Brightness.light) await shots.save('start');
      for (final cell in [0, 3, 4, 5]) {
        await shots.tap('spatial-arrow-loop-$cell');
      }
      await shots.save('path$suffix');
      for (final cell in [2, 1]) {
        await shots.tap('spatial-arrow-loop-$cell');
      }
      await shots.tap('arrow-loop-digit-mode');
      for (final (cell, digit) in [1, 0, 2, 2, 0].indexed) {
        await shots.tap('spatial-arrow-loop-$cell');
        await shots.tap('arrow-loop-digit-$digit');
      }
      await shots.tap('spatial-arrow-loop-2');
      expect(find.byKey(const ValueKey('arrow-loop-ray-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('arrow-loop-ray-1')), findsOneWidget);
      await shots.save('digits$suffix');
      if (theme == Brightness.light) {
        await shots.tap('spatial-arrow-loop-5');
        await shots.tap('arrow-loop-digit-1');
        await shots.save('win');
      }
    }
  }, skip: _out.isEmpty);
}

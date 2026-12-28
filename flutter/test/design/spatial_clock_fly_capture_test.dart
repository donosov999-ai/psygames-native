import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_clock/screen.dart';
import 'package:psygames_flutter/games/spatial_polyhedron/screen.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_CLOCK_FLY_CAPTURE_DIR');

void main() {
  testWidgets('clock and unfolded fly: comparable first levels and real wins', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    final board = flyBoards.first;
    const tick = .1 * math.pi / 180;
    final delta =
        flyAcross(board, board.criticalAngle - tick).distance >
            flyAcross(board, board.criticalAngle + tick).distance
        ? -.1
        : .1;
    for (final theme in Brightness.values) {
      final light = theme == Brightness.light;
      final suffix = light ? '' : '-dark';
      final clock = await shots.open(clockSectorsRoute, theme);
      await shots.tap('spatial-clock-step-1');
      await shots.save('clock-after$suffix');
      if (light) {
        final window = clockWindows.first;
        final best = [
          for (var time = window.start; time <= window.end; time++) time,
        ].firstWhere((time) => clockSectorsSolved(window, time));
        for (var time = window.start + 1; time < best; time++) {
          await shots.tap('spatial-clock-step-1');
        }
        expect(
          clock.get('psygames_${clockSectorsLevelKey}_level___shared__'),
          '2',
        );
        await shots.save('clock-win');
      }
      final fly = await shots.open(polyhedronFlyRoute, theme);
      await shots.tap('spatial-fly-limit');
      if (light) await shots.save('fly-vertex');
      await shots.tap('spatial-fly-angle-$delta');
      await shots.save('fly-after$suffix');
      if (light) {
        await shots.tap('spatial-fly-length-2');
        await shots.save('fly-one-answer');
        await shots.tap('spatial-fly-attained-false');
        expect(fly.get('psygames_${polyhedronFlyKey}_level___shared__'), '2');
        await shots.save('fly-win');
      }
    }
  }, skip: _out.isEmpty);
}

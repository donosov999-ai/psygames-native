import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/dots_connect/level_bank.dart';

import '../path_fill_test.dart' show drag;
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_DOTS_SNAKES_CAPTURE_DIR');

void main() {
  testWidgets('capture the three existing dots modes next to the snakes', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    for (final (mode, name) in const [
      (DotsMode.blockFill, 'dots-one'),
      (DotsMode.multiFill, 'dots-many'),
      (DotsMode.classic, 'dots-pairs'),
    ]) {
      await shots.open(mode.route, Brightness.light);
      final board = find.byType(DotsBoard).hitTestable();
      final game = t.widget<DotsBoard>(board).game;
      final paths = game.level.solution.values;
      final path = paths.first;
      await drag(
        t,
        board,
        mode == DotsMode.blockFill ? path.take(path.length - 1).toList() : path,
      );
      expect(game.paths, hasLength(1));
      expect(game.isWon, isFalse);
      await shots.save(name);
    }
  }, skip: _out.isEmpty);
}

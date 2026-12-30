import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sdmt/model.dart';
import 'package:psygames_flutter/games/sdmt/screen.dart';
import 'package:psygames_flutter/games/submarines/screen.dart';
import 'package:psygames_flutter/games/tower_london/board.dart';
import 'package:psygames_flutter/games/tower_london/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';

import '../support/spatial_frame_capture.dart';

/// Кадры «образец не мельче 32». Пишет файлы только с TASK_SIZE_DIR.
const _out = String.fromEnvironment('TASK_SIZE_DIR');

void main() {
  for (final (size, brightness) in const [
    (Size(402, 874), Brightness.light),
    (Size(312, 730), Brightness.dark),
  ]) {
    final name = size.width.toInt();
    for (final level in const [1, 40]) {
      testWidgets('$name · $level', (t) async {
        final shots = SpatialFrameCapture(t, _out);
        await shots.prepare();
        t.view.physicalSize = size;
        Future<void> done(String game) async {
          await shots.save('$game-$name-$level');
          LevelLadder.newScreen();
        }

        LevelLadder.newScreen();
        await shots.open('/games/submarines', brightness,
            create: (s) => SubmarinesScreen(state: s, seed: 5),
            initialPrefs: {'psygames_submarines_level_nzt48': '$level'});
        await done('sea');
        await t.runAsync(() => rootBundle.loadString('assets/levels/tower_london.json'));
        await shots.open('/games/tower-london', brightness, autoStart: false,
            create: (s) => TickerMode(enabled: false, child: TowerLondonScreen(state: s)), initialPrefs: {
          'psygames_tower_london_level_nzt48': '$level',
        });
        await t.runAsync(() async {
          for (var i = 0; i < 40 && find.byType(TolBoard).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            await t.pump(const Duration(milliseconds: 50));
          }
        });
        await done('tower');
        final release = holdGame();
        await shots.open('/games/sdmt', brightness,
            create: (s) => SdmtScreen(state: s, rnd: createRng('кадр'), seconds: 60),
            initialPrefs: {'psygames_sdmt_level_nzt48': '$level'});
        await done('sdmt');
        release();
        await t.pumpWidget(const SizedBox.shrink());
      }, skip: _out.isEmpty);
    }
  }
}

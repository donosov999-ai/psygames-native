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

import 'support/spatial_frame_capture.dart';

/// Образец, с которым сверяются всю партию, не мельче 32×32 (решение Дениса
/// 30.12.2026, правило 23 в GAME_STANDARDS.md). Экраны 402 и 312, простой и плотный уровень.
void main() {
  for (final size in const [Size(402, 874), Size(312, 730)]) {
    for (final level in const [1, 40]) {
      final at = '${size.width.toInt()} · уровень $level';

      Future<SpatialFrameCapture> screen(WidgetTester t) async {
        final shots = SpatialFrameCapture(t, '');
        await shots.prepare();
        t.view.physicalSize = size;
        LevelLadder.newScreen();
        return shots;
      }

      testWidgets('«Морской бой»: корабли под полем · $at', (t) async {
        final shots = await screen(t);
        await shots.open('/games/submarines', Brightness.dark,
            create: (s) => SubmarinesScreen(state: s, seed: 5),
            initialPrefs: {'psygames_submarines_level_nzt48': '$level'});
        final fleet = find.byKey(const ValueKey('sub-fleet'));
        final ships = find.descendant(of: fleet, matching: find.byType(CustomPaint));
        expect(ships, findsNWidgets(level == 1 ? 2 : 5));
        final board = t.getRect(find.byKey(const ValueKey('sub-board')));
        for (final ship in ships.evaluate()) {
          final box = t.getRect(find.byWidget(ship.widget));
          expect(box.shortestSide, greaterThan(31.99));
          expect(t.getRect(fleet).inflate(.01).contains(box.topLeft), isTrue);
          expect(box.bottom, lessThan(t.getRect(fleet).bottom + .01));
        }
        final field = t.getRect(find.byType(SubmarinesScreen));
        expect(board.width, greaterThan(field.width - 40), reason: 'поле не ужалось');
        expect(t.takeException(), isNull);
      });

      testWidgets('SDMT: ключ «символ → цифра» · $at', (t) async {
        final shots = await screen(t);
        final release = holdGame();
        await shots.open('/games/sdmt', Brightness.dark,
            create: (s) => SdmtScreen(state: s, rnd: createRng('ключ'), seconds: 60),
            initialPrefs: {'psygames_sdmt_level_nzt48': '$level'});
        for (var i = 0; i < levelParams(level).symbolCount; i++) {
          final icon = find.descendant(of: find.byKey(Key('легенда$i')), matching: find.byType(Icon));
          expect(t.getRect(icon).shortestSide, greaterThan(31.99), reason: 'значок $i');
        }
        expect(t.getRect(find.byKey(const Key('легенда'))).bottom,
            lessThan(t.getRect(find.byKey(const Key('стимул'))).top));
        release();
        await t.pumpWidget(const SizedBox.shrink());
      });

      testWidgets('«Башня Лондона»: шары образца · $at', (t) async {
        final shots = await screen(t);
        await t.runAsync(() => rootBundle.loadString('assets/levels/tower_london.json'));
        await shots.open('/games/tower-london', Brightness.dark,
            autoStart: false,
            create: (s) => TickerMode(enabled: false, child: TowerLondonScreen(state: s)),
            initialPrefs: {'psygames_tower_london_level_nzt48': '$level'});
        await t.runAsync(() async {
          for (var i = 0; i < 60 && find.byType(TolBoard).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            await t.pump(const Duration(milliseconds: 50));
          }
        });
        Finder balls(String prefix) => find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('$prefix-ball-'));
        final goal = t.getRect(balls('goal').first).width;
        expect(goal, greaterThan(31.99));
        expect(t.getRect(balls('peg').first).width, greaterThan(goal));
        final field = t.getRect(find.byType(TolBoard));
        final work = t.getRect(find.byKey(const ValueKey('tol-work-panel')));
        expect((work.center.dy - field.center.dy).abs(), lessThan(level == 1 ? 41 : 60));
        expect(t.takeException(), isNull);
      });
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_pinball/screen.dart';
import 'package:psygames_flutter/games/spatial_vanes/screen.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_AIR_PINBALL_CAPTURE_DIR');

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? Brightness.dark : Brightness.light;
    final suffix = dark ? 'dark' : 'light';

    testWidgets('025 live fan directions and automatic victory · $suffix', (
      t,
    ) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      if (dark) t.view.physicalSize = const Size(312, 690);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = effects);
      final state = await shots.open(weatherVanesRoute, theme);
      final store = SharedLevelStore(state);
      final field = find.byType(WeatherVanesField);
      final board = vaneBoards.first;
      final fans = vaneFans(board);
      const solution = [3, 3, 4, 6, 7, 6, 1, 7, 7, 3, 2, 2];
      final alternate = fanDirections(
        board,
        fans.first,
      ).firstWhere((d) => d != solution.first);
      expect(find.byKey(const Key('spatial-fan-check')), findsNothing);
      expect(_hud(t).items.first.value, '1/10');
      expect(find.byKey(const Key('spatial-vane-reading-0')), findsOneWidget);
      final start = [...t.widget<WeatherVanesField>(field).directions];
      if (_out.isNotEmpty) await shots.save('vanes-start-$suffix');
      await shots.tap('spatial-fan-0');
      expect(t.widget<WeatherVanesField>(field).focusFan, 0);
      expect(
        t.widget<WeatherVanesField>(field).directions.first,
        isNot(start.first),
      );
      expect(t.widget<WeatherVanesField>(field).actual, isNot(board.clues));
      expect(await store.readStars(weatherVanesKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('vanes-wind-$suffix');
      await shots.tap('spatial-vane-undo');
      expect(t.widget<WeatherVanesField>(field).directions, start);
      Future<void> rotateTo(int i, int direction) async {
        for (var tap = 0; tap <= windVectors.length; tap++) {
          if (t.widget<WeatherVanesField>(field).directions[i] == direction) {
            return;
          }
          await shots.tap('spatial-fan-$i');
        }
        fail('Fan $i cannot reach $direction');
      }

      await rotateTo(0, alternate);
      for (var i = 1; i < fans.length; i++) {
        await rotateTo(i, solution[i]);
      }
      expect(t.widget<WeatherVanesField>(field).actual, isNot(board.clues));
      expect(await store.readStars(weatherVanesKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('vanes-near-$suffix');
      await rotateTo(0, solution.first);
      expect(await store.readStars(weatherVanesKey), {1: 3});
      expect(await store.readInt('$weatherVanesKey.level'), 2);
    });

    testWidgets(
      '020 animated shot is a game action; only the maximum scores · $suffix',
      (t) async {
        final shots = SpatialFrameCapture(t, _out);
        await shots.prepare();
        if (dark) t.view.physicalSize = const Size(312, 690);
        final effects = LevelResult.effects;
        LevelResult.effects = false;
        addTearDown(() => LevelResult.effects = effects);
        final state = await shots.open(pinballRoute, theme);
        final store = SharedLevelStore(state);
        final field = find.byType(PinballField);
        final launch = find.byKey(const Key('pinball-shoot'));
        expect((t.widget(launch) as FilledButton).onPressed, isNull);
        expect(_hud(t).items.first.value, '1/10');
        if (_out.isNotEmpty) await shots.save('pinball-start-$suffix');
        for (final cell in [2, 5, 7]) {
          await shots.tap('pinball-mirror-$cell');
          await shots.tap('pinball-mirror-$cell');
        }
        await shots.tap('pinball-start-2');
        expect(t.widget<PinballField>(field).column, 2);
        expect(
          await store.readStars(pinballLevelKey),
          isEmpty,
          reason: 'solved layout alone must not start the ball',
        );
        await shots.tap('pinball-undo');
        expect(t.widget<PinballField>(field).column, 0);
        await shots.tap('pinball-shoot');
        final run = t.widget<PinballField>(field).run!;
        expect(run.score, isNot(pinballBoards.first.target));
        expect(run.path, isNotEmpty);
        expect(await store.readStars(pinballLevelKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('pinball-shot-$suffix');
        await shots.tap('pinball-start-2');
        expect(t.widget<PinballField>(field).run, isNull);
        await t.ensureVisible(launch);
        await t.tap(launch.hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 210));
        expect(
          t.widget<PinballField>(field).motion?.value,
          inExclusiveRange(0, 1),
        );
        expect((t.widget(launch) as FilledButton).onPressed, isNull);
        expect(await store.readStars(pinballLevelKey), isEmpty);
        if (_out.isNotEmpty) {
          await shots.save('pinball-flight-$suffix', settleArt: false);
        }

        await shots.tap('game-pause');
        await t.pump(const Duration(seconds: 4));
        expect(
          await store.readStars(pinballLevelKey),
          isEmpty,
          reason: 'a paused board must not settle a running shot',
        );
        await shots.tap('pause-resume');
        expect(await store.readStars(pinballLevelKey), {1: 3});
        expect(await store.readInt('$pinballLevelKey.level'), 2);
      },
    );
  }
}

GameHud _hud(WidgetTester t) => t.widget(find.byType(GameHud));

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/dice_route.dart';
import 'package:psygames_flutter/games/navigator/jump_sums.dart';
import 'package:psygames_flutter/games/spatial_lab/tile_variants.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../spatial_tile_variants_test.dart' show tileSolution;
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_JUMP_DICE_CAPTURE_DIR');

HudItem _item(WidgetTester t, String key) => t
    .widgetList<GameHud>(find.byType(GameHud))
    .expand((hud) => hud.items)
    .singleWhere((i) => i.key == ValueKey(key));

void main() {
  setUp(() {
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = effects);
  });
  for (final (brightness, suffix) in [
    (Brightness.light, 'light'),
    (Brightness.dark, 'dark-312'),
  ]) {
    Future<SpatialFrameCapture> ready(WidgetTester t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      if (brightness == Brightness.dark) {
        t.view.physicalSize = const Size(312, 690);
      }
      return shots;
    }

    testWidgets('138 only lights a path from fixed A · $suffix', (t) async {
      final shots = await ready(t);
      if (brightness == Brightness.light && _out.isNotEmpty) {
        await shots.open(slidePipeRoute, brightness);
        await shots.save('pipe-level1-light');
      }
      const level = 10;
      final state = await shots.open(
        slidePipeRoute,
        brightness,
        initialPrefs: {
          'psygames_${slidePipeLevelKey}_level___shared__': '$level',
        },
      );
      final store = SharedLevelStore(state);
      final board = slidePipeBoards[level - 1];
      TileVariantField field() =>
          t.widget(find.byKey(const Key('slide-pipe-field')));
      Future<void> pick(int n) => shots.tap('tile-variant-$n');
      final initialWet = connectedSlidePipe(board, board.initial);
      expect(_item(t, 'spatial-hud-level').value, '10/10');
      expect(_item(t, 'slide-pipe-wet').value, '${initialWet.length}/11');
      await pick(0); // A never moves.
      expect(field().tiles, board.initial);
      await pick(1); // Non-neighbor of the gap.
      expect(field().rejected, 1);
      expect(field().tiles, board.initial);
      expect(await store.readStars(slidePipeLevelKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('pipe-blocked-$suffix');
      final solution = tileSolution(TileVariant.pipe, board)!;
      final (a, b) = solution.first;
      await pick(board.initial[a] == -1 ? b : a);
      expect(field().tiles, tileSwap(board.initial, a, b));
      expect(field().rejected, isNull);
      await shots.tap('slide-pipe-undo');
      expect(field().tiles, board.initial);
      for (final (i, (from, to)) in solution.indexed) {
        final tiles = field().tiles;
        await pick(tiles[from] == -1 ? to : from);
        expect(field().tiles.first, board.initial.first);
        final connected = connectedSlidePipe(board, field().tiles);
        expect(_item(t, 'slide-pipe-wet').value, '${connected.length}/11');
        if (i < solution.length - 1) {
          expect(connected.length, lessThan(11));
          expect(await store.readStars(slidePipeLevelKey), isEmpty);
        }
        if (i == solution.length - 2 && _out.isNotEmpty) {
          await shots.save('pipe-running-$suffix');
        }
      }
      expect(await store.readStars(slidePipeLevelKey), {10: 3});
    });

    testWidgets('090 only scores landings, undo and exact win · $suffix', (
      t,
    ) async {
      final shots = await ready(t);
      final state = await shots.open(jumpSumsRoute, brightness);
      final store = SharedLevelStore(state);
      Future<void> play(int n) => shots.tap('jump-sums-$n');
      JumpSumsField field() => t.widget(find.byType(JumpSumsField));
      expect(_item(t, 'spatial-hud-level').value, '1/20');
      expect(_item(t, 'jump-sums-score').value, '0/21');
      for (final n in [0, 1]) {
        await play(n);
      }
      expect(field().destinations, {7});
      await play(4); // Between takeoff and the legal landing; no score.
      expect(field().path, [0, 1]);
      expect(_item(t, 'jump-sums-score').value, '8/21');
      await play(7);
      expect(field().path, [0, 1, 7]);
      expect(_item(t, 'jump-sums-score').value, '15/21');
      expect(field().destinations, isEmpty);
      expect(find.byKey(const Key('jump-sums-landing-4')), findsNothing);
      expect(await store.readStars(jumpSumsLevelKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('jump-dead-end-$suffix');
      for (var i = 0; i < 3; i++) {
        await shots.tap('jump-sums-undo');
      }
      expect(field().path, isEmpty);
      expect(_item(t, 'jump-sums-score').value, '0/21');
      await play(5);
      await play(8);
      expect(field().destinations, {2, 6});
      expect(await store.readStars(jumpSumsLevelKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('jump-options-$suffix');
      await play(2);
      expect(await store.readStars(jumpSumsLevelKey), {1: 3});
      expect(await store.readInt('$jumpSumsLevelKey.level'), 2);
      expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    });

    testWidgets('126 penalty does not earn a slower finish · $suffix', (
      t,
    ) async {
      final shots = await ready(t);
      final state = await shots.open(diceRoute, brightness);
      final store = SharedLevelStore(state);
      Future<void> choose(int i, int n) async {
        await shots.tap('dice-route-roll-$i');
        await t.tap(find.text('${'ABC'[i]}: $n').hitTestable().last);
        await t.pumpAndSettle();
        expect(
          t
              .widget<DropdownButton<int>>(
                find.byKey(ValueKey('dice-route-roll-$i')),
              )
              .value,
          n,
        );
      }

      Future<void> step() => shots.tap('dice-route-turn');
      await choose(2, 6);
      for (var i = 0; i < 5; i++) {
        await step();
      }
      expect(_item(t, 'dice-route-cost').value, '6/3');
      expect(find.text('9 → 10 → 11 → 14  ·  +1 !'), findsOneWidget);
      expect(await store.readStars(diceRouteLevelKey), isEmpty);
      if (_out.isNotEmpty) await shots.save('dice-penalty-$suffix');
      await step();
      expect(_item(t, 'dice-route-cost').value, '7/3');
      expect(find.byKey(const Key('dice-route-incomplete')), findsOneWidget);
      expect(find.byKey(const Key('level-result-next')), findsNothing);
      expect(await store.readStars(diceRouteLevelKey), isEmpty);
      await choose(0, 4);
      await choose(1, 4);
      await step();
      expect(find.text('0 → 4 → 5'), findsOneWidget);
      expect(_item(t, 'dice-route-cost').value, '1/3');
      if (_out.isNotEmpty) await shots.save('dice-transfer-$suffix');
      await step();
      expect(await store.readStars(diceRouteLevelKey), isEmpty);
      await step();
      expect(await store.readStars(diceRouteLevelKey), {1: 3});
      expect(await store.readInt('$diceRouteLevelKey.level'), 2);
      expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    });
  }
}

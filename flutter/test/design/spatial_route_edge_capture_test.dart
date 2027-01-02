import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/navigator/route_programs/model.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_EDGE_CAPTURE_DIR');

void main() {
  const mode = ProgramMode.arrows;
  const level = 3;
  final puzzle = programBoards[mode]![level - 1] as ArrowBoard;
  for (final size in [const Size(312, 680), const Size(402, 874)]) {
    for (final brightness in Brightness.values) {
      final layout =
          '${size.width.toInt()}x${size.height.toInt()}-${brightness.name}';
      testWidgets('outermost arrow tiles $layout', (t) async {
        LevelLadder.newScreen();
        addTearDown(LevelLadder.newScreen);
        final capture = SpatialFrameCapture(t, '$_out/$layout');
        await capture.prepare();
        t.view.physicalSize = size;
        final state = await capture.open(
          mode.route,
          brightness,
          autoStart: false,
          initialPrefs: {
            'psygames_${mode.gameId}_level___shared__': '$level',
            'psygames_${mode.gameId}_best___shared__': '$level',
          },
        );
        await capture.tap('game-start');
        final field = find.byKey(const Key('route-program-board'));
        final footer = find.byKey(const Key('game-bar-aurora'));
        final undo = find.byKey(const Key('program-undo'));
        final initial = (t.getRect(field), t.getRect(footer));
        final solution = puzzle.findSolution()!;
        final targets = puzzle.slots.where(
          (cell) => cell % puzzle.grid.width == puzzle.grid.width - 1,
        );
        expect(targets, hasLength(2));
        Finder slot(int cell) => find.byKey(ValueKey('program-slot-$cell'));
        Future<void> photo(String stage) async {
          if (_out.isNotEmpty) {
            await capture.save(
              'arrow-boards-$stage',
              settleArt: false,
              pixelRatio: 1,
            );
          }
        }

        await photo('entry');
        for (final cell in targets) {
          final tile = slot(cell);
          final hitbox = t.getRect(tile);
          expect(hitbox.shortestSide, greaterThanOrEqualTo(48));
          expect(size.width - hitbox.right, greaterThanOrEqualTo(8));
          await t.tapAt(Offset(hitbox.right - 2, hitbox.center.dy));
          await t.pump();
          expect(
            find.descendant(
              of: tile,
              matching: find.byIcon(Icons.arrow_upward),
            ),
            findsOneWidget,
          );
          expect((t.getRect(field), t.getRect(footer)), initial);
        }
        await photo('edge-taps');
        expect(find.descendant(of: footer, matching: undo), findsOneWidget);
        for (final cell in targets.toList().reversed) {
          await t.tap(undo.hitTestable());
          await t.pump();
          expect(
            find.descendant(
              of: slot(cell),
              matching: find.byIcon(Icons.add_circle_outline),
            ),
            findsOneWidget,
          );
        }
        final store = SharedLevelStore(state);
        expect(await store.readStars(mode.gameId), isEmpty);
        // Submit the authored route through actual taps, never by setting state.
        solving: for (final entry in solution.entries) {
          for (var i = 0; i <= entry.value; i++) {
            await t.tap(slot(entry.key).hitTestable());
            await t.pump();
            if ((await store.readStars(mode.gameId)).isNotEmpty) break solving;
          }
        }
        await t.pumpAndSettle();
        expect(await store.readStars(mode.gameId), {3: 3});
        await photo('accepted');
      });
    }
  }
}

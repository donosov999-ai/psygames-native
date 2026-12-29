import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/digit_reassembly.dart';
import 'package:psygames_flutter/games/spatial_pyramid/screen.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_CUT_PYRAMID_CAPTURE_DIR');
const _source = '111333121303121333225550465656465656466666';
const _target =
    '111000004440666001033305050006111030305050666200033305550006222000000000666';

void main() {
  setUp(() {
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = effects);
  });

  for (final (brightness, suffix) in [
    (Brightness.light, 'light'),
    (Brightness.dark, 'dark'),
  ]) {
    Future<SpatialFrameCapture> ready(WidgetTester t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      if (brightness == Brightness.dark) {
        t.view.physicalSize = const Size(312, 690);
      }
      return shots;
    }

    testWidgets(
      '054 full silhouette, zoom, undo and exact automatic credit · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(digitReassemblyRoute, brightness);
        final store = SharedLevelStore(state);
        final board = digitReassemblyBoards.first;
        List<int> digits(String s) => s.split('').map(int.parse).toList();
        final source = digits(_source), target = digits(_target);
        expect(digitReassemblySolved(board, source, target), isTrue);
        expect(_hud(t).items.first.value, '1/10');
        for (final hole in [10, 23]) {
          expect(
            find.byKey(ValueKey('digit-reassembly-source-$hole')),
            findsNothing,
          );
        }
        for (var tag = 1; tag <= board.minimum; tag++) {
          await shots.tap('digit-reassembly-piece-$tag');
          for (final cell in board.cells.where((c) => source[c] == tag)) {
            await shots.tap('digit-reassembly-source-$cell');
          }
        }
        expect(_hud(t).items[1].value, '40/40');
        expect(await store.readStars(digitReassemblyKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('digits-cut-$suffix');
        await shots.tap('digit-reassembly-assemble');
        final viewport = find.byKey(const Key('digit-reassembly-target-view'));
        expect(viewport, findsOneWidget);
        final frame = t.getRect(viewport);
        for (final cell in board.targetCells) {
          final point = t.getCenter(
            find.byKey(ValueKey('digit-reassembly-target-$cell')),
          );
          expect(
            frame.contains(point),
            isTrue,
            reason: 'target cell $cell must fit',
          );
        }
        await shots.tap('digit-reassembly-zoom');
        expect(
          t
              .widget<InteractiveViewer>(viewport)
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          2,
        );
        await shots.tap('digit-reassembly-zoom');
        expect(
          t
              .widget<InteractiveViewer>(viewport)
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          1,
        );
        await shots.tap('digit-reassembly-undo');
        expect(viewport, findsNothing, reason: 'undo shows the edited board');
        expect(_hud(t).items[1].value, '39/40');
        final orphan = board.cells.lastWhere((c) => source[c] == 6);
        await shots.tap('digit-reassembly-source-$orphan');
        expect(_hud(t).items[1].value, '40/40');
        await shots.tap('digit-reassembly-assemble');
        final last = board.targetCells.first;
        final wrongTag = target[last] == 1 ? 2 : 1;
        for (var tag = 1; tag <= board.minimum; tag++) {
          await shots.tap('digit-reassembly-piece-$tag');
          for (final cell in board.targetCells.where(
            (c) => c == last ? tag == wrongTag : target[c] == tag,
          )) {
            await shots.tap('digit-reassembly-target-$cell');
          }
        }
        expect(_hud(t).items[1].value, '40/40');
        expect(await store.readStars(digitReassemblyKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('digits-filled-wrong-$suffix');
        await shots.tap('digit-reassembly-piece-${target[last]}');
        await shots.tap('digit-reassembly-target-$last');
        expect(await store.readStars(digitReassemblyKey), {1: 3});
        expect(await store.readInt('$digitReassemblyKey.level'), 2);
        if (_out.isNotEmpty) await shots.save('digits-exact-$suffix');
      },
    );

    testWidgets(
      '107 both projections preserve rods and exact sums trigger victory · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(pyramidRoute, brightness);
        final store = SharedLevelStore(state);
        final field = find.byType(PyramidField);
        PyramidField scene() => t.widget(field);
        expect(_hud(t).items.first.value, '1/10');
        expect(find.byKey(const ValueKey('pyramid-check')), findsNothing);
        Future<void> rod(int a, int b) async {
          if (scene().selected == b) {
            (a, b) = (b, a);
          }
          if (scene().selected != a) {
            // Selecting a new bead while another is active attempts a rod.
            // Clear the active selection first so the edit is exact.
            if (scene().selected case final old?) {
              await shots.tap('pyramid-bead-$old');
            }
            await shots.tap('pyramid-bead-$a');
          }
          expect(scene().available.contains(b), isTrue);
          await shots.tap('pyramid-bead-$b');
        }

        await rod(0, 1);
        final before = t.getCenter(find.byKey(const Key('pyramid-bead-0')));
        await shots.tap('pyramid-view');
        expect(scene().sideView, isTrue);
        expect(
          t.getCenter(find.byKey(const Key('pyramid-bead-0'))),
          isNot(before),
        );
        expect(scene().rods, {(0, 1)});
        if (_out.isNotEmpty) await shots.save('pyramid-layers-$suffix');
        await shots.tap('pyramid-undo');
        expect(scene().rods, isEmpty);
        await shots.tap('pyramid-view');
        for (final (a, b) in [(0, 1), (0, 3), (0, 2), (2, 3)]) {
          await rod(a, b);
        }
        final board = pyramidBoards.first;
        final degrees = rodDegrees(board, scene().rods);
        expect(degrees[0], board.degrees[0]);
        expect(degrees[3], board.degrees[3]);
        expect(pairDegrees(board, degrees, 0), 8);
        expect(await store.readStars(pyramidLevelKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('pyramid-rods-$suffix');
        await rod(1, 2);
        expect(await store.readStars(pyramidLevelKey), {1: 3});
        expect(await store.readInt('$pyramidLevelKey.level'), 2);
      },
    );
  }

  testWidgets('Pyramid: distant layers reject a rod at 312 px', (t) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    t.view.physicalSize = const Size(312, 690);
    final state = await shots.open(
      pyramidRoute,
      Brightness.dark,
      initialPrefs: {'psygames_${pyramidLevelKey}_level___shared__': '10'},
    );
    final store = SharedLevelStore(state);
    final field = find.byType(PyramidField);
    final top = pyramidBoards.last.beads.length - 1;
    expect(_hud(t).items.first.value, '10/10');
    await shots.tap('pyramid-bead-0');
    expect(t.widget<PyramidField>(field).available.contains(top), isFalse);
    await shots.tap('pyramid-bead-$top');
    expect(t.widget<PyramidField>(field).rods, isEmpty);
    expect(t.widget<PyramidField>(field).blocked, (0, top));
    expect(await store.readStars(pyramidLevelKey), isEmpty);
    await t.pump(const Duration(milliseconds: 700));
    await t.pumpAndSettle();
    if (_out.isNotEmpty) await shots.save('pyramid-level10-blocked-dark-312');
  });

  testWidgets(
    '2003 loads the board selected by the trail without changing personal progress',
    (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      t.view.physicalSize = const Size(312, 690);
      final state = await shots.open(
        digitReassemblyRoute,
        Brightness.dark,
        create: (state) {
          GamePreset.set({'ladderGame': 'spatial_trail', 'lvl': '10'});
          return DigitReassemblyScreen(state: state);
        },
      );
      expect(find.byKey(const Key('game-start')), findsNothing);
      expect(
        t
            .widget<DigitReassemblyScreen>(find.byType(DigitReassemblyScreen))
            .state,
        state,
      );
      expect(_hud(t).items.first.value, '10/10');
      expect(
        await SharedLevelStore(state).readInt('$digitReassemblyKey.level'),
        isNull,
      );
      await shots.tap('digit-reassembly-assemble');
      if (_out.isNotEmpty) await shots.save('digits-level10-target-dark-312');
    },
  );
}

GameHud _hud(WidgetTester tester) => tester.widget(find.byType(GameHud));

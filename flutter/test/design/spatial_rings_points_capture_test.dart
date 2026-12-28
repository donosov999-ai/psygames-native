import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_points/screen.dart';
import 'package:psygames_flutter/games/spatial_rings/screen.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../spatial_standalone_diogen_test.dart'
    show solveDistances, solveTriangles;
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_RINGS_POINTS_CAPTURE_DIR');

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
      '042 fixed stride, re-crossing and automatic optimum · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(fiveRingsRoute, brightness);
        final store = SharedLevelStore(state);
        final field = find.byType(FiveRingsField);
        final stride = find.byKey(const Key('five-rings-stride'));
        final graph = RingGraph(ringBoards.first);
        FiveRingsField board() => t.widget(field);
        Future<void> choose(int value) async {
          await t.tap(stride.hitTestable());
          await t.pumpAndSettle();
          await t.tap(find.text('$value').hitTestable().last);
          await t.pumpAndSettle();
          expect(t.widget<DropdownButton<int>>(stride).value, value);
        }

        Future<void> stop(RingPoint p) =>
            shots.tap('five-rings-${p.$1}-${p.$2}');
        await choose(3);
        await stop((0, 0));
        expect(stride, findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const Key('five-rings-stride-locked')),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );
        expect(board().available.contains((2, 0)), isFalse);
        expect(board().available.contains((1, 0)), isTrue);
        await stop((2, 0));
        expect(board().stops, [(0, 0)]);
        await stop((1, 0));
        expect(board().walk, graph.walk((0, 0), (1, 0), 3));
        expect(board().walk.skip(1).take(2), contains((0, 0)));
        expect(board().available.contains((0, 0)), isFalse);
        expect(board().stops, [(0, 0), (1, 0)]);
        if (_out.isNotEmpty) await shots.save('rings-recross-$suffix');

        final third = board().available.firstWhere(
          (p) => p.$2 == 1 && p.$1 > 1,
        );
        await stop(third);
        if (_out.isNotEmpty) await shots.save('rings-walk-$suffix');
        expect(await store.readStars(fiveRingsKey), isEmpty);
        for (var i = 0; i < 3; i++) {
          await shots.tap('spatial-ring-undo');
        }
        expect(board().stops, isEmpty);
        expect(t.widget<DropdownButton<int>>(stride).onChanged, isNotNull);
        await choose(1);
        final snake = [
          for (var x = 0; x <= 5; x++) (x, 0),
          for (var x = 5; x >= 0; x--) (x, 1),
        ];
        expect(snake, hasLength(graph.maxStops));
        for (final p in snake.take(snake.length - 1)) {
          await stop(p);
        }
        expect(await store.readStars(fiveRingsKey), isEmpty);
        await stop(snake.last);
        expect(await store.readStars(fiveRingsKey), {1: 3});
        expect(await store.readInt('$fiveRingsKey.level'), 2);
      },
    );

    testWidgets(
      '051 fixed labels and wrong full partition never score · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(trianglesRoute, brightness);
        final store = SharedLevelStore(state);
        final field = find.byType(PointPuzzleField);
        final board = triangleBoards.first;
        expect(_hud(t).items.first.value, '1/10');
        await shots.tap('spatial-point-0');
        expect(t.widget<PointPuzzleField>(field).labels, board.givens);
        for (final cell in [2, 7]) {
          await shots.tap('spatial-point-$cell');
        }
        await shots.tap('spatial-point-label-2');
        for (final cell in [5, 6]) {
          await shots.tap('spatial-point-$cell');
        }
        var labels = t.widget<PointPuzzleField>(field).labels;
        expect(labels, hasLength(board.points.length));
        expect(correctTriangles(board, labels), isFalse);
        expect(await store.readStars(trianglesLevelKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('triangles-wrong-$suffix');
        for (var i = 0; i < board.points.length - board.givens.length; i++) {
          await shots.tap('spatial-point-undo');
        }
        expect(t.widget<PointPuzzleField>(field).labels, board.givens);
        final open = solveTriangles(board).single.entries
            .where((e) => !board.givens.containsKey(e.key))
            .toList();
        for (final (i, e) in open.indexed) {
          await shots.tap('spatial-point-label-${e.value}');
          await shots.tap('spatial-point-${e.key}');
          if (i < open.length - 1) {
            expect(await store.readStars(trianglesLevelKey), isEmpty);
          }
          if (i == 1 && _out.isNotEmpty) {
            await shots.save('triangles-shape-$suffix');
          }
        }
        expect(await store.readStars(trianglesLevelKey), {1: 3});
        expect(await store.readInt('$trianglesLevelKey.level'), 2);
      },
    );

    testWidgets(
      '057 illegal shortening stays uncounted and finish is automatic · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(distancesRoute, brightness);
        final store = SharedLevelStore(state);
        final field = find.byType(PointPuzzleField);
        final board = distanceBoards.first;
        expect(_hud(t).items.first.value, '1/10');
        await shots.tap('spatial-point-1');
        await shots.tap('spatial-point-14');
        expect(t.widget<PointPuzzleField>(field).canPick!(2), isFalse);
        await shots.tap('spatial-point-2');
        expect(t.widget<PointPuzzleField>(field).route, [1, 14]);
        expect(await store.readStars(distancesLevelKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('distances-dead-end-$suffix');
        await shots.tap('spatial-point-undo');
        await shots.tap('spatial-point-undo');
        final route = solveDistances(board)!;
        for (final cell in route.take(route.length - 1)) {
          await shots.tap('spatial-point-$cell');
        }
        expect(t.widget<PointPuzzleField>(field).canPick!(route.last), isTrue);
        expect(await store.readStars(distancesLevelKey), isEmpty);
        if (_out.isNotEmpty) await shots.save('distances-route-$suffix');
        await shots.tap('spatial-point-${route.last}');
        expect(await store.readStars(distancesLevelKey), {1: 3});
        expect(await store.readInt('$distancesLevelKey.level'), 2);
      },
    );
  }

  testWidgets('all three level-ten layouts fit the narrow viewport', (t) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    t.view.physicalSize = const Size(312, 690);
    for (final (route, key, name) in [
      (fiveRingsRoute, fiveRingsKey, 'rings'),
      (trianglesRoute, trianglesLevelKey, 'triangles'),
      (distancesRoute, distancesLevelKey, 'distances'),
    ]) {
      await shots.open(
        route,
        Brightness.dark,
        initialPrefs: {'psygames_${key}_level___shared__': '10'},
      );
      expect(_hud(t).items.first.value, '10/10');
      final field = route == fiveRingsRoute
          ? find.byType(FiveRingsField)
          : find.byType(PointPuzzleField);
      expect(field, findsOneWidget);
      final rect = t.getRect(field);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(312));
      expect(rect.height, greaterThan(64));
      if (route == trianglesRoute) {
        final lastTag = find.byKey(const Key('spatial-point-label-5'));
        expect(lastTag.hitTestable(), findsOneWidget);
        expect(
          t.getBottomLeft(find.text(L.t('spatialTrianglePlace'))).dy,
          lessThan(t.getTopLeft(find.byKey(const Key('game-bar-aurora'))).dy),
        );
      }
      expect(t.takeException(), isNull);
      if (_out.isNotEmpty) await shots.save('$name-level-10-dark-312');
    }
  });
}

GameHud _hud(WidgetTester t) => t.widget(find.byType(GameHud));

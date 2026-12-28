import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_clock/screen.dart';
import 'package:psygames_flutter/games/spatial_lamps/screen.dart';
import 'package:psygames_flutter/games/spatial_pinball/screen.dart';
import 'package:psygames_flutter/games/spatial_points/screen.dart';
import 'package:psygames_flutter/games/spatial_polyhedron/screen.dart';
import 'package:psygames_flutter/games/spatial_winds/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int>? solveDistances(PointPuzzleBoard board, [List<int> path = const []]) {
  if (path.length == board.points.length) return path;
  for (final next in board.points) {
    final extended = [...path, next];
    if (!increasingPointRoute(board, extended)) continue;
    final result = solveDistances(board, extended);
    if (result != null) return result;
  }
  return null;
}

Iterable<Map<int, int>> solveTriangles(
  PointPuzzleBoard board, {
  int group = 1,
  Map<int, int> labels = const {},
}) sync* {
  if (group > board.points.length ~/ 3) {
    if (correctTriangles(board, labels)) yield labels;
    return;
  }
  final given = board.givens.entries
      .singleWhere((entry) => entry.value == group)
      .key;
  final open = [
    for (final point in board.points)
      if (!labels.containsKey(point) && !board.givens.containsKey(point)) point,
  ];
  for (var a = 0; a < open.length; a++) {
    for (var b = a + 1; b < open.length; b++) {
      if (!rightIsosceles(board.width, [given, open[a], open[b]])) continue;
      yield* solveTriangles(
        board,
        group: group + 1,
        labels: {...labels, given: group, open[a]: group, open[b]: group},
      );
    }
  }
}

Iterable<List<WindRay>> solveWinds(WindBoard board) sync* {
  final white = {
    for (var i = 0; i < board.width * board.height; i++)
      if (!board.clues.containsKey(i)) i,
  };
  final options = {for (final cell in white) cell: <(WindRay, List<int>)>[]};
  for (final clue in board.clues.keys) {
    for (final end in white) {
      final ray = (clue: clue, end: end);
      final cells = windCells(board, ray);
      if (cells == null) continue;
      for (final cell in cells) {
        options[cell]!.add((ray, cells));
      }
    }
  }
  Iterable<List<WindRay>> cover(Set<int> left, List<WindRay> rays) sync* {
    if (left.isEmpty) {
      if (validWindRays(board, rays, complete: true)) yield rays;
      return;
    }
    final ordered = left.toList()
      ..sort((a, b) => options[a]!.length.compareTo(options[b]!.length));
    for (final (ray, cells) in options[ordered.first]!) {
      if (!cells.every(left.contains)) continue;
      final path = [...rays, ray];
      if (validWindRays(board, path)) {
        yield* cover(left.difference(cells.toSet()), path);
      }
    }
  }

  yield* cover(white, []);
}

void main() {
  test('057 traverses each board with strictly increasing distances', () {
    expect(distanceBoards, hasLength(10));
    for (final board in distanceBoards) {
      expect(solveDistances(board), hasLength(board.points.length));
    }
    expect(
      increasingPointRoute(
        (width: 3, height: 3, points: [0, 1, 2], givens: <int, int>{}),
        [0, 1, 2],
      ),
      isFalse,
    );
  });

  test('051 and 011 original boards have exactly one solution', () {
    expect(triangleBoards, hasLength(10));
    expect(windBoards, hasLength(10));
    for (final board in triangleBoards) {
      expect(
        solveTriangles(board).take(2),
        hasLength(1),
        reason: board.toString(),
      );
    }
    for (final board in windBoards) {
      expect(solveWinds(board).take(2), hasLength(1), reason: board.toString());
    }
  });

  test('038 requires four distinguishable lamp states and one inspection', () {
    final ambiguous = LampPuzzle([2, 0, 3, 1])..inspect();
    expect(ambiguous.canIdentify, isFalse);
    expect(ambiguous.matches({0: 2, 1: 0, 2: 3, 3: 1}), isFalse);

    final puzzle = LampPuzzle([2, 0, 3, 1])
      ..toggle(0)
      ..toggle(1)
      ..waitMinute()
      ..toggle(0)
      ..waitMinute()
      ..toggle(2)
      ..inspect();
    final readings = puzzle.observed;
    puzzle.toggle(2);
    puzzle.inspect();
    expect(puzzle.observed, same(readings));
    expect(puzzle.matches({0: 2, 1: 0, 2: 3, 3: 1}), isTrue);
  });

  test('030 each target is the optimal sum of three angular errors in its interval', () {
    expect(clockWindows, hasLength(10));
    expect(sectorDeviation(0), 57600);
    for (final window in clockWindows) {
      final candidates = [
        for (var seconds = window.start; seconds <= window.end; seconds++)
          (seconds, sectorDeviation(seconds)),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      expect(candidates.first.$2, window.target);
      expect(clockSectorsSolved(window, candidates.first.$1), isTrue);
      expect(clockSectorsSolved(window, candidates.last.$1), isFalse);
      expect(clockSectorsSolved(window, window.start - 1), isFalse);
    }
  });

  void narrow(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 680);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    L.useForTest('en', {'spatialLampHeat': 'Heat'});
  }

  for (final (route, id) in [
    (pinballRoute, pinballLevelKey),
    (polyhedronFlyRoute, polyhedronFlyKey),
  ]) {
    testWidgets('$route awards the host once on its selected board', (
      tester,
    ) async {
      narrow(tester);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(id, {1: 1});
      final awards = <int?>[];
      GamePreset.set({
        'lvl': '2',
        'ladderGame': 'spatial_trail',
        'ladderRun': id,
      });
      LevelLadder.newScreen();
      LevelLadder.onOutcome = (passed, lesson) {
        if (passed && !lesson) awards.add(LevelLadder.reportingOutcome?.stars);
      };
      addTearDown(() {
        LevelLadder.onOutcome = null;
        GamePreset.clear();
        LevelLadder.newScreen();
      });
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[route]!(state)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);
      Future<void> press(Finder button) async {
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      if (route == pinballRoute) {
        for (final (cell, count) in [(4, 1), (5, 2), (9, 1)]) {
          for (var i = 0; i < count; i++) {
            await press(find.byKey(ValueKey('pinball-mirror-$cell')));
          }
        }
        await press(find.byKey(const Key('pinball-shoot')));
      } else {
        await press(find.byKey(const ValueKey('spatial-fly-length-2')));
        expect(awards, isEmpty);
        await press(find.byKey(const ValueKey('spatial-fly-attained-false')));
      }
      expect(awards, [3]);
      expect(await store.readStars(id), {1: 1});
    });
  }

  testWidgets('057 selects all points and advances at 312 px', (tester) async {
    narrow(tester);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[distancesRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    for (final cell in solveDistances(distanceBoards.first)!) {
      await tester.tap(find.byKey(ValueKey('spatial-point-$cell')));
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${distancesLevelKey}_level___shared__'), '2');
  });

  testWidgets('051 labels two triangles and advances at 312 px', (
    tester,
  ) async {
    narrow(tester);
    final state = await SharedState.open();
    final board = triangleBoards.first;
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[trianglesRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    for (final entry in solveTriangles(board).single.entries) {
      if (board.givens.containsKey(entry.key)) continue;
      await tester.tap(
        find.byKey(ValueKey('spatial-point-label-${entry.value}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('spatial-point-${entry.key}')));
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${trianglesLevelKey}_level___shared__'), '2');
  });

  testWidgets('011 completes rays with no crossings and advances at 312 px', (
    tester,
  ) async {
    narrow(tester);
    final state = await SharedState.open();
    final board = windBoards.first;
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[fourWindsRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    int? selected;
    for (final ray in solveWinds(board).single) {
      if (selected != ray.clue) {
        await tester.tap(find.byKey(ValueKey('spatial-wind-${ray.clue}')));
        await tester.pumpAndSettle();
        selected = ray.clue;
      }
      await tester.tap(find.byKey(ValueKey('spatial-wind-${ray.end}')));
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${fourWindsLevelKey}_level___shared__'), '2');
  });

  testWidgets('030 saves the exact minimum on the final step', (tester) async {
    narrow(tester);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[clockSectorsRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('spatial-clock-check')), findsNothing);
    expect(
      state.get('psygames_${clockSectorsLevelKey}_level___shared__'),
      isNull,
    );
    final window = clockWindows.first;
    final best = [for (var t = window.start; t <= window.end; t++) t]
        .firstWhere((t) => clockSectorsSolved(window, t));
    for (var move = window.start; move < best; move++) {
      final increment = find.byKey(const ValueKey('spatial-clock-step-1'));
      await tester.ensureVisible(increment);
      expect(
        state.get('psygames_${clockSectorsLevelKey}_level___shared__'),
        isNull,
      );
      await tester.tap(increment);
      await tester.pumpAndSettle();
    }
    expect(state.get('psygames_${clockSectorsLevelKey}_level___shared__'), '2');
  });

  testWidgets('030 ignores passing through the optimum and a cancelled scrub', (
    t,
  ) async {
    narrow(t);
    GamePreset.set({'auto': '1'});
    addTearDown(GamePreset.clear);
    final state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: ClockSectorsScreen(state: state)));
    await t.pumpAndSettle();
    const progress = 'psygames_${clockSectorsLevelKey}_level___shared__';
    final window = clockWindows.first;
    final best = [for (var i = window.start; i <= window.end; i++) i]
        .firstWhere((i) => clockSectorsSolved(window, i));
    final slider = find.byKey(const ValueKey('spatial-clock-slider'));
    final rect = t.getRect(slider);
    int seconds() => t.widget<Slider>(slider).value.round();
    Future<TestGesture> reachMinimum() async {
      final g = await t.startGesture(Offset(rect.left + 24, rect.center.dy));
      for (var i = 0; i < 120 && seconds() < best; i++) {
        await g.moveBy(const Offset(3, 0));
        await t.pump();
      }
      expect(seconds(), best);
      expect(state.get(progress), isNull);
      return g;
    }

    final scrub = await reachMinimum();
    await scrub.moveBy(const Offset(90, 0));
    await t.pump();
    expect(seconds(), window.end);
    await scrub.up();
    await t.pumpAndSettle();
    expect(state.get(progress), isNull);
    await t.tap(find.byKey(const ValueKey('spatial-clock-step--60')));
    await t.pumpAndSettle();
    expect(seconds(), window.start);
    await (await reachMinimum()).cancel();
    await t.pumpAndSettle();
    expect(state.get(progress), isNull);
    expect(seconds(), window.start);
    await (await reachMinimum()).up();
    await t.pumpAndSettle();
    expect(state.get(progress), '2');
  });

  testWidgets(
    '137 waits for both answers and accepts a corrected pair automatically',
    (t) async {
      narrow(t);
      GamePreset.set({'auto': '1'});
      addTearDown(GamePreset.clear);
      final state = await SharedState.open();
      await t.pumpWidget(MaterialApp(home: PolyhedronFlyScreen(state: state)));
      await t.pumpAndSettle();
      const progress = 'psygames_${polyhedronFlyKey}_level___shared__';
      Future<void> press(String id) async {
        final target = find.byKey(ValueKey(id));
        await t.ensureVisible(target);
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await press('spatial-fly-limit');
      expect(find.textContaining(L.t('spatialFlyVertex')), findsOneWidget);
      expect(find.text(L.t('check')), findsNothing);
      await press('spatial-fly-attained-true');
      expect(find.text(L.t('spatialPuzzleIncorrect')), findsNothing);
      expect(state.get(progress), isNull);
      await press('spatial-fly-length-2');
      expect(find.text(L.t('spatialPuzzleIncorrect')), findsOneWidget);
      expect(state.get(progress), isNull);
      await press('spatial-fly-attained-false');
      expect(state.get(progress), '2');
      expect(find.text(L.t('spatialPuzzleIncorrect')), findsNothing);
    },
  );

  testWidgets('038 records a single-inspection mapping at 312 px', (
    tester,
  ) async {
    narrow(tester);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: HybridApp.native[fourLampsRoute]!(state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    for (final control in [
      'switch-0',
      'switch-1',
      'wait',
      'switch-0',
      'wait',
      'switch-2',
      'inspect',
    ]) {
      await tester.tap(find.byKey(ValueKey('lamps-$control')));
      await tester.pumpAndSettle();
    }
    const progressKey = 'psygames_${fourLampsLevelKey}_stars___shared__';
    expect(find.text(L.t('check')), findsNothing);
    expect(find.byKey(const ValueKey('lamps-inspect')), findsNothing);
    expect(find.byKey(const ValueKey('lamps-lit-halo')), findsNWidgets(2));
    Future<void> assign(int i, int which) async {
      final match = find.byKey(ValueKey('lamps-match-$i'));
      await tester.ensureVisible(match);
      await tester.tap(match);
      await tester.pumpAndSettle();
      await tester.tap(find.text('${which + 1}').last);
      await tester.pumpAndSettle();
    }

    for (final (i, which) in [0, 2, 3].indexed) {
      await assign(i, which);
      expect(state.get(progressKey), isNull);
      expect(find.text(L.t('spatialLampMismatch')), findsNothing);
    }
    await assign(3, 1);
    expect(find.text(L.t('spatialLampMismatch')), findsOneWidget);
    expect(state.get(progressKey), isNull);
    await assign(0, 2);
    expect(find.text(L.t('spatialLampMismatch')), findsNothing);
    expect(state.get(progressKey), isNull);
    await assign(1, 0);
    expect(find.text(L.t('spatialLampSolved')), findsOneWidget);
    expect(state.get(progressKey), isNotNull);
  });
}

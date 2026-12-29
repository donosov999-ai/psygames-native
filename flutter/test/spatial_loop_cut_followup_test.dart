import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/triangular_cuts.dart';
import 'package:psygames_flutter/games/spatial_cuts/triangular_screen.dart';
import 'package:psygames_flutter/games/spatial_hex_loops/screen.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/games/spatial_unique_route/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/ui_kit/aurora_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fixture paths are sampled when authoring the fields; the application
// validates player moves independently and does not bundle the witnesses.
const _trianglePaths = <List<(int, int)>>[
  [(0, 2), (1, 1), (2, 4)],
  [(0, 1), (1, 1), (2, 5)],
  [(0, 2), (1, 1), (2, 4)],
  [(0, 2), (1, 3), (2, 2)],
  [(0, 1), (1, 3), (2, 1)],
  [(0, 3), (1, 1), (2, 3)],
  [(0, 1), (1, 3), (2, 3)],
  [(0, 3), (1, 1), (2, 3)],
  [(0, 3), (1, 3), (2, 3)],
  [(0, 3), (1, 2), (2, 5)],
  [(0, 3)],
  [(0, 3)],
  [(0, 4)],
  [(0, 2)],
  [(0, 4)],
  [(0, 5)],
  [(0, 3)],
  [(0, 5)],
  [(0, 4)],
  [(0, 5)],
];
const _hexPaths = <Set<int>>[
  {5, 6, 37, 39, 12, 45, 14, 46, 20, 21, 30, 31},
  {1, 2, 8, 10, 12, 13, 16, 17, 19, 21, 27, 28},
  {1, 2, 8, 10, 13, 14, 16, 17, 20, 22, 28, 29},
  {36, 38, 9, 10, 44, 45, 16, 18, 24, 25, 29, 30},
  {33, 35, 6, 7, 41, 42, 13, 15, 21, 22, 26, 27},
  {3, 4, 35, 37, 10, 43, 12, 44, 18, 19, 28, 29},
  {2, 3, 37, 39, 9, 11, 45, 46, 17, 18, 30, 31},
  {33, 34, 3, 4, 5, 35, 37, 39, 10, 13, 45, 46, 17, 21, 25, 28, 30, 31},
  {36, 38, 9, 10, 44, 45, 16, 18, 24, 25, 29, 30},
  {2, 3, 35, 37, 9, 11, 43, 44, 17, 18, 28, 29},
  {6, 7, 9, 11, 13, 14},
  {1, 2, 4, 6, 8, 9},
  {2, 3, 6, 8, 11, 12},
  {2, 3, 4, 6, 9, 10, 14, 15, 18, 20, 21, 22},
  {2, 3, 4, 6, 9, 10, 14, 15, 18, 20, 21, 22},
  {3, 4, 5, 8, 11, 13, 17, 19, 22, 25, 26, 27},
  {32, 8, 9, 10, 13, 16, 18, 22, 24, 27, 30, 31},
  {32, 8, 9, 10, 13, 16, 18, 22, 24, 27, 30, 31},
  {35, 36, 37, 9, 10, 11, 15, 18, 21, 25, 28, 31},
  {33, 3, 4, 5, 6, 35, 39, 9, 42, 43, 44, 13, 45, 15, 20, 21, 27, 28},
];
const _editorPaths = <List<int>>[
  [0, 1, 2, 3, 7, 11, 10, 14, 13, 12, 8, 4],
  [0, 1, 2, 3, 7, 11, 15, 14, 13, 9, 8, 4],
  [1, 2, 3, 7, 11, 15, 14, 13, 12, 8, 4, 5],
  [0, 1, 2, 7, 8, 9, 14, 19, 24, 23, 22, 17, 16, 15, 10, 5],
  [0, 1, 2, 3, 4, 9, 14, 19, 24, 23, 22, 21, 16, 11, 10, 5],
  [2, 3, 4, 9, 14, 19, 24, 23, 22, 17, 16, 15, 10, 5, 6, 7],
  [1, 2, 3, 4, 9, 14, 13, 18, 23, 22, 21, 16, 15, 10, 5, 6],
  [1, 2, 3, 4, 5, 11, 17, 23, 29, 28, 27, 26, 32, 31, 30, 24, 18, 12, 6, 7],
  [1, 2, 3, 9, 10, 16, 17, 23, 29, 35, 34, 33, 32, 31, 30, 24, 18, 19, 13, 7],
  [1, 2, 3, 4, 5, 11, 17, 16, 15, 21, 20, 26, 32, 31, 30, 24, 18, 12, 6, 7],
  [0, 1, 5, 6, 2, 3, 7, 11, 10, 9, 8, 4],
  [4, 8, 9, 5, 6, 10, 11, 7, 3, 2, 1, 0],
  [4, 8, 9, 5, 6, 10, 11, 7, 3, 2, 1, 0],
  [4, 8, 12, 13, 14, 15, 11, 7, 3, 2, 6, 10, 9, 5, 1, 0],
  [0, 1, 2, 3, 7, 11, 15, 14, 13, 12, 8, 9, 10, 6, 5, 4],
  [4, 8, 12, 13, 9, 5, 6, 10, 14, 15, 11, 7, 3, 2, 1, 0],
  [0, 1, 2, 3, 7, 6, 5, 9, 10, 11, 15, 14, 13, 12, 8, 4],
  [0, 1, 2, 3, 4, 9, 8, 7, 12, 13, 14, 19, 18, 17, 16, 15, 10, 11, 6, 5],
  [0, 1, 2, 3, 4, 9, 14, 19, 18, 17, 12, 13, 8, 7, 6, 11, 16, 15, 10, 5],
  [5, 10, 15, 16, 11, 6, 7, 12, 17, 18, 19, 14, 13, 8, 9, 4, 3, 2, 1, 0],
  [4, 5, 7, 6],
  [0, 2, 6, 4],
  [0, 1, 7, 10, 9, 3],
  [1, 4, 3, 9, 6, 7],
  [6, 7, 10, 9],
  [3, 4, 13, 16, 15, 6],
  [0, 3, 12, 9],
  [0, 3, 12, 9],
  [1, 4, 7, 16, 15, 12, 9, 10],
  [0, 1, 4, 13, 12, 9],
];

int maximumNumberCube(LoopEditorBoard board) {
  var best = 0;
  final path = <int>[];
  final size = board.width * board.height * board.depth;
  void walk(int cell) {
    path.add(cell);
    if (path.length > best &&
        solvedLoopEditor(LoopEditorMode.cube, (
          width: board.width,
          height: board.height,
          depth: board.depth,
          target: path.length,
          guards: board.guards,
          snapshots: board.snapshots,
          values: board.values,
          rows: board.rows,
          columns: board.columns,
        ), path)) {
      best = path.length;
    }
    for (var next = path.first + 1; next < size; next++) {
      if (canContinueLoop(LoopEditorMode.cube, board, path, next)) walk(next);
    }
    path.removeLast();
  }

  for (var start = 0; start < size; start++) {
    walk(start);
  }
  return best;
}

void main() {
  testWidgets(
    'section snake marks only an attempted closure and credits the valid loop',
    (t) async {
      await _mount(t, sectionSnakeRoute);
      final state = await SharedState.open();
      const start = 'loop-editor-cell-0';
      final hint = find.byKey(const ValueKey('loop-editor-inline-rule'));
      Finder cue(String key) =>
          find.descendant(of: hint, matching: find.text(L.t(key)));
      await _tap(t, start);
      expect(
        t.widget<OutlinedButton>(find.byKey(const ValueKey(start))).onPressed,
        isNull,
      );
      expect(cue('spatialCutCheckFailed'), findsNothing);
      for (final cell in [1, 6, 5]) {
        await _tap(t, 'loop-editor-cell-$cell');
      }
      expect(cue('spatialSnakeClose'), findsOneWidget);
      await _tap(t, start);
      expect(cue('spatialCutCheckFailed'), findsOneWidget);
      expect(
        state.get('psygames_${sectionSnakeKey}_level___shared__'),
        isNot('2'),
      );
      await t.tap(find.byIcon(Icons.undo));
      await t.pumpAndSettle();
      expect(cue('spatialCutCheckFailed'), findsNothing);
      for (var i = 0; i < 3; i++) {
        await t.tap(find.byIcon(Icons.undo));
        await t.pumpAndSettle();
      }
      const solution = [
        0,
        1,
        2,
        3,
        8,
        9,
        14,
        19,
        24,
        23,
        22,
        17,
        16,
        11,
        10,
        5,
      ];
      for (final cell in solution) {
        await _tap(t, 'loop-editor-cell-$cell');
      }
      expect(
        state.get('psygames_${sectionSnakeKey}_level___shared__'),
        isNot('2'),
      );
      await _tap(t, start);
      expect(state.get('psygames_${sectionSnakeKey}_level___shared__'), '2');
    },
  );

  for (final (mode, route, key, boards, offset) in [
    (
      TriangleCutMode.areas,
      arithmeticCutsRoute,
      arithmeticCutsLevelKey,
      arithmeticTriangleBoards,
      0,
    ),
    (
      TriangleCutMode.similar,
      similarCutsRoute,
      similarCutsLevelKey,
      similarTriangleBoards,
      10,
    ),
  ]) {
    test('${mode.name} has ten solved cuts and rejects removed cuts', () {
      expect(boards, hasLength(10));
      for (final (index, board) in boards.indexed) {
        final cuts = _trianglePaths[offset + index].toSet();
        expect(
          triangularCutsSolved(mode, board, cuts),
          isTrue,
          reason: board.toString(),
        );
        expect(
          triangularCutsSolved(mode, board, Set.of(cuts)..remove(cuts.first)),
          isFalse,
        );
      }
    });
    testWidgets('${mode.name} solves from the cut controls at 312 px', (
      tester,
    ) async {
      await _mount(tester, route);
      final state = await SharedState.open();
      final progressKey = 'psygames_${key}_level___shared__';
      expect(find.byKey(const ValueKey('tri-cut-check')), findsNothing);
      expect(
        tester
            .widget<AuroraButton>(find.byKey(const ValueKey('tri-cut-apply')))
            .onTap,
        isNull,
      );
      for (final (axis, pos) in _trianglePaths[offset]) {
        await _tap(tester, 'tri-cut-axis-$axis');
        await _tap(tester, 'tri-cut-pos-$pos');
        expect(
          state.get(progressKey),
          isNull,
          reason: 'A preview is not a cut',
        );
        await _tap(tester, 'tri-cut-apply');
      }
      expect(state.get(progressKey), '2');
    });
  }

  for (final (mode, route, key, boards, offset) in [
    (
      HexLoopMode.many,
      honeycombLoopsRoute,
      honeycombLoopsKey,
      honeycombLoopBoards,
      0,
    ),
    (
      HexLoopMode.clockwise,
      markedHexLoopRoute,
      markedHexLoopKey,
      markedLoopBoards,
      10,
    ),
  ]) {
    test('${mode.name} validates ten hex loops and rejects a broken edge', () {
      expect(boards, hasLength(10));
      for (final (index, board) in boards.indexed) {
        final path = _hexPaths[offset + index];
        expect(solvedHexLoops(mode, board, path), isTrue);
        expect(
          solvedHexLoops(mode, board, Set.of(path)..remove(path.first)),
          isFalse,
        );
      }
      if (mode == HexLoopMode.clockwise) {
        final board = boards.first;
        final altered = {...board.clues};
        altered[altered.keys.first] = altered.values.first + 1;
        expect(
          solvedHexLoops(mode, (
            width: board.width,
            height: board.height,
            clues: altered,
          ), _hexPaths[offset]),
          isFalse,
        );
      }
    });
    testWidgets('${mode.name} records a solved hex field at 312 px', (
      tester,
    ) async {
      await _mount(tester, route);
      final state = await SharedState.open();
      final progress = 'psygames_${key}_level___shared__';
      expect(find.byKey(const ValueKey('hex-loop-check')), findsNothing);
      final move = _hexPaths[offset]
          .where((cell) => !boards.first.clues.containsKey(cell))
          .toList();
      for (final cell in move) {
        expect(state.get(progress), isNull);
        await _tap(tester, 'hex-loop-$cell');
      }
      expect(state.get(progress), '2');
    });
  }

  testWidgets(
    '074 keeps an open edge neutral and marks a branch at a fixed number',
    (t) async {
      await _mount(t, markedHexLoopRoute);
      final error = find.text(L.t('spatialCutCheckFailed')).hitTestable();
      const start = 9;
      await _tap(t, 'hex-loop-$start');
      expect(error, findsNothing);
      final state = await SharedState.open();
      const progress = 'psygames_${markedHexLoopKey}_level___shared__';
      expect(state.get(progress), isNull);
      const wrong = 3;
      final tile = find.byKey(ValueKey('hex-loop-$wrong'));
      final before = t.getCenter(tile);
      await _tap(t, 'hex-loop-$wrong');
      expect(error, findsOneWidget);
      expect(t.getCenter(tile), before);
      expect(state.get(progress), isNull);
      await _tap(t, 'hex-loop-$wrong');
      expect(error, findsNothing);
    },
  );

  for (final (mode, route, key, boards, offset) in [
    (LoopEditorMode.city, cityWallRoute, cityWallKey, cityWallBoards, 0),
    (LoopEditorMode.robots, robotLoopRoute, robotLoopKey, robotLoopBoards, 10),
    (
      LoopEditorMode.cube,
      cubeNumberLoopRoute,
      cubeNumberLoopKey,
      numberCubeBoards,
      20,
    ),
  ]) {
    test(
      '${mode.name} validates its ten routes and rejects a skipped cell',
      () {
        expect(boards, hasLength(10));
        for (final (index, board) in boards.indexed) {
          final path = _editorPaths[offset + index];
          expect(
            solvedLoopEditor(mode, board, path),
            isTrue,
            reason: board.toString(),
          );
          expect(
            solvedLoopEditor(mode, board, List.of(path)..removeAt(1)),
            isFalse,
          );
          if (mode == LoopEditorMode.cube) {
            expect(maximumNumberCube(board), board.target);
          }
        }
        if (mode == LoopEditorMode.robots) {
          final board = boards.first;
          final frames = board.snapshots.map(List<int>.of).toList();
          final pair = frames[1];
          final first = pair[0];
          pair[0] = pair[1];
          pair[1] = first;
          expect(
            solvedLoopEditor(mode, (
              width: board.width,
              height: board.height,
              depth: board.depth,
              target: board.target,
              snapshots: frames,
              guards: board.guards,
              rows: board.rows,
              columns: board.columns,
              values: board.values,
            ), _editorPaths[offset]),
            isFalse,
          );
        }
      },
    );
    testWidgets('${mode.name} closes the route at 312 px', (tester) async {
      await _mount(tester, route);
      final board = boards.first;
      final path = _editorPaths[offset];
      var layer = 0;
      for (final cell in [...path, path.first]) {
        final targetLayer = cell ~/ (board.width * board.height);
        if (targetLayer != layer) {
          await _tap(tester, 'loop-editor-view-$targetLayer');
          layer = targetLayer;
        }
        await _tap(tester, 'loop-editor-cell-$cell');
      }
      final state = await SharedState.open();
      expect(state.get('psygames_${key}_level___shared__'), '2');
    });
  }

  test('080 accepts a unique minimum, rejects zero paths and rejects multiple paths', () {
    const examples = [
      (<int>{}, 0, 1),
      (<int>{}, 0, 1),
      (<int>{}, 0, 1),
      ({0}, 1, 2),
      (<int>{}, 0, 9),
      (<int>{}, 1, 13),
      ({0}, 1, 12),
      (<int>{}, 1, 16),
      ({0}, 5, 17),
      ({0}, 2, 21),
    ];
    for (final (i, board) in uniqueRouteBoards.indexed) {
      final (blocked, a, b) = examples[i];
      expect(blocked, hasLength(board.minimum));
      expect(countUniqueRoutes(board, blocked, a, b).count, 1);
      for (final cut in [if (board.minimum == 1) const <int>{}]) {
        for (var a = 0; a < board.width * board.height; a++) {
          for (var b = a + 1; b < board.width * board.height; b++) {
            expect(countUniqueRoutes(board, cut, a, b).count, isNot(1));
          }
        }
      }
    }
    expect(countUniqueRoutes(uniqueRouteBoards.first, {}, 0, 3).count, 0);
    expect(countUniqueRoutes(uniqueRouteBoards[5], {}, 0, 15).count, 0);
    expect(countUniqueRoutes(uniqueRouteBoards[5], {}, 0, 1).count, 2);
  });

  testWidgets('080 commits only a unique route without a check button', (
    tester,
  ) async {
    await _mount(tester, uniqueRoute);
    final state = await SharedState.open();
    final level = 'psygames_${uniqueRouteLevelKey}_level___shared__';
    await _tap(tester, 'unique-route-cell-0');
    expect(state.get(level), isNull);
    await _tap(tester, 'unique-route-cell-3');
    expect(state.get(level), isNull);
    expect(find.byKey(const Key('unique-route-check')), findsNothing);
    await _tap(tester, 'unique-route-tool-end');
    await _tap(tester, 'unique-route-cell-1');
    expect(state.get(level), '2');
  });

  testWidgets('080 a required blocked cell can be the winning edit', (
    tester,
  ) async {
    const level = 'psygames_${uniqueRouteLevelKey}_level___shared__';
    await _mount(tester, uniqueRoute, prefs: {level: '4'});
    final state = await SharedState.open();
    await _tap(tester, 'unique-route-cell-1');
    await _tap(tester, 'unique-route-cell-2');
    expect(state.get(level), '4');
    await _tap(tester, 'unique-route-cell-0');
    expect(state.get(level), '5');
  });
}

Future<void> _mount(
  WidgetTester tester,
  String route, {
  Map<String, Object> prefs = const {},
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(312, 680);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(prefs);
  L.useForTest('en', {
    'spatialCutAreas': 'Areas',
    'spatialUniqueStart': 'Start',
    'rbGoal': 'Finish',
    'spatialUniqueBlock': 'Blocks',
  });
  final state = await SharedState.open();
  await tester.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
  await tester.pumpAndSettle();
  await _tap(tester, 'game-start');
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

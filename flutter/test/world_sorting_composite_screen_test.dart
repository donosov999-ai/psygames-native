import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/garland.dart';
import 'package:psygames_flutter/games/pentomino/garland_course.dart';
import 'package:psygames_flutter/games/pentomino/garland_screen.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_screen.dart';
import 'package:psygames_flutter/games/pentomino/pentonuri_course.dart';
import 'package:psygames_flutter/games/pentomino/statue_park_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/spatial_frame_capture.dart';

const _reviewOutput = String.fromEnvironment('PLACEMENT_REVIEW_OUTPUT');
const _reviewSize = int.fromEnvironment(
  'PLACEMENT_REVIEW_WIDTH',
  defaultValue: 312,
);
const _darkReview = _reviewSize == 402;
const _reviewSuffix = '$_reviewSize-${_darkReview ? 'dark' : 'light'}';

Future<({SharedLevelStore store, SpatialFrameCapture? capture})> _start(
  WidgetTester tester,
  String route,
) async {
  expect(HybridApp.routeOf('$route&auto=1'), route);
  if (_reviewOutput.isNotEmpty) {
    final previousEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = previousEffects);
    final capture = SpatialFrameCapture(tester, _reviewOutput);
    await capture.prepare();
    tester.view.physicalSize = _darkReview
        ? const Size(402, 874)
        : const Size(312, 730);
    final state = await capture.open(
      route,
      _darkReview ? Brightness.dark : Brightness.light,
      autoStart: false,
    );
    await capture.tap('sorting-ranked-start');
    return (store: SharedLevelStore(state), capture: capture);
  }
  tester.view.physicalSize = const Size(312, 730);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final state = await SharedState.open();
  await tester.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
  await tester.pumpAndSettle();
  await _tap(tester, 'sorting-ranked-start');
  return (store: SharedLevelStore(state), capture: null);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _place(
  WidgetTester tester,
  String family,
  Piece piece,
  Set<Cell> solution, {
  SpatialFrameCapture? capture,
  String? resultName,
}) async {
  final anchor = Cell(
    solution.map((c) => c.x).reduce(min),
    solution.map((c) => c.y).reduce(min),
  );
  final choices = [
    for (final mirror in [false, true])
      for (var turns = 0; turns < 4; turns++) (mirror: mirror, turns: turns),
  ];
  final pose = choices.firstWhere(
    (choice) => solution.containsAll(
      orient(
        piece,
        turns: choice.turns,
        mirror: choice.mirror,
      ).map((offset) => offset + anchor),
    ),
  );
  for (var i = 0; i < pose.turns; i++) {
    await _tap(tester, '$family-rotate');
  }
  if (pose.mirror) await _tap(tester, '$family-mirror');
  final cell = '$family-cell-${anchor.x}-${anchor.y}';
  if (capture != null && resultName != null) {
    await capture.winAfter(cell, resultName);
  } else {
    await _tap(tester, cell);
  }
}

void main() {
  setUpAll(() => L.load('ru'));

  for (final mode in StatueParkMode.values) {
    testWidgets('${mode.slug} starts and awards a completed board once', (
      tester,
    ) async {
      final (store: store, capture: capture) = await _start(tester, mode.route);
      final level = mode.levels.first;
      if (capture != null) {
        await _tap(tester, 'statue-bank-0');
        await _tap(
          tester,
          'statue-cell-${level.puzzle.width - 1}-${level.puzzle.height - 1}',
        );
        expect(find.text(L.t('incorrect')), findsOneWidget);
        await capture.save('${mode.slug}-$_reviewSuffix-error');
        if (mode == StatueParkMode.doublePark) {
          await _tap(tester, 'statue-split');
        }
      }
      if (mode == StatueParkMode.doublePark) {
        for (final cell in level.sections[1]) {
          await _tap(tester, 'statue-cell-${cell.x}-${cell.y}');
        }
        expect(await store.readStars(mode.gameId), isEmpty);
      }
      for (final (index, item) in level.pieces.indexed) {
        await _tap(tester, 'statue-bank-${item.section}');
        await _tap(tester, 'statue-piece-${item.slot}');
        await _place(
          tester,
          'statue',
          level.puzzle.banks[item.section][item.slot],
          item.cells,
          capture: capture,
          resultName: index == level.pieces.length - 1
              ? '${mode.slug}-$_reviewSuffix-win'
              : null,
        );
      }
      expect(await store.readStars(mode.gameId), {1: 3});
    });
  }

  testWidgets(
    'the pair credits once with a fixed garland on the ambiguous field',
    (tester) async {
      final (store: store, capture: capture) = await _start(
        tester,
        garlandRoute,
      );
      final level = garlandCourse.first;
      final anchor = level.exampleAnchor;
      if (capture != null) {
        await _tap(tester, 'garland-overlay');
        await _tap(
          tester,
          'garland-cell-${level.width - 1}-${level.height - 1}',
        );
        expect(find.text(L.t('incorrect')), findsOneWidget);
        await capture.save('pentasight-tetrasight-$_reviewSuffix-error');
        await _tap(tester, 'garland-overlay');
      }
      for (final side in GarlandSide.values) {
        await _tap(tester, 'garland-side-${side.name}');
        if (side == level.needsGarland) {
          await _tap(tester, 'garland-overlay');
          await _tap(tester, 'garland-cell-${anchor.x}-${anchor.y}');
          expect(await store.readStars(garlandGameId), isEmpty);
        }
        for (final (index, shape) in level.solution[side]!.indexed) {
          await _tap(tester, 'garland-piece-$index');
          await _place(
            tester,
            'garland',
            level.pieces[side]![index],
            shape,
            capture: capture,
            resultName:
                side == GarlandSide.values.last &&
                    index == level.solution[side]!.length - 1
                ? 'pentasight-tetrasight-$_reviewSuffix-win'
                : null,
          );
        }
      }
      expect(await store.readStars(garlandGameId), {1: 3});
    },
  );

  testWidgets('Pentonuri credits the sea division after island shading', (
    tester,
  ) async {
    final (store: store, capture: capture) = await _start(
      tester,
      pentonuriRoute,
    );
    final level = pentonuriCourse.first;
    var board = PentoPaintBoard(level.puzzle);
    Future<void> select(Cell cell) async {
      board = board.tap(cell)!;
      final key = 'pento-paint-cell-${cell.x}-${cell.y}';
      if (capture != null && board.solved) {
        await capture.winAfter(key, 'pentonuri-romanis-$_reviewSuffix-win');
      } else {
        await _tap(tester, key);
      }
    }

    for (final cell in level.painted) {
      await select(cell);
    }
    expect(board.dividing, isTrue);
    expect(await store.readStars(pentonuriGameId), isEmpty);
    for (final region in level.solution) {
      final remaining = region.toSet();
      while (remaining.isNotEmpty) {
        final cell = remaining.firstWhere((cell) => board.tap(cell) != null);
        await select(cell);
        remaining.remove(cell);
      }
    }
    expect(await store.readStars(pentonuriGameId), {1: 3});
  });
}

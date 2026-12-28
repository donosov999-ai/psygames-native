import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/dots_connect/level_bank.dart';
import 'package:psygames_flutter/games/dots_connect/model.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mode in [DotsMode.blockFill, DotsMode.multiFill]) {
    test('${mode.name}: 50 different boards replay and win', () async {
      final bank = await loadDotsLevelBank(mode);
      expect(bank.levels, hasLength(50));
      final designs = <String>{};
      var previousArea = 0;
      for (final (index, level) in bank.levels.indexed) {
        expect(level.level, index + 1);
        expect(level.pairs.every((pair) => pair.hasFreeFinish), isTrue);
        expect(
          level.pairs.length,
          mode == DotsMode.blockFill ? 1 : greaterThan(1),
        );
        expect(level.playableCells, greaterThanOrEqualTo(previousArea));
        previousArea = level.playableCells;
        expect(
          DotsGame.solutionWins(level),
          isTrue,
          reason: '${mode.name} #${level.level}',
        );
        expect(
          designs.add(
            '${level.size}${level.walls}${level.pairs.map((p) => p.ends.first)}',
          ),
          isTrue,
        );
      }
    });
  }

  test(
    'free finishes accept alternate covering paths and reject illegal moves',
    () {
      const a = Cell(0, 0);
      const b = Cell(0, 1);
      const c = Cell(1, 0);
      const d = Cell(1, 1);
      final level = DotsLevel(
        level: 1,
        size: 2,
        walls: {},
        gates: {},
        pairs: const [
          DotsPair(id: 'a', color: '#2169DA', symbol: '●', ends: [a]),
          DotsPair(id: 'd', color: '#C03861', symbol: '◆', ends: [d]),
        ],
        solution: const {
          'a': [a, b],
          'd': [d, c],
        },
      );
      final game = DotsGame(level);
      expect(game.filledCells, 2);
      expect(game.drawPath('a', [a, d]), isFalse);
      expect(game.drawPath('a', [a, b, d]), isFalse);
      expect(game.drawPath('a', [a, b, a]), isFalse);
      expect(game.drawPath('a', [b, a]), isFalse);
      expect(game.drawPath('a', [a, c]), isTrue);
      expect(game.isWon, isFalse);
      expect(game.drawPath('d', [d, c]), isFalse);
      expect(game.drawPath('d', [d, b]), isTrue);
      expect(game.isWon, isTrue);
    },
  );

  testWidgets(
    'hub groups modes and a 312 px game resumes and advances independently',
    (tester) async {
      tester.view.physicalSize = const Size(312, 730);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_dots_connect_level___shared__': '7',
      });
      final state = await SharedState.open();
      await L.load('en');
      final nav = GlobalKey<NavigatorState>();
      void open(String route) {
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => HybridApp.native[route]!(state),
          ),
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          navigatorKey: nav,
          home: SpatialHubScreen(state: state, onOpen: open),
        ),
      );
      const mode = DotsMode.multiFill;
      final card = find.byKey(Key('hub-card-${DotsMode.classic.route}'));
      await waitFor(tester, card);
      await Scrollable.ensureVisible(tester.element(card), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(card.hitTestable());
      await tester.pumpAndSettle();
      final rows = [
        for (final entry in DotsMode.progression)
          find.byKey(Key('hub-mode-${entry.route}')),
      ];
      for (final row in rows) {
        expect(row, findsOneWidget);
      }
      for (var i = 1; i < rows.length; i++) {
        expect(
          tester.getTopLeft(rows[i - 1]).dy,
          lessThan(tester.getTopLeft(rows[i]).dy),
        );
      }
      expect(
        tester
            .widget<ListTile>(
              find.byKey(Key('hub-mode-${spatialSnakeFamilyOrder.first}')),
            )
            .selected,
        isTrue,
      );
      final choice = find.byKey(Key('hub-mode-${mode.route}'));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice.hitTestable());
      await tester.pumpAndSettle();
      final gear = find.byKey(Key('hub-mode-settings-${mode.route}'));
      await Scrollable.ensureVisible(tester.element(gear), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(gear.hitTestable());
      final start = find.byKey(const Key('hub-mode-home-start'));
      await waitFor(tester, start);
      await tester.ensureVisible(start);
      await tester.tap(start);
      final board = find.byType(DotsBoard);
      await waitFor(tester, board);
      final started = tester.widget<DotsBoard>(board).game;
      expect(started.level.pairs, hasLength(2));
      final paths = started.level.solution.values.toList();
      await drag(tester, board, paths.first);
      expect(started.paths, hasLength(1));
      expect(
        find.text('${started.filledCells}/${started.level.playableCells}'),
        findsOneWidget,
      );

      nav.currentState!.pop();
      await tester.pumpAndSettle();
      open(mode.route);
      await waitFor(tester, board);
      final resumed = tester.widget<DotsBoard>(board).game;
      expect(resumed.paths.values.single, paths.first);
      await drag(tester, board, paths.last);
      expect(resumed.isWon, isTrue);
      await tester.pumpAndSettle();

      final store = SharedLevelStore(state);
      expect(await store.readInt('${mode.levelKey}.level'), 2);
      expect(await store.readInt('${DotsMode.classic.levelKey}.level'), 7);
      expect(
        await store.readInt('${DotsMode.blockFill.levelKey}.level'),
        isNull,
      );
    },
  );
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 80));
  }
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> drag(WidgetTester tester, Finder board, List<Cell> path) async {
  final widget = tester.widget<DotsBoard>(board);
  final level = widget.level;
  final available = level.pairs.first.hasFreeFinish
      ? level.solution.values.expand((path) => path).toList()
      : [const Cell(0, 0), Cell(level.size - 1, level.size - 1)];
  final minRow = available.map((c) => c.row).reduce(math.min);
  final minCol = available.map((c) => c.col).reduce(math.min);
  final rows = available.map((c) => c.row).reduce(math.max) - minRow + 1;
  final cols = available.map((c) => c.col).reduce(math.max) - minCol + 1;
  final rect = tester.getRect(board);
  final fittedCell = math.min(
    (rect.width - 8) / cols,
    (widget.fieldHeight - 8) / rows,
  );
  // Move between centers using the 64 pt mobile limit for small shaped fields.
  final cell = level.pairs.first.hasFreeFinish
      ? math.min(fittedCell, 64.0)
      : fittedCell;
  final corner = rect.center - Offset(cols * cell / 2, rows * cell / 2);
  Offset center(Cell c) =>
      corner +
      Offset((c.col - minCol + .5) * cell, (c.row - minRow + .5) * cell);
  final gesture = await tester.startGesture(center(path.first));
  for (final c in path.skip(1)) {
    await gesture.moveTo(center(c));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

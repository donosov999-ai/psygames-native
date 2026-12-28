import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/block_puzzles/challenges.dart';
import 'package:psygames_flutter/games/block_puzzles/daily.dart';
import 'package:psygames_flutter/games/block_puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

BlockBoard solve(BlockChallenge task, BlockBoard board) {
  for (final (step, move) in task.solution.indexed) {
    expect(task.finished(board), isFalse, reason: 'before move ${step + 1}');
    final next = task.play(
      board,
      move.slot,
      move.anchor,
      orientation: task.solutionOrientations[step] ?? 0,
    );
    expect(next, isNotNull, reason: 'legal move ${step + 1}');
    board = next!;
  }
  expect(task.won(board), isTrue);
  return board;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  setUp(() {
    GamePreset.clear();
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(GamePreset.clear);

  for (final mode in [BlockMode.daily, BlockMode.rotate, BlockMode.challenge]) {
    final bank = mode == BlockMode.daily ? blockDailyV1 : blockLevelBank(mode);
    for (final (index, task) in bank.indexed) {
      test('${mode.name} ${index + 1}: verified solution', () {
        solve(task, task.start(mode));
      });
    }
  }

  test('three early rotation boards have no unturned winning move', () {
    for (final task in blockRotationChallenges.take(3)) {
      final board = task.start(BlockMode.rotate);
      for (var y = 0; y < board.size; y++) {
        for (var x = 0; x < board.size; x++) {
          for (var slot = 0; slot < board.tray.length; slot++) {
            final next = task.play(board, slot, Point(x, y));
            expect(next != null && task.won(next), isFalse);
          }
        }
      }
    }
  });

  test('rotation maintains legal moves and only placement consumes budget', () {
    final open = {const Point(0, 0), const Point(0, 1)};
    BlockBoard board(int turns) => BlockBoard(
      mode: BlockMode.rotate,
      seed: 42,
      rotations: turns,
      tray: [1, null, null],
      occupied: {
        for (var y = 0; y < 8; y++)
          for (var x = 0; x < 8; x++)
            if (!open.contains(Point(x, y))) Point(x, y),
      },
    );
    final start = board(1);
    expect(start.hasMove, isTrue);
    expect(board(0).hasMove, isFalse);
    expect(start.play(0, const Point(1, 0), orientation: 1), isNull);
    expect(start.footprint(0, const Point(0, 0), orientation: 1), open);
    expect(start.rotations, 1);
    final played = start.play(0, const Point(0, 0), orientation: 1)!;
    expect(played.rotations, 0);
    expect(BlockBoard.restore(BlockMode.rotate, played.toJson())?.rotations, 0);
    expect(blockOrientationCount(5), 1);
  });

  test(
    'obstacles occupy space without counting toward row or column clears',
    () {
      final board = BlockBoard(
        mode: BlockMode.challenge,
        seed: 0,
        tray: [0, 1, 2],
        obstacles: {const Point(7, 7)},
        occupied: {
          for (var i = 0; i < 7; i++) ...{Point(i, 7), Point(7, i)},
        },
      );
      expect(board.play(0, const Point(7, 7)), isNull);
      final after = board.play(0, const Point(0, 0))!;
      expect(after.cleared, 0);
      expect(after.obstacles, board.obstacles);
      expect(
        BlockBoard.restore(after.mode, after.toJson())?.obstacles,
        board.obstacles,
      );
    },
  );

  test('double goal requires simultaneous groups, series requires consecutive moves', () {
    final doubleGoal = blockChallenges[11];
    final seriesGoal = blockChallenges[12];
    final board = BlockBoard(
      mode: BlockMode.challenge,
      occupied: {},
      seed: 0,
      tray: [0, 1, 2],
      cleared: 2,
      maxGroups: 1,
      bestSeries: 1,
    );
    expect(doubleGoal.won(board), isFalse);
    expect(seriesGoal.won(board), isFalse);
    expect(doubleGoal.won(solve(doubleGoal, doubleGoal.start())), isTrue);
    expect(seriesGoal.won(solve(seriesGoal, seriesGoal.start())), isTrue);
  });

  test('wide clears crossing rows and columns, resumes identical draws', () {
    final board = BlockBoard(
      mode: BlockMode.wide,
      seed: 41,
      tray: [null, null, 0],
      occupied: {
        for (var i = 1; i < 10; i++) ...{Point(i, 0), Point(0, i)},
      },
    );
    final next = board.play(2, const Point(0, 0))!;
    expect(next.cleared, 2);
    expect(next.occupied, isEmpty);
    final restored = BlockBoard.restore(BlockMode.wide, board.toJson())!;
    expect(restored.play(2, const Point(0, 0))!.toJson(), next.toJson());
    expect(BlockBoard.restore(BlockMode.classic, board.toJson()), isNull);
  });

  test('an old save still loads and uses the original classic draw pool', () {
    final board = BlockBoard.restore(BlockMode.classic, {
      'mode': 'classic',
      'seed': 41,
      'tray': [null, null, 0],
      'cells': [10],
      'marks': [],
      'score': 3,
      'series': 0,
      'cleared': 0,
      'moves': 2,
    })!;
    expect(board.occupied, {const Point(2, 1)});
    var seed = 41;
    final oldDraw = List.generate(3, (_) {
      seed = (1664525 * seed + 1013904223) & 0xffffffff;
      return (seed >> 16) % 11;
    });
    expect(board.play(2, const Point(0, 0))!.tray, oldDraw);
  });

  test('calendar slots cycle in 14 days with distinct starts', () {
    final layouts = {
      for (var i = 1; i <= 14; i++)
        BlockDailyRound.today(DateTime(2026, 12, i)).board
            .toJson()['cells']
            .toString(),
    };
    expect(layouts, hasLength(14));
    expect(
      BlockDailyRound.today(DateTime(2026, 12, 1)).task,
      same(BlockDailyRound.today(DateTime(2026, 12, 15)).task),
    );
  });

  test(
    'daily attempt stays pinned overnight, each date credits only once',
    () async {
      final state = await SharedState.open();
      final store = BlockDailyStore(state);
      final night = DateTime(2026, 12, 31, 23, 59);
      final morning = DateTime(2027, 1, 1, 0, 1);
      final round = store.open(night);
      expect(await store.save(round), isFalse);
      expect(store.open(morning).day, round.day);
      expect(store.open(morning).version, round.version);
      final won = round.withBoard(solve(round.task, round.board));
      expect(await Future.wait([store.save(won), store.save(won)]), [
        true,
        false,
      ]);
      expect(store.completed(round.day), isTrue);
      expect(store.open(morning).day, round.day + 1);
      expect(store.completed(round.day + 1), isFalse);
    },
  );

  test('new selectors survive normal and parameterized native routing', () {
    for (final mode in [BlockMode.daily, BlockMode.wide, BlockMode.rotate]) {
      expect(HybridApp.routeOf(mode.route), mode.route);
      expect(HybridApp.routeOf('${mode.route}&auto=1'), mode.route);
      expect(HybridApp.native[mode.route], isNotNull);
    }
  });

  testWidgets('10×10 corners and tray are playable at 320 px', (t) async {
    t.view.physicalSize = const Size(320, 680);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    GamePreset.set({'auto': '1'});
    final state = await SharedState.open();
    await t.pumpWidget(
      MaterialApp(
        home: BlockPuzzlesScreen(state: state, initialMode: BlockMode.wide),
      ),
    );
    await t.pumpAndSettle();
    for (final id in ['block-cell-0-0', 'block-cell-9-9', 'block-piece-2']) {
      expect(find.byKey(ValueKey(id)).hitTestable(), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'rotation preview cancellation is free, placement solves level one',
    (t) async {
      GamePreset.set({'auto': '1'});
      final state = await SharedState.open();
      await t.pumpWidget(
        MaterialApp(
          home: BlockPuzzlesScreen(state: state, initialMode: BlockMode.rotate),
        ),
      );
      await t.pumpAndSettle();
      final piece = find.byKey(const Key('block-piece-0'));
      final rotate = find.byKey(const Key('block-rotate'));
      final cell = find.byKey(const Key('block-cell-2-3'));
      final goal = find.byKey(const Key('block-goal'));
      final goalTop = t.getTopLeft(goal);
      await t.ensureVisible(piece);
      expect(t.getTopLeft(goal), goalTop);
      expect(goal.hitTestable(), findsOneWidget);
      await t.tap(piece.hitTestable());
      await t.pumpAndSettle();
      await t.tap(rotate.hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.byTooltip(L.t('blockCancel')).hitTestable());
      await t.pumpAndSettle();
      await t.tap(piece.hitTestable());
      await t.pumpAndSettle();
      await t.tap(cell.hitTestable());
      await t.pumpAndSettle();
      expect(piece, findsOneWidget);
      await t.tap(rotate.hitTestable());
      await t.pumpAndSettle();
      final origin = t.getCenter(piece);
      final target = t.getCenter(cell);
      final drag = await t.startGesture(origin);
      await drag.moveBy(const Offset(20, 0));
      await t.pump();
      await drag.moveTo(target);
      await t.pump();
      await drag.up();
      await t.pumpAndSettle();
      expect(state.get('psygames_block_puzzles_rotate_best___shared__'), '2');
    },
  );

  testWidgets(
    'rotation workout uses its own level and leaves personal records alone',
    (t) async {
      GamePreset.set({'wu': '1', 'lvl': '3'});
      final reports = <Map<String, Object?>>[];
      SessionReport.sink = (json) async =>
          reports.add((jsonDecode(json) as Map).cast<String, Object?>());
      addTearDown(() => SessionReport.sink = null);
      final state = await SharedState.open();
      await state.set('psygames_block_puzzles_rotate_best___shared__', '1');
      await t.pumpWidget(
        MaterialApp(
          home: BlockPuzzlesScreen(state: state, initialMode: BlockMode.rotate),
        ),
      );
      await t.pumpAndSettle();
      final piece = find.byKey(const Key('block-piece-0'));
      await t.ensureVisible(piece);
      await t.tap(piece.hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('block-rotate')).hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('block-cell-5-1')).hitTestable());
      await t.pumpAndSettle();
      expect(piece, findsNothing);
      expect(reports, hasLength(1));
      expect(reports.single['game_type'], 'block_puzzles_rotate');
      expect(state.get('psygames_block_puzzles_rotate_best___shared__'), '1');
      expect(
        state.get('psygames_block_puzzles_rotate_stars___shared__'),
        isNull,
      );
    },
  );
}

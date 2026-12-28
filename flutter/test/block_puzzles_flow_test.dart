import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/block_puzzles/challenges.dart';
import 'package:psygames_flutter/games/block_puzzles/screen.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String key) => find.byKey(ValueKey(key));
Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f.hitTestable());
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  late SharedState state;
  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = SharedState(await SharedPreferences.getInstance());
  });

  test(
    'one card appears under Sorting and finds both alternate names',
    () async {
      final catalog = await Catalog.load();
      for (final word in ['Блок-пазлы', 'Блоки', 'Block Puzzle']) {
        expect(
          catalog
              .find(word, null)
              .where((e) => e.route == '/games/block-puzzles'),
          hasLength(1),
        );
      }
      for (final suffix in ['', '?mode=squares', '?mode=challenge']) {
        final route = '/games/block-puzzles$suffix';
        expect(HybridApp.routeOf(route), route);
        expect(HybridApp.native[route]!(state), isA<BlockPuzzlesScreen>());
      }
    },
  );

  testWidgets(
    'personal classic move resumes and remains isolated from squares',
    (t) async {
      Future<void> open(BlockMode mode) async {
        await t.pumpWidget(const SizedBox.shrink());
        LevelLadder.newScreen();
        await t.pumpWidget(
          MaterialApp(
            home: BlockPuzzlesScreen(state: state, initialMode: mode),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, key('block-start'));
      }

      await open(BlockMode.classic);
      final piece = key('block-piece-0');
      final cell = key('block-cell-3-3');
      await t.ensureVisible(piece);
      final from = t.getCenter(piece);
      final to = t.getCenter(cell);
      final gesture = await t.startGesture(from);
      await gesture.moveBy(const Offset(20, 0));
      await t.pump();
      await gesture.moveTo(to);
      await t.pump();
      await gesture.up();
      await t.pumpAndSettle();
      final draft = ResumeStore(state, BlockMode.classic.gameId, 1).peek();
      expect(draft, isNotNull);
      await open(BlockMode.squares);
      expect(key('block-piece-0'), findsOneWidget);
      await open(BlockMode.classic);
      expect(key('block-piece-0'), findsNothing);
      expect(ResumeStore(state, BlockMode.classic.gameId, 1).peek(), draft);
    },
  );

  for (final width in [320.0, 390.0]) {
    testWidgets('playfield and tray fit a ${width.toInt()} px phone', (
      t,
    ) async {
      t.view.physicalSize = Size(width, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      GamePreset.set({'auto': '1'});
      await t.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 844),
                textScaler: const TextScaler.linear(1.3),
              ),
              child: BlockPuzzlesScreen(
                state: state,
                initialMode: BlockMode.challenge,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final field = t.getSize(key('block-playfield'));
      expect(field.height / field.width, greaterThan(1.25));
      expect(key('block-piece-0').hitTestable(), findsOneWidget);
      expect(key('block-piece-2').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    '9×9 previews and flashes the entire clear, including intersections',
    (t) async {
      GamePreset.set({'auto': '1'});
      const mode = BlockMode.squares;
      await SharedLevelStore(state).writeInt('${mode.gameId}.level', 5);
      await ResumeStore(state, mode.gameId, 1).save({
        'level': 5,
        'board': BlockBoard(
          mode: mode,
          occupied: {
            for (var x = 0; x < 9; x++) Point(x, 0),
            for (var y = 0; y < 3; y++)
              for (var x = 0; x < 3; x++) Point(x, y),
          }..remove(const Point(0, 0)),
          tray: [0, 3, 5],
          seed: 1,
        ).toJson(),
      });
      await t.pumpWidget(
        MaterialApp(
          home: BlockPuzzlesScreen(state: state, initialMode: mode),
        ),
      );
      await t.pumpAndSettle();
      final drag = await t.startGesture(t.getCenter(key('block-piece-0')));
      await drag.moveBy(const Offset(18, 0));
      await t.pump();
      await drag.moveTo(t.getCenter(key('block-cell-0-0')));
      await t.pump();
      for (final cell in [
        for (var x = 0; x < 9; x++) Point(x, 0),
        for (var y = 1; y < 3; y++)
          for (var x = 0; x < 3; x++) Point(x, y),
      ]) {
        expect(key('block-clear-preview-${cell.x}-${cell.y}'), findsOneWidget);
      }
      expect(key('block-clear-preview-3-1'), findsNothing);
      await drag.up();
      await t.pump();
      expect(key('block-clear-preview-8-0'), findsNothing);
      expect(key('block-clear-flash-8-0'), findsOneWidget);
      expect(key('block-clear-flash-2-2'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 360));
      await t.pumpAndSettle();
      expect(key('block-clear-flash-8-0'), findsNothing);
      final saved = ResumeStore(state, mode.gameId, 1).peek()!;
      expect(BlockBoard.restore(mode, saved['board'])!.occupied, isEmpty);
    },
  );

  testWidgets('8×8 starts empty with square cells and a wide tray', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const mode = BlockMode.classic;
    final draft = ResumeStore(state, mode.gameId, 1);
    expect(draft.peek(), isNull);
    GamePreset.set({'auto': '1'});
    await t.pumpWidget(
      MaterialApp(
        home: BlockPuzzlesScreen(state: state, initialMode: mode),
      ),
    );
    await t.pumpAndSettle();
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final cell = key('block-tile-$x-$y');
        expect(t.widget<Container>(cell).child, isNull);
        final size = t.getSize(cell);
        expect(size.width, closeTo(size.height, .01));
      }
    }
    expect(t.getSize(key('block-piece-0')).width, greaterThan(84));
    expect(key('block-piece-2').hitTestable(), findsOneWidget);
    final gesture = await t.startGesture(t.getCenter(key('block-piece-0')));
    await gesture.moveBy(const Offset(18, 0));
    await t.pump();
    await gesture.moveTo(t.getCenter(key('block-cell-0-0')));
    await t.pump();
    await gesture.up();
    await t.pumpAndSettle();
    final saved = BlockBoard.restore(mode, draft.peek()?['board'])!;
    expect(saved.moves, 1);
    expect(saved.occupied, isNotEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('9×9 has square cells and a larger tray at 320 px', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await ResumeStore(state, BlockMode.squares.gameId, 1).save({
      'level': 1,
      'board': BlockBoard(
        mode: BlockMode.squares,
        occupied: {},
        tray: [3, 5, 8],
        seed: 1,
      ).toJson(),
    });
    GamePreset.set({'auto': '1'});
    await t.pumpWidget(
      MaterialApp(
        home: BlockPuzzlesScreen(state: state, initialMode: BlockMode.squares),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Блоки 9×9'), findsWidgets);
    final field = t.getSize(key('block-playfield'));
    final cell = t.getSize(key('block-tile-0-0'));
    expect(field.width, closeTo(field.height, .01));
    expect(cell.width, closeTo(cell.height, .01));
    expect(t.getSize(key('block-piece-0')).width, greaterThan(84));
    expect(key('block-piece-2').hitTestable(), findsOneWidget);
    final drag = await t.startGesture(t.getCenter(key('block-piece-0')));
    await drag.moveBy(const Offset(18, 0));
    await t.pump();
    await drag.moveTo(t.getCenter(key('block-cell-0-0')));
    await t.pump();
    await drag.up();
    await t.pumpAndSettle();
    final draft = ResumeStore(state, BlockMode.squares.gameId, 1).peek()!;
    final restored = BlockBoard.restore(BlockMode.squares, draft['board'])!;
    expect(restored.occupied, {
      const Point(0, 0),
      const Point(1, 0),
      const Point(2, 0),
    });
    expect(t.takeException(), isNull);
  });

  testWidgets('lesson highlights preserve square grid dimensions', (t) async {
    await t.pumpWidget(MaterialApp(home: BlockPuzzlesScreen(state: state)));
    await t.pumpAndSettle();
    await tap(t, find.text(L.t('blockLesson')));
    final target = t.getSize(key('block-tile-7-4'));
    final neighbor = t.getSize(key('block-tile-7-3'));
    expect(target.width, closeTo(target.height, .01));
    expect(target, neighbor);
  });

  for (final (mode, level, taskId) in [
    (BlockMode.challenge, 1, 'block-puzzles-v1-1'),
    (BlockMode.challenge, 11, 'block-puzzles-v2-11'),
    (BlockMode.rotate, 1, 'block-puzzles-rotate-1'),
  ]) {
    testWidgets(
      'Trail $taskId credits host once and leaves personal draft intact',
      (t) async {
        final store = SharedLevelStore(state);
        final host = LevelLadder(gameId: 'sorting_hub_trail', store: store);
        await host.load();
        final task = blockLevelBank(mode)[level - 1];
        final resume = ResumeStore(state, mode.gameId, 1);
        final draft = {
          'level': level,
          'board': task.start(mode).play(1, const Point(0, 0))!.toJson(),
        };
        await resume.save(draft);
        final old = LevelTransition.resolve;
        final delay = LevelTransition.closeDelay;
        LevelTransition.resolve = (route) =>
            HybridApp.native[HybridApp.routeOf(route)];
        LevelTransition.closeDelay = const Duration(milliseconds: 10);
        addTearDown(() {
          LevelTransition.resolve = old;
          LevelTransition.closeDelay = delay;
        });
        TransitOutcome? outcome;
        await t.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  outcome = await LevelTransition.play(
                    context,
                    state: state,
                    host: host,
                    step: LadderTransit(
                      game: mode.route,
                      taskId: taskId,
                      gameLevel: level,
                      announce: false,
                    ),
                  );
                },
                child: const Text('trail test'),
              ),
            ),
          ),
        );
        await tap(t, find.text('trail test'));
        final move = task.solution.single;
        await tap(t, key('block-piece-${move.slot}'));
        if (mode == BlockMode.rotate) await tap(t, key('block-rotate'));
        await tap(t, key('block-cell-${move.anchor.x}-${move.anchor.y}'));
        await t.pumpAndSettle();
        expect(outcome, TransitOutcome.passed);
        expect(host.level, 2);
        expect(resume.peek(), draft);
        expect(await store.readStars(mode.gameId), isEmpty);
      },
    );
  }
}

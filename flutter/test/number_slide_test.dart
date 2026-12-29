import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/number_slide/model.dart';
import 'package:psygames_flutter/games/number_slide/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<int> withoutSpawn(SlideTurn turn) =>
    turn.board.cells.toList()..[turn.spawned] = 0;

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  const mode = SlideDifficulty.medium;

  test('a tile merges at most once and each working swipe spawns one tile', () {
    final board = SlideBoard(mode, [2, 2, 2, 2, ...List.filled(12, 0)], 42);
    final left = board.move(SlideDirection.left)!;
    expect(withoutSpawn(left), [4, 4, 0, 0, ...List.filled(12, 0)]);
    expect(left.board.score, 8);
    expect(left.board.cells.where((tile) => tile != 0).length, 3);
    expect(board.cells.take(4), [2, 2, 2, 2]);
    final right = board.move(SlideDirection.right)!;
    expect(withoutSpawn(right).take(4), [0, 0, 4, 4]);
    final interrupted = SlideBoard(mode, [
      2,
      4,
      0,
      2,
      ...List.filled(12, 0),
    ], 42);
    expect(withoutSpawn(interrupted.move(SlideDirection.left)!).take(4), [
      2,
      4,
      2,
      0,
    ]);
  });

  test(
    'vertical swipes work on a rectangular board and blocked swipes are free',
    () {
      const narrow = SlideDifficulty.hard;
      final cells = List.filled(narrow.size, 0)
        ..[1] = 8
        ..[7] = 8;
      final board = SlideBoard(narrow, cells, 42);
      expect(withoutSpawn(board.move(SlideDirection.up)!)[1], 16);
      expect(withoutSpawn(board.move(SlideDirection.down)!)[10], 16);
      final corner = SlideBoard(mode, [2, ...List.filled(15, 0)], 42);
      expect(corner.move(SlideDirection.left), isNull);
      expect(corner.move(SlideDirection.up), isNull);
    },
  );

  test('2048 is a milestone and a full field with no pair is over', () {
    final board = SlideBoard(mode, [1024, 1024, ...List.filled(14, 0)], 42);
    final milestone = board.move(SlideDirection.left)!.board;
    expect(milestone.highest, SlideBoard.goal);
    expect(milestone.hasMoves, isTrue);
    final dead = SlideBoard(mode, [
      2,
      4,
      2,
      4,
      4,
      2,
      4,
      2,
      2,
      4,
      2,
      4,
      4,
      2,
      4,
      2,
    ], 42);
    expect(dead.hasMoves, isFalse);
    for (final direction in SlideDirection.values) {
      expect(dead.move(direction), isNull);
    }
    expect(
      SlideBoard.restore(SlideDifficulty.easy, milestone.toJson()),
      isNull,
    );
  });

  testWidgets(
    'one swipe updates the field and undo survives opening it again',
    (t) async {
      t.view.physicalSize = const Size(320, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = ResumeStore(state, mode.gameId, 1);
      final sample = slideExample(mode);
      await store.save({'board': sample.toJson()});
      Future<void> open(String id) async {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(id),
            home: HybridApp.native[mode.route]!(state),
          ),
        );
        await t.pumpAndSettle();
      }

      for (final difficulty in SlideDifficulty.values) {
        expect(HybridApp.routeOf(difficulty.route), difficulty.route);
      }
      await open('first');
      await t.drag(key('slide-board'), const Offset(-100, 0));
      await t.pumpAndSettle();
      expect(SlideBoard.restore(mode, store.peek()?['board'])!.score, 4);
      expect(SlideBoard.restore(mode, store.peek()?['board'])!.cells.first, 4);
      expect(ResumeStore(state, SlideDifficulty.easy.gameId, 1).peek(), isNull);
      await open('resume');
      await t.tap(key('slide-undo'));
      await t.pumpAndSettle();
      expect(
        SlideBoard.restore(mode, store.peek()?['board'])!.cells,
        sample.cells,
      );
      expect(store.peek()?['undo'], isNull);
      expect(t.takeException(), isNull);
    },
  );
}

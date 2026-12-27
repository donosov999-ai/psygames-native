import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_layout/course.dart';
import 'package:psygames_flutter/games/card_layout/model.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/letter_tiles.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/course_controls.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PentominoLetterTiles.load);
  for (final goal in PlacementGoal.values.where(
    (goal) => goal != PlacementGoal.alphabet,
  )) {
    test('$goal has distinct layouts with a legal solution', () {
      final levels = placementCourse[goal]!;
      expect(levels.length, goal == PlacementGoal.diogen ? 22 : 10);
      final layouts = <Object>{};
      for (final (index, level) in levels.indexed) {
        final puzzle = level.puzzle;
        expect(
          layouts.add((
            puzzle.width,
            puzzle.height,
            [
              puzzle.pieces,
              puzzle.target,
              puzzle.blocked,
              puzzle.rowTargets,
              puzzle.columnTargets,
              puzzle.diagonalTargets,
              puzzle.antiDiagonalTargets,
              puzzle.halfDistances,
              puzzle.weights,
              puzzle.endpoints,
              puzzle.letters,
            ].toString(),
          )),
          isTrue,
          reason: 'duplicate $goal level ${index + 1}',
        );
        var board = PlacementBoard(puzzle);
        for (final (piece, move) in level.solution.indexed) {
          final next = board.place(
            piece,
            move.cell,
            turns: move.turns,
            mirror: move.mirror,
          );
          expect(
            next,
            isNotNull,
            reason: '$goal level ${index + 1} piece $piece',
          );
          board = next!;
        }
        expect(board.solved, isTrue, reason: '$goal level ${index + 1}');
      }
    });
  }

  for (final mode in cardLayoutCourse.keys) {
    test('$mode has ten distinct deals with a legal solution', () {
      final levels = cardLayoutCourse[mode]!;
      expect(levels.length, 10);
      final deals = <Object>{};
      for (final (index, level) in levels.indexed) {
        final puzzle = level.puzzle;
        if (mode != CardLayoutMode.patience) {
          expect(puzzle.deck.toSet(), hasLength(puzzle.deck.length));
        }
        expect(
          deals.add((
            puzzle.width,
            puzzle.height,
            [
              puzzle.open,
              puzzle.visibleRows,
              puzzle.visibleColumns,
              puzzle.suitClues,
              puzzle.rankClues,
              puzzle.rowRanks,
              puzzle.columnSuits,
              puzzle.hands,
              puzzle.deck,
            ].toString(),
          )),
          isTrue,
          reason: 'duplicate $mode level ${index + 1}',
        );
        var board = CardLayoutBoard(puzzle);
        for (final move in level.solution.entries) {
          board = board.put(move.key, move.value)!;
        }
        expect(board.solved, isTrue, reason: '$mode level ${index + 1}');
      }
    });
  }

  test(
    'letter shapes reject contact, overlap and reflection on new level 10',
    () {
      final level = placementCourse[PlacementGoal.diogen]![9];
      final first = PlacementBoard(level.puzzle).place(0, const Cell(0, 0))!;
      expect(first.place(1, const Cell(3, 0)), isNull);
      expect(first.place(1, const Cell(0, 0)), isNull);
      expect(first.place(1, const Cell(5, 0), mirror: true), isNull);
      expect(first.place(1, const Cell(5, 0)), isNotNull);
    },
  );

  test('bonus boards are separate and ordered by piece count', () {
    final levels = placementCourse[PlacementGoal.diogen]!;
    expect(levels[20].caption, 'ODV999');
    expect(levels[20].puzzle.pieces, hasLength(6));
    expect(levels[21].caption, 'PSYGAMES');
    expect(levels[21].puzzle.pieces, hasLength(8));
  });

  setUpAll(() async => L.load('ru'));

  testWidgets(
    'the play area centers tall layouts and scrolls on short screens',
    (tester) async {
      const field = Key('field');
      const child = Key('content');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                key: field,
                width: 280,
                height: 400,
                child: SortingCourseField(
                  height: 400,
                  maxWidth: 280,
                  header: SizedBox(height: 74),
                  board: SizedBox(key: child, width: 200, height: 120),
                  controls: SizedBox(height: 20),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getCenter(find.byKey(field)),
        tester.getCenter(find.byKey(child)),
      );

      const finish = Key('finish');
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 280,
                height: 140,
                child: SortingCourseField(
                  height: 140,
                  maxWidth: 280,
                  header: SizedBox.shrink(),
                  controls: SizedBox.shrink(),
                  board: Column(
                    children: [
                      SizedBox(height: 500),
                      SizedBox(key: finish, height: 40, width: 40),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.byKey(finish));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.byKey(finish)).dy, closeTo(362, 2));
    },
  );

  testWidgets(
    'a solved first level saves the next board through the shared ladder',
    (tester) async {
      await tester.runAsync(PentominoLetterTiles.load);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: PentominoScreen(state: state)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      await tester.tap(find.byKey(const Key('sorting-ranked-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pento-cell-0-1')));
      await tester.pumpAndSettle();
      expect(LevelLadder.current?.level, 2);
      expect(LevelLadder.current?.maxLevel, 10);
      expect(await SharedLevelStore(state).readStars('pentomino'), {1: 3});
      expect(find.byKey(const Key('sorting-course-next')), findsNothing);
    },
  );
}

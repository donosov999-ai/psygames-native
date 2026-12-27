import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_layout/model.dart';
import 'package:psygames_flutter/games/card_layout/screen.dart';
import 'package:psygames_flutter/games/card_layout/snake.dart';
import 'package:psygames_flutter/games/pentomino/alphabet.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ten weighted snake puzzles have a legal closed loop', () {
    expect(cardSnakeCourse, hasLength(10));
    final fingerprints = <Object>{};
    for (final (i, level) in cardSnakeCourse.indexed) {
      expect(
        fingerprints.add((
          level.width,
          level.height,
          '${level.rows}${level.columns}',
        )),
        isTrue,
      );
      var board = level.start();
      expect(board.solved, isFalse);
      for (final move in level.solution.skip(level.givens)) {
        final next = board.place(move);
        expect(next, isNotNull, reason: 'snake level ${i + 1}: $move');
        board = next!;
      }
      expect(board.solved, isTrue, reason: 'snake level ${i + 1}');
    }
  });

  test('snake counts a parallel two-cell card once and rejects overlap and a second joker', () {
    final level = cardSnakeCourse.first;
    const move = (cell: SnakeCell(0, 0), card: snakeJoker, vertical: false);
    final board = CardSnakeBoard(level).place(move)!;
    expect(board.line(0, row: true), (cells: 2, weight: 14));
    expect(board.line(0, row: false), (cells: 1, weight: 14));
    expect(
      board.place((
        cell: const SnakeCell(2, 1),
        card: snakeJoker,
        vertical: false,
      )),
      isNull,
    );
    expect(
      board.place((
        cell: const SnakeCell(1, 0),
        card: (rank: 14, suit: 1),
        vertical: true,
      )),
      isNull,
    );
  });

  test(
    'the snake requires one loop and the joker’s neighbors share a suit',
    () {
      CardSnakeBoard withClues(List<SnakeMove> moves, int width, int height) {
        final sample = CardSnakeLevel(width, height, [], [], moves, 0);
        final board = CardSnakeBoard(sample, moves);
        return CardSnakeBoard(
          CardSnakeLevel(
            width,
            height,
            [for (var i = 0; i < height; i++) board.line(i, row: true)],
            [for (var i = 0; i < width; i++) board.line(i, row: false)],
            moves,
            0,
          ),
          moves,
        );
      }

      final original = cardSnakeCourse.first.solution;
      final loops = [
        ...original,
        for (final move in original)
          (
            cell: move.cell + const SnakeCell(5, 0),
            card: move.card == snakeJoker ? (rank: 14, suit: 4) : move.card,
            vertical: move.vertical,
          ),
      ];
      expect(withClues(loops, 10, 4).solved, isFalse);
      final changed = [...original];
      changed[1] = (
        cell: original[1].cell,
        vertical: original[1].vertical,
        card: (
          rank: original[1].card.rank,
          suit: original.last.card.suit % 4 + 1,
        ),
      );
      expect(withClues(changed, 4, 4).solved, isFalse);
    },
  );

  test(
    'ten alphabet puzzles have legal strokes, including four six-letter boards',
    () {
      expect(alphabetCourse, hasLength(10));
      expect(alphabetCourse.last.rows, hasLength(4));
      expect(alphabetCourse.last.perBoard, 6);
      expect(alphabetCourse.last.palette, hasLength(26));
      final fingerprints = <Object>{};
      for (final (i, level) in alphabetCourse.indexed) {
        expect(
          fingerprints.add((
            level.width,
            level.height,
            '${level.palette}${level.rows}${level.columns}',
          )),
          isTrue,
        );
        var board = level.start();
        for (final move in level.solution.skip(level.givens)) {
          final next = board.place(move);
          expect(next, isNotNull, reason: 'alphabet level ${i + 1}: $move');
          board = next!;
        }
        expect(board.solved, isTrue, reason: 'alphabet level ${i + 1}');
      }
    },
  );

  test('alphabet uses mid-cell crossings and forbids touching or repeating across grids', () {
    const level = AlphabetLevel(6, 6, 3, ['L', 'I'], [[], []], [[], []], [], 0);
    const letter = (letter: 'L', board: 0, origin: Cell(0, 0));
    final board = level.start().place(letter)!;
    expect(board.projections(0, rows: true), [1, 1, 1, 0, 0, 0]);
    expect(board.projections(0, rows: false), [1, 1, 0, 0, 0, 0]);
    expect(
      board.place((letter: 'L', board: 1, origin: const Cell(1, 1))),
      isNull,
    );
    expect(
      board.place((letter: 'I', board: 0, origin: const Cell(2, 3))),
      isNull,
    );
    expect(
      board.place((letter: 'I', board: 0, origin: const Cell(3, 3))),
      isNotNull,
    );
    expect(board.remove(letter)!.moves, isEmpty);
  });

  setUpAll(() async => L.load('ru'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> start(WidgetTester t) async {
    await t.tap(find.byKey(const Key('sorting-ranked-start')));
    await t.pumpAndSettle();
  }

  Future<void> select<T>(WidgetTester tester, T value, String label) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    final menu = find.byType(DropdownButton<T>);
    await tester.ensureVisible(menu);
    await tester.tap(menu.hitTestable());
    await tester.pumpAndSettle();
    final items = find.text(L.t(label));
    if (items.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        items,
        120,
        scrollable: find.byType(Scrollable).last,
      );
    }
    final item = items.last;
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<T>>(menu).value, value);
  }

  testWidgets('card mode menu opens the snake, places a domino and undoes it', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: CardLayoutScreen()));
    await select(t, CardLayoutMode.snake, 'layoutSnake');
    await start(t);
    final chip = find.byKey(const ValueKey('snake-card-11-1'));
    await t.ensureVisible(chip);
    await t.tap(chip);
    await t.pump();
    final cell = find.byKey(const ValueKey('snake-cell-0-3'));
    await t.ensureVisible(cell);
    await t.tap(cell);
    await t.pump();
    expect(
      find.descendant(of: cell, matching: find.text('J♠')),
      findsOneWidget,
    );
    final undo = find.byTooltip(L.t('btn_undo'));
    await t.ensureVisible(undo);
    await t.tap(undo);
    await t.pump();
    expect(find.descendant(of: cell, matching: find.text('J♠')), findsNothing);
  });

  testWidgets(
    'placement mode menu opens the alphabet and switches sheets on level ten',
    (t) async {
      final state = await SharedState.open();
      final ladder = LevelLadder(
        gameId: pentominoLevelKey(PlacementGoal.alphabet),
        store: SharedLevelStore(state),
        maxLevel: 10,
      );
      await ladder.load();
      await ladder.pick(10);
      await t.pumpWidget(MaterialApp(home: PentominoScreen(state: state)));
      await select(t, PlacementGoal.alphabet, 'pentoAlphabet');
      expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
      await start(t);
      final fourth = find.byKey(const ValueKey('alphabet-sheet-3'));
      await t.ensureVisible(fourth);
      await t.tap(fourth);
      await t.pump();
      expect(t.widget<ChoiceChip>(fourth).selected, isTrue);
      expect(find.byKey(const ValueKey('alphabet-cell-0-0')), findsOneWidget);
    },
  );
}

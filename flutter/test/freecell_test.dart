import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/freecell/deals.dart';
import 'package:psygames_flutter/games/freecell/model.dart';
import 'package:psygames_flutter/games/freecell/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  test('ten distinct full classic-format FreeCell deals', () {
    expect(freeCellDeals, hasLength(10));
    expect(freeCellDeals.map((d) => d.toString()).toSet(), hasLength(10));
    for (final deal in freeCellDeals) {
      expect(deal.map((pile) => pile.length), [7, 7, 7, 7, 6, 6, 6, 6]);
      expect(deal.expand((pile) => pile).toSet(), {
        for (var i = 0; i < 52; i++) i,
      });
    }
  });

  for (final (index, solution) in freeCellWitnesses.indexed) {
    test('full deal ${index + 1} has a legal 52-card finish', () {
      var board = FreeCell.deal(index + 1);
      expect(board.bases, [0, 0, 0, 0]);
      expect(board.cells, List.filled(4, null));
      for (final (step, code) in solution.indexed) {
        final move = FreeCell.decode(code);
        expect(FreeCell.encode(move), code);
        expect(board.canMove(move), isTrue, reason: 'step ${step + 1}');
        board = board.play(move)!;
      }
      expect(board.won, isTrue);
      expect(board.homeCount, 52);
    });
  }

  test(
    'capacity excludes the destination empty column and counts free cells',
    () {
      var board = FreeCell.deal(1);
      expect(board.sequenceCapacity(0), 5);
      final move = (from: 0, count: 1, to: 8);
      board = board.play(move)!;
      expect(board.sequenceCapacity(0), 4);
      expect(board.canMove((from: 1, count: 1, to: 8)), isFalse);
      expect(board.canMove((from: 8, count: 2, to: 1)), isFalse);
      expect(board.canMove((from: 12, count: 1, to: 1)), isFalse);
      expect(FreeCell.follows(1, 2), isFalse);
      expect(FreeCell.follows(1, 15), isTrue);
      var before = FreeCell.deal(1);
      for (final code in freeCellWitnesses.first) {
        final empty = before.columns.indexWhere((pile) => pile.isEmpty);
        if (empty >= 0) {
          final occupied = before.columns.indexWhere((pile) => pile.isNotEmpty);
          expect(
            before.sequenceCapacity(occupied),
            2 * before.sequenceCapacity(empty),
          );
          return;
        }
        before = before.play(FreeCell.decode(code))!;
      }
      fail('No empty column in witness');
    },
  );

  test('FreeCell query resolves independently of the original route', () {
    expect(HybridApp.routeOf('$freeCellRoute&auto=1'), freeCellRoute);
    expect(HybridApp.routeOf('/games/card-solitaire'), '/games/card-solitaire');
  });

  testWidgets('park a card, resume, and undo at 320px', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    GamePreset.set({'auto': '1'});
    addTearDown(GamePreset.clear);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final resume = ResumeStore(state, freeCellId, 1);
    Future<void> open() async {
      LevelLadder.newScreen();
      await t.pumpWidget(MaterialApp(home: FreeCellScreen(state: state)));
      await t.pumpAndSettle();
    }

    await open();
    final card = FreeCell.deal(1).columns[0].last;
    await t.tap(find.byKey(ValueKey('freecell-card-$card')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('freecell-target-8')));
    await t.pumpAndSettle();
    expect(resume.peek()?['moves'], [8]);
    await t.pumpWidget(const SizedBox.shrink());
    await open();
    expect(
      find.descendant(
        of: find.byKey(const Key('freecell-target-8')),
        matching: find.byKey(ValueKey('freecell-card-$card')),
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('freecell-undo')).hitTestable());
    await t.pumpAndSettle();
    expect(resume.peek()?['moves'], isEmpty);
    expect(t.takeException(), isNull);
  });
}

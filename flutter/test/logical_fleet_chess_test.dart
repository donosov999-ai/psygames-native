import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

FleetCell cell(int row, int column) => (row: row, column: column);

// Reference benchmark witnesses in rotated/reflected coordinates. The game
// itself starts from a blank board and checks any placement against the rules.
final minimum = <FleetCell, int>{
  cell(0, 1): FleetChessPiece.queen.ink,
  cell(2, 6): FleetChessPiece.rook.ink,
  cell(5, 4): FleetChessPiece.king.ink,
  cell(5, 0): FleetChessPiece.knight.ink,
};
final maximum = <FleetCell, int>{
  for (final source in [0, 3, 4, 7, 8, 15, 40, 47, 48, 51, 52, 55, 56, 63])
    cell(7 - source ~/ 8, source % 8): FleetChessPiece.knight.ink,
};

Map<FleetCell, int> filled(FleetPuzzle puzzle, Map<FleetCell, int> pieces) {
  final underAttack = puzzle.attacked(pieces);
  return {
    ...pieces,
    for (final square in puzzle.allCells)
      if (!pieces.containsKey(square) && !underAttack.contains(square))
        square: 1,
  };
}

void main() {
  test('both benchmark goals require a legal complete fleet and peace between pieces', () {
    final few = FleetPuzzle.chess(FleetChessGoal.minimum);
    final many = FleetPuzzle.chess(FleetChessGoal.maximum);
    final small = filled(few, minimum);
    final large = filled(many, maximum);
    expect(small.values.where((ink) => ink == 1), hasLength(20));
    expect(large.values.where((ink) => ink == 1), hasLength(20));
    expect(few.solved(small), isTrue);
    expect(many.solved(large), isTrue);
    expect(few.solved(large), isFalse);
    expect(many.solved(small), isFalse);
    expect(few.solved({...small}..remove(cell(1, 3))), isFalse);
    expect(few.solved({...small, cell(0, 2): 1}), isFalse);
    expect(
      few.solved({...small, cell(2, 6): FleetChessPiece.queen.ink}),
      isFalse,
    );
  });

  test('slider rays stop at occupied cells and knights jump', () {
    final board = FleetPuzzle.chess(FleetChessGoal.minimum);
    final attacked = board.attacked({
      cell(0, 0): FleetChessPiece.rook.ink,
      cell(0, 2): 1,
      cell(4, 4): FleetChessPiece.knight.ink,
    });
    expect(attacked, contains(cell(0, 2)));
    expect(attacked, isNot(contains(cell(0, 3))));
    expect(attacked, contains(cell(3, 2)));
    expect(attacked, isNot(contains(cell(3, 3))));
    expect(FleetChessPiece.bishop.threatens(cell(0, 0), cell(3, 3)), isTrue);
    expect(FleetChessPiece.bishop.threatens(cell(0, 0), cell(0, 3)), isFalse);
  });

  test(
    'round saves and restores chess ink while classic ink remains limited',
    () {
      final chess = FleetPuzzle.chess(FleetChessGoal.minimum);
      final round = FleetRound(chess);
      round.mark(cell(0, 0), FleetChessPiece.bishop.ink);
      final saved = FleetRound(chess, saved: round.cells);
      expect(saved.positions[cell(0, 0)], FleetChessPiece.bishop.ink);
      saved.mark(cell(0, 0), FleetChessPiece.bishop.ink);
      expect(saved.positions, isEmpty);
      final classic = FleetRound(
        FleetPuzzle(
          mode: FleetMode.classic,
          side: 2,
          authored: [FleetShip.line(1, 0, 0, 1)],
        ),
      );
      classic.mark(cell(0, 0), FleetChessPiece.bishop.ink);
      expect(classic.positions, isEmpty);
    },
  );

  testWidgets(
    'from fleet mode selection to the minimum goal and maximum board',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(414, 896);
      addTearDown(tester.view.reset);
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(home: LogicalFleetScreen(state: state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<FleetMode>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chess fleet').last);
      await tester.pumpAndSettle();

      Future<void> tapKey(String key) async {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final board = FleetPuzzle.chess(FleetChessGoal.minimum);
      final positions = filled(board, minimum);
      for (final entry in positions.entries.where(
        (entry) => entry.value == 1,
      )) {
        await tapKey('fleet-${entry.key.row}-${entry.key.column}');
      }
      for (final entry in minimum.entries) {
        final piece = FleetChessPiece.fromInk(entry.value)!;
        await tapKey('fleet-chess-${piece.name}');
        await tapKey('fleet-${entry.key.row}-${entry.key.column}');
      }
      expect(find.text('Fleet found · 1/2'), findsOneWidget);
      final next = find.byKey(const Key('level-result-next'));
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Maximum · Pieces: 0/14'), findsOneWidget);
    },
  );
}

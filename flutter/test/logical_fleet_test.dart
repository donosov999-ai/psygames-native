import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<FleetCell, int> position(List<String> rows) => {
  for (final (row, line) in rows.indexed)
    for (var column = 0; column < line.length; column++)
      if (line[column] != '.')
        (row: row, column: column): int.parse(line[column]),
};

void main() {
  const standard = ['111..1', '.....1', '......', '.1..1.', '.1....', '.....1'];
  const large = [
    '1111...1',
    '.......1',
    '.1......',
    '.1..11..',
    '.1......',
    '.....1..',
    '.1......',
    '.......1',
  ];
  const doubleFleet = [
    '111.2..',
    '....2..',
    '....2.1',
    '.22...1',
    '.......',
    '1......',
    '.....2.',
  ];
  const colored = [
    '1..2.3.',
    '.12.3..',
    '.213...',
    '......2',
    '333...2',
    '......2',
    '....111',
  ];
  const boarding = [
    '111....',
    '..2....',
    '..2....',
    '112....',
    '2......',
    '2......',
    '.....12',
  ];
  const aiming = ['11..11', '......', '1.....', '......', '1.11.1', '......'];
  const aimingLarge = [
    '111..111',
    '........',
    '...1....',
    '...1....',
    '11...11.',
    '........',
    '...1....',
    '...1....',
  ];
  const aimingHeadings = [
    {
      (row: 0, column: 1): FleetHeading.right,
      (row: 0, column: 4): FleetHeading.left,
      (row: 2, column: 0): FleetHeading.down,
      (row: 4, column: 0): FleetHeading.up,
      (row: 4, column: 3): FleetHeading.right,
      (row: 4, column: 5): FleetHeading.left,
    },
    {
      (row: 0, column: 2): FleetHeading.right,
      (row: 0, column: 5): FleetHeading.left,
      (row: 4, column: 1): FleetHeading.right,
      (row: 4, column: 5): FleetHeading.left,
      (row: 3, column: 3): FleetHeading.down,
      (row: 6, column: 3): FleetHeading.up,
    },
  ];
  const solutions = {
    FleetMode.classic: [standard, large],
    FleetMode.japanese: [standard, large],
    FleetMode.doubleFleet: [doubleFleet],
    FleetMode.colored: [colored],
    FleetMode.boarding: [boarding],
    FleetMode.distance: [standard],
    FleetMode.aiming: [aiming, aimingLarge],
  };

  for (final mode in solutions.keys) {
    test('${mode.id}: the original deals accept a complete solution', () {
      for (final (i, puzzle) in fleetDeals(mode).indexed) {
        final board = position(solutions[mode]![i]);
        final headings = mode == FleetMode.aiming
            ? aimingHeadings[i]
            : <FleetCell, FleetHeading>{};
        expect(
          puzzle.solved(board, headings: headings),
          isTrue,
          reason: 'deal $i',
        );
        board.remove(board.keys.first);
        expect(puzzle.solved(board, headings: headings), isFalse);
      }
    });
  }

  test(
    'aiming requires player arrows, one outward bow and one inbound target',
    () {
      final source = fleetDeals(FleetMode.aiming).first;
      final board = position(aiming);
      final headings = aimingHeadings.first;
      expect(source.solved(board), isFalse, reason: 'all hulls, no arrows');
      expect(source.solved(board, headings: headings), isTrue);
      expect(
        source.solved(
          board,
          headings: {...headings, (row: 4, column: 0): FleetHeading.right},
        ),
        isFalse,
        reason: 'two boats target the same ship',
      );
      expect(
        source.solved(
          board,
          headings: {...headings, (row: 0, column: 1): FleetHeading.down},
        ),
        isFalse,
        reason: 'a horizontal hull cannot aim down',
      );
      final saved = List<int>.generate(
        36,
        (i) => board[(row: i ~/ 6, column: i % 6)] ?? 0,
      );
      final round = FleetRound(source, saved: saved, directions: headings);
      expect(round.solved, isTrue);
      round.mark((row: 0, column: 1), 0);
      expect(round.headingAt((row: 0, column: 1)), isNull);
      expect(round.solved, isFalse);
    },
  );

  test('reconstruction uses every whole photo with rotations only', () {
    final puzzle = fleetDeals(FleetMode.reconstruction).first;
    final round = FleetRound(puzzle);
    expect(round.placePhoto(0, (row: 2, column: 3), 1), isFalse);
    expect(round.placePhoto(1, (row: 1, column: 0), 1), isFalse);
    const placements = [
      (0, 2, 3, 0),
      (1, 0, 0, 1),
      (2, 4, 3, 1),
      (3, 4, 0, 1),
      (4, 2, 0, 1),
      (5, 0, 3, 0),
    ];
    for (final (photo, row, col, turns) in placements) {
      expect(round.placePhoto(photo, (row: row, column: col), turns), isTrue);
    }
    expect(round.solved, isTrue);
    round.removePhoto(1);
    expect(round.placePhoto(1, (row: 2, column: 0), 1), isFalse);
    expect(round.solved, isFalse);
    final restored = FleetRound(puzzle, photos: round.photoPlacements);
    expect(restored.photoPlacements.length, 5);
    expect(restored.placePhoto(1, (row: 0, column: 0), 1), isTrue);
    expect(restored.solved, isTrue);
  });

  test('Japanese edge numbers encode water groups in order', () {
    final puzzle = fleetDeals(FleetMode.japanese).first;
    expect(puzzle.clue(0, column: false), [2]);
    expect(puzzle.clue(3, column: false), [1, 2, 1]);
    expect(puzzle.clue(2, column: false), [6]);
  });

  test(
    'fixed water and ship cells cannot be edited or overwritten by a save',
    () {
      final puzzle = fleetDeals(FleetMode.classic).first;
      final round = FleetRound(puzzle, saved: List.filled(36, 77));
      for (final e in puzzle.given.entries) {
        final before = e.value == 0 ? round.water : e.value;
        expect(round.cells[round.index(e.key)], before);
        round.mark(e.key, 0);
        expect(round.cells[round.index(e.key)], before);
      }
    },
  );

  testWidgets('marks persist independently for two modes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    Widget game() => MaterialApp(home: LogicalFleetScreen(state: state));
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    final target = find.byKey(const ValueKey('fleet-0-0'));
    final hull = find.byKey(const ValueKey('fleet-hull-0-0'));
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.descendant(of: target, matching: hull), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<FleetMode>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Distances').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: target, matching: find.text('A')), findsNothing);
    expect(hull, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(game());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: target, matching: hull), findsOneWidget);
  });
}

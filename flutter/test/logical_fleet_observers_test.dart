import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const down = FleetHeading.down;
const right = FleetHeading.right;

const starter = [
  (0, 1, down, 3),
  (0, 3, down, 2),
  (2, 2, right, 2),
  (0, 2, right, 1),
  (1, 2, right, 1),
];

const full = [
  (2, 3, down, 4),
  (2, 6, down, 3),
  (6, 4, right, 3),
  (1, 2, right, 2),
  (1, 4, down, 2),
  (3, 5, down, 2),
  (3, 4, right, 1),
  (2, 2, right, 1),
  (4, 2, right, 1),
  (3, 2, right, 1),
];

ObservedShip ship(int r, int c, FleetHeading heading, int length) =>
    ObservedShip((row: r, column: c), heading, length);

FleetPuzzle board(int index) => fleetDeals(FleetMode.observers)[index];

void main() {
  test('complete training fleet reaches the proved minimum; a worse legal fleet loses', () {
    final fleet = ObserverFleet(board(0));
    for (final (row, column, heading, length) in starter) {
      expect(fleet.place(ship(row, column, heading, length)), isTrue);
    }
    expect(fleet.ships.length, 5);
    expect(fleet.score, 10);
    expect(fleet.solved, isTrue);

    fleet.removeAt((row: 1, column: 2));
    expect(fleet.solved, isFalse);
    expect(fleet.place(ship(4, 4, right, 1)), isTrue);
    expect(fleet.ships.length, 5);
    expect(fleet.score, greaterThan(10));
    expect(fleet.solved, isFalse);
  });

  test('full standard fleet can reach the target with three observers', () {
    final round = FleetRound(
      board(1),
      observedShips: [
        for (final (row, column, heading, length) in full)
          ship(row, column, heading, length),
      ],
    );
    expect(round.observerFleet!.ships.length, 10);
    expect(round.observerFleet!.score, 11);
    expect(round.solved, isTrue);
  });

  test('shared intersections and observer points are forbidden, adjacent ends are distinct', () {
    final fleet = ObserverFleet(board(0));
    expect(fleet.place(ship(1, 0, right, 3)), isTrue);
    expect(fleet.place(ship(0, 1, down, 2)), isFalse);
    expect(fleet.place(ship(0, 4, right, 1)), isFalse);
    expect(fleet.place(ship(4, 4, down, 2)), isFalse);
    expect(fleet.place(ship(1, 3, right, 2)), isTrue);
    expect(fleet.shipAt((row: 1, column: 2))!.length, 3);
    expect(fleet.shipAt((row: 1, column: 3))!.length, 2);
  });

  test(
    'nearer points and interiors block rays at slopes other than 45 degrees',
    () {
      const observer = (row: 0, column: 0);
      final fleet = ObserverFleet(
        FleetPuzzle.observers(
          side: 6,
          lengths: const [1, 1, 1, 2],
          observers: const [observer],
          target: 10,
        ),
      );
      expect(fleet.place(ship(1, 0, right, 2)), isTrue);
      expect(fleet.place(ship(3, 2, right, 1)), isTrue);
      expect(fleet.place(ship(1, 2, right, 1)), isTrue);
      expect(fleet.place(ship(2, 4, right, 1)), isTrue);
      expect(fleet.visible(observer), {
        (row: 1, column: 0),
        (row: 1, column: 1),
        (row: 1, column: 2),
      });
      fleet.removeAt((row: 1, column: 0));
      expect(fleet.visible(observer), contains((row: 3, column: 2)));
      expect(fleet.visible(observer), isNot(contains((row: 2, column: 4))));
    },
  );

  testWidgets(
    'enters Observer mode, solves the training fleet and restores it',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(414, 896);
      addTearDown(tester.view.reset);
      await tester.runAsync(() => L.load('en'));
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      Future<void> enter() async {
        await tester.pumpWidget(
          MaterialApp(home: LogicalFleetScreen(state: state)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<FleetMode>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Observers').last);
        await tester.pumpAndSettle();
      }

      Future<void> tapKey(String key) async {
        final finder = find.byKey(ValueKey(key));
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await enter();
      for (final (r, c, heading, length) in starter) {
        await tapKey('observer-length-$length');
        await tapKey('observer-heading-${heading.name}');
        await tapKey('observer-point-$r-$c');
      }
      expect(find.text('Visible: 10  ·  Goal: ≤10'), findsOneWidget);
      expect(find.text('Fleet found · 1/2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await enter();
      expect(find.text('Fleet found · 1/2'), findsOneWidget);
      final next = find.byKey(const Key('level-result-next'));
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text('Visible: 0  ·  Goal: ≤11'), findsOneWidget);
    },
  );
}

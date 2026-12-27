import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';

Map<FleetCell, int> mark(List<FleetShip> ships) => {
  for (final ship in ships)
    for (final cell in ship.cells) cell: ship.color,
};

void main() {
  test(
    'classic rejects diagonal contact at the correct counts and lengths',
    () {
      final ships = [FleetShip.line(1, 0, 0, 1), FleetShip.line(1, 1, 1, 1)];
      final puzzle = FleetPuzzle(
        mode: FleetMode.classic,
        side: 4,
        authored: ships,
      );
      expect(puzzle.clue(0, column: false), [1]);
      expect(puzzle.clue(1, column: true), [1]);
      expect(puzzle.solved(mark(ships)), isFalse);
    },
  );

  test('classic edge counts alone do not allow the wrong fleet lengths', () {
    final puzzle = FleetPuzzle(
      mode: FleetMode.classic,
      side: 6,
      authored: [FleetShip.line(1, 0, 0, 2), FleetShip.line(1, 4, 3, 2)],
    );
    expect(
      puzzle.solved({
        (row: 0, column: 0): 1,
        (row: 0, column: 3): 1,
        (row: 4, column: 1): 1,
        (row: 4, column: 4): 1,
      }),
      isFalse,
    );
  });

  test(
    'double fleet rejects inter-fleet contact and separately checks colors',
    () {
      final adjacent = [FleetShip.line(1, 0, 0, 1), FleetShip.line(2, 1, 1, 1)];
      final blocked = FleetPuzzle(
        mode: FleetMode.doubleFleet,
        side: 4,
        authored: adjacent,
      );
      expect(blocked.solved(mark(adjacent)), isFalse);
      final apart = [FleetShip.line(1, 0, 0, 1), FleetShip.line(2, 2, 2, 1)];
      final puzzle = FleetPuzzle(
        mode: FleetMode.doubleFleet,
        side: 4,
        authored: apart,
      );
      expect(puzzle.clue(0, column: true), [1, 0]);
      expect(puzzle.solved(mark(apart)), isTrue);
      expect(
        puzzle.solved({(row: 0, column: 0): 2, (row: 2, column: 2): 1}),
        isFalse,
      );
    },
  );

  test('color allows neighbors of a different fleet but rejects bent ships and own contact', () {
    final valid = [
      FleetShip.line(1, 0, 0, 3, dr: 1),
      FleetShip.line(
        2,
        0,
        1,
        3,
        dr: 1,
      ), // Adjacent diagonals of different colors.
    ];
    expect(
      FleetPuzzle(
        mode: FleetMode.colored,
        side: 6,
        authored: valid,
      ).solved(mark(valid)),
      isTrue,
    );
    final bent = [
      FleetShip(1, const [
        (row: 0, column: 0),
        (row: 0, column: 1),
        (row: 1, column: 1),
      ]),
    ];
    expect(
      FleetPuzzle(
        mode: FleetMode.colored,
        side: 5,
        authored: bent,
      ).solved(mark(bent)),
      isFalse,
    );
    final contact = [FleetShip.line(1, 0, 0, 3), FleetShip.line(1, 1, 0, 3)];
    expect(
      FleetPuzzle(
        mode: FleetMode.colored,
        side: 5,
        authored: contact,
      ).solved(mark(contact)),
      isFalse,
    );
  });

  test('Japanese preserves ordered water groups rather than ship counts', () {
    final ships = [
      FleetShip.line(1, 0, 2, 1),
      FleetShip.line(1, 0, 4, 1),
      FleetShip.line(1, 4, 0, 1),
      FleetShip.line(1, 4, 2, 1),
    ];
    final puzzle = FleetPuzzle(
      mode: FleetMode.japanese,
      side: 5,
      authored: ships,
    );
    expect(puzzle.clue(0, column: false), [2, 1]);
    expect(puzzle.clue(4, column: false), [1, 2]);
    expect(puzzle.solved(mark(ships)), isTrue);
    final swapRows = {
      for (final entry in mark(ships).entries)
        (row: 4 - entry.key.row, column: entry.key.column): entry.value,
    };
    // Same number of ships and segments on every line, different water runs.
    expect(puzzle.solved(swapRows), isFalse);
  });

  test('boarding rejects two contact cells with a same-size trader', () {
    final ships = [FleetShip.line(1, 0, 0, 2), FleetShip.line(2, 1, 0, 2)];
    final puzzle = FleetPuzzle(
      mode: FleetMode.boarding,
      side: 4,
      authored: ships,
      crosses: const {(row: 0, column: 0)},
    );
    expect(puzzle.solved(mark(ships)), isFalse);
  });

  test(
    'distance requires exactly one orthogonal hit at the specified distance',
    () {
      final two = [FleetShip.line(1, 0, 2, 1), FleetShip.line(1, 2, 0, 1)];
      final one = [FleetShip.line(1, 0, 2, 1), FleetShip.line(1, 4, 4, 1)];
      final puzzle = FleetPuzzle(
        mode: FleetMode.distance,
        side: 5,
        authored: one,
        distances: const {(row: 2, column: 2): 2},
      );
      expect(puzzle.solved(mark(one)), isTrue);
      expect(puzzle.solved(mark(two)), isFalse);
      expect(
        puzzle.solved(
          mark([FleetShip.line(1, 0, 0, 1), FleetShip.line(1, 4, 4, 1)]),
        ),
        isFalse,
        reason: 'diagonal positions are not targets',
      );
    },
  );

  test('aiming rejects a nearest-target collision even if farther ships fit', () {
    final ships = [
      FleetShip.line(1, 0, 0, 1),
      FleetShip.line(1, 0, 2, 1),
      FleetShip.line(1, 0, 4, 1),
    ];
    final puzzle = FleetPuzzle(
      mode: FleetMode.aiming,
      side: 5,
      authored: ships,
    );
    // The rightmost bow cannot skip the middle vessel and target the far left.
    expect(
      puzzle.solved(
        mark(ships),
        headings: const {
          (row: 0, column: 0): FleetHeading.right,
          (row: 0, column: 2): FleetHeading.right,
          (row: 0, column: 4): FleetHeading.left,
        },
      ),
      isFalse,
    );
  });

  test('reconstruction rotates asymmetrical photos without reflection', () {
    const photo = FleetPhoto('B', ['100', '011']);
    expect(photo.atTurns(1), ['01', '10', '10']);
    expect(photo.atTurns(2), ['110', '001']);
    expect(photo.atTurns(3), ['01', '01', '10']);
    expect(photo.atTurns(4), photo.rows);
    expect([
      for (var turns = 0; turns < 4; turns++) photo.atTurns(turns).join('/'),
    ], isNot(contains('001/110')));
  });
}

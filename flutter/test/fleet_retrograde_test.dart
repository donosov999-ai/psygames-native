import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';

void main() {
  test(
    'accepts only the forced whole ship, not a plausible independent segment',
    () {
      final puzzle = fleetDeals(FleetMode.retrograde).first;
      final board = puzzle.retrograde!;
      const single = (row: 0, column: 4);
      const top = (row: 3, column: 2);
      const bottom = (row: 4, column: 2);
      expect(board.hasCompleteOutlines({single}), isTrue);
      expect(puzzle.solved({single: 1}), isFalse);
      expect(puzzle.solved({top: 1}), isFalse);
      expect(puzzle.solved({top: 1, bottom: 1}), isTrue);
      expect(puzzle.solved({top: 1, bottom: 1, single: 1}), isFalse);
    },
  );

  test(
    'each production board has several full fleets but only one shared ship',
    () {
      final deals = fleetDeals(FleetMode.retrograde);
      expect(deals, hasLength(10));
      for (final puzzle in deals) {
        final board = puzzle.retrograde!;
        expect(board.fullFleetCount, greaterThan(1));
        expect(board.forcedShip.length, greaterThan(1));
        expect(
          puzzle.solved({for (final cell in board.forcedShip) cell: 1}),
          isTrue,
        );
      }
    },
  );
}

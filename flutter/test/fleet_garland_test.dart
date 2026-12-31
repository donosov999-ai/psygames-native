import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/garland.dart';
import 'package:psygames_flutter/games/logical_fleet/garland_deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void paint(FleetRound board, List<FleetShip> ships) {
  for (final ship in ships) {
    for (final cell in ship.cells) {
      board.mark(cell, 1);
    }
  }
}

void main() {
  test('pair route is registered independently of the two signal modes', () {
    expect(HybridApp.routeOf('$fleetGarlandRoute&lvl=2'), fleetGarlandRoute);
    expect(HybridApp.native[fleetGarlandRoute], isNotNull);
  });

  test('both fleets and eligible fixed-orientation garland are required', () {
    for (final deal in fleetGarlandDeals) {
      final round = FleetGarlandRound(deal);
      paint(round.lighthouse, deal.lighthouseShips);
      paint(round.minesweeper, deal.minesweeperShips);
      expect(round.lighthouse.solved, isTrue);
      expect(round.minesweeper.solved, isTrue);
      expect(round.solved, isFalse);
      expect(round.place((row: -1, column: 0)), isFalse);
      expect(round.place(deal.clues.keys.first), isFalse);

      final wins = <FleetCell>[];
      for (final cell in round.minesweeper.puzzle.allCells) {
        if (round.place(cell) && round.solved) wins.add(cell);
      }
      expect(wins, hasLength(1));
      expect(round.place(wins.single), isTrue);
      final overlay = round.overlay;
      final restored = FleetGarlandRound(
        deal,
        lamp: round.lighthouse.cells,
        radar: round.radarMarks,
        origin: round.origin,
        minesweeperActive: true,
      );
      expect(restored.active, restored.minesweeper);
      expect(restored.solved, isTrue);
      final numbered = overlay.entries
          .firstWhere((entry) => entry.value != null)
          .key;
      restored.minesweeper.mark(numbered, 1);
      expect(
        restored.minesweeper.cells[restored.minesweeper.index(numbered)],
        restored.minesweeper.water,
      );
      restored.remove();
      expect(restored.solved, isFalse);
      expect(restored.minesweeper.positions, round.minesweeper.positions);
      expect(
        restored.minesweeper.cells[restored.minesweeper.index(numbered)],
        0,
      );
    }
  });
}

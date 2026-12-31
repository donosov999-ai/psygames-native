import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/signal_clues.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  const clue = (row: 2, column: 2);
  const far = {(row: 2, column: 0), (row: 4, column: 2)};
  const near = {(row: 1, column: 1), (row: 1, column: 2)};

  test('lighthouse adds both axes and rejects diagonal touching', () {
    const signals = FleetSignalClues(lighthouses: {clue: 2});
    expect(signals.matches(far), isTrue);
    expect(signals.matches({...far, (row: 1, column: 1)}), isFalse);
    expect(signals.matches({...far, clue}), isFalse);
  });

  test('radar counts segments, not ships or distant axial cells', () {
    const signals = FleetSignalClues(minesweeper: {clue: 2});
    expect(signals.matches(near), isTrue);
    expect(signals.matches(far), isFalse);
    expect(signals.matches({...near, (row: 2, column: 0)}), isTrue);
  });

  test('win requires clue count, exact lengths and separated ships', () {
    const lamp = (row: 0, column: 0);
    const first = {(row: 0, column: 2): 1, (row: 0, column: 3): 1};
    final board = FleetPuzzle(
      mode: FleetMode.lighthouse,
      side: 5,
      authored: [FleetShip.line(1, 0, 2, 2), FleetShip.line(1, 3, 0, 1)],
      signals: const FleetSignalClues(lighthouses: {lamp: 2}),
    );
    expect(board.solved({...first, (row: 3, column: 1): 1}), isTrue);
    expect(board.solved({...first, (row: 3, column: 0): 1}), isFalse);
    expect(board.solved({...first, (row: 1, column: 4): 1}), isFalse);
    expect(
      board.solved({...first, (row: 2, column: 2): 1, (row: 2, column: 3): 1}),
      isFalse,
    );
  });

  for (final mode in [FleetMode.lighthouse, FleetMode.minesweeper]) {
    test('native route and frozen cells for ${mode.name}', () {
      expect(
        HybridApp.routeOf('/games/logical-fleet?mode=${mode.name}&lvl=2'),
        '/games/logical-fleet?mode=${mode.name}',
      );
      final deals = fleetDeals(mode);
      expect(deals.length, 3);
      for (final board in deals) {
        final round = FleetRound(board);
        final point =
            (mode == FleetMode.lighthouse
                    ? board.signals.lighthouses
                    : board.signals.minesweeper)
                .keys
                .first;
        expect(board.clue(0, column: false), isEmpty);
        expect(board.locked(point), isTrue);
        expect(round.cells[round.index(point)], round.water);
        round.mark(point, 1);
        expect(round.cells[round.index(point)], round.water);
        expect(round.solved, isFalse);
      }
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart';
import 'package:psygames_flutter/games/runner/klondike_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

Object exactKlondike(Klondike game) => [
  game.stock.map((card) => card.id).toList(),
  game.waste.map((card) => card.id).toList(),
  game.foundations,
  [
    for (final column in game.columns)
      [column.hidden, column.cards.map((card) => card.id).toList()],
  ],
];

int stageKlondike(KlondikeRoad run, KMove move) {
  if (move.isDraw) return KlondikeRoad.stockLane;
  run.selectSource(move.source!);
  return switch (move.target!) {
    ToColumn(:final column) => () {
      run.showPage(column ~/ KlondikeRoad.columnsPerPage);
      return 1 + column % KlondikeRoad.columnsPerPage;
    }(),
    ToFoundation() => KlondikeRoad.homeLane,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Klondike runner replays the entire first draw-one deal', () async {
    final run = await KlondikeRoad.load()
      ..resume();
    final raw = Klondike.deal(run.deal.seed, drawCount: run.deal.draw);
    final original = exactKlondike(raw);
    final solution = solveKlondike(raw);
    expect(solution.result, SolveResult.solved);
    expect(run.deal.draw, 1);
    expect(exactKlondike(run.game), original);
    expect(run.possible, 52);
    expect(run.game.stock.length, 24);
    run.showHint();
    expect(run.hint, isNotNull);
    expect(run.hints, 1);
    expect(exactKlondike(run.game), original);

    final wrong = [
      for (var from = 0; from < 7; from++)
        for (var to = 0; to < 7; to++)
          if (from != to)
            KMove(FromColumn(from, raw.columns[from].hidden), ToColumn(to)),
    ].firstWhere((move) => !raw.isLegal(move));
    final invalidLane = stageKlondike(run, wrong);
    expect(run.question!.answerMask! & (1 << invalidLane), 0);
    crossCounting(run, invalidLane);
    expect(run.selected, wrong.source);
    expect(run.mistakes, 1);
    expect(exactKlondike(run.game), original);
    for (var i = 0; i < 24; i++) {
      crossCounting(run, KlondikeRoad.stockLane);
    }
    expect(run.gates.first, KlondikeRoad.recycleSign);
    crossCounting(run, KlondikeRoad.stockLane);
    expect(run.game.stock.length, 24);
    expect(run.game.waste, isEmpty);
    run.undoMove();
    expect(run.game.stock, isEmpty);
    expect(run.game.waste.length, 24);
    run.restart();
    run.resume();
    expect(exactKlondike(run.game), original);

    var movedStack = false, openedCard = false;
    for (final move in solution.path) {
      final lane = stageKlondike(run, move);
      movedStack = movedStack || run.cargo.length > 1;
      final hiddenBefore = raw.columns.fold<int>(
        0,
        (sum, col) => sum + col.hidden,
      );
      expect(exactKlondike(run.game), exactKlondike(raw));
      raw.apply(move);
      crossCounting(run, lane);
      expect(exactKlondike(run.game), exactKlondike(raw));
      final hiddenAfter = raw.columns.fold<int>(
        0,
        (sum, col) => sum + col.hidden,
      );
      openedCard = openedCard || hiddenBefore > hiddenAfter;
    }
    expect(movedStack, isTrue);
    expect(openedCard, isTrue);
    expect(run.score, 52);
    expect(run.phase, RunnerPhase.passed);
  });
}

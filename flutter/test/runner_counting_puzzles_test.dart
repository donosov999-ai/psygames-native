import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/counter_road.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_native_route_board_test.dart' show ensureTestEngine, freshEngine;

void crossCounting(LanePilotRun run, int lane) {
  final row = run.road.nextRow;
  run.choose(lane);
  expect(run.road.nextRow, row);
  for (var i = 0; i < 240 && run.road.nextRow == row; i++) {
    run.advance(1 / 120);
  }
  expect(run.road.nextRow, row + 1);
}

List<int> tilesForTotal(CounterRoad run, {bool alternate = false}) {
  final numbers = run.deal.numbers;
  final matches = [
    for (var mask = 1; mask < (1 << numbers.length); mask++)
      if ([
            for (final (i, n) in numbers.indexed)
              if ((mask & (1 << i)) != 0) n,
          ].fold(0, (sum, n) => sum + n) ==
          run.deal.target)
        [
          for (var i = 0; i < numbers.length; i++)
            if ((mask & (1 << i)) != 0) i,
        ],
  ]..sort((a, b) => a.length.compareTo(b.length));
  expect(matches, isNotEmpty);
  if (alternate) {
    return matches.firstWhere(
      (cells) => cells.length != 2,
      orElse: () => matches.last,
    );
  }
  return matches.first;
}

/// Find the next safe action from the visible clues only. Chord whenever its
/// flag constraint is met, and use the difference of overlapping constraints
/// if no single clue settles the next cell.
(MinesRoadTool, int) visibleMineAction(MinesRoad run) {
  final constraints = <(Set<int>, int)>[];
  for (final entry in run.revealed.entries) {
    if (run.canSweep(entry.key)) return (MinesRoadTool.neighbours, entry.key);
    final adjacent = run.neighbours(entry.key);
    final unknown = adjacent.where(run.covered).toSet();
    if (unknown.isEmpty) continue;
    final remaining = entry.value - adjacent.where(run.flagged.contains).length;
    constraints.add((unknown, remaining));
  }
  constraints.add((
    {
      for (var i = 0; i < run.area; i++)
        if (run.covered(i)) i,
    },
    run.mineCount - run.flagged.length,
  ));
  for (final (cells, mines) in constraints) {
    if (cells.isEmpty) continue;
    if (mines == 0) return (MinesRoadTool.open, cells.first);
    if (mines == cells.length) return (MinesRoadTool.flag, cells.first);
  }
  for (final (outer, total) in constraints) {
    for (final (inner, part) in constraints) {
      if (outer.length <= inner.length || !outer.containsAll(inner)) continue;
      final rest = outer.difference(inner);
      if (total == part) return (MinesRoadTool.open, rest.first);
      if (total - part == rest.length) return (MinesRoadTool.flag, rest.first);
    }
  }
  throw StateError(
    'No next move from visible clues: ${run.revealed}, ${run.flagged}',
  );
}

(int, int) _feedback(List<int> proposal, List<int> candidate) {
  var exact = 0, total = 0;
  for (var i = 0; i < proposal.length; i++) {
    if (proposal[i] == candidate[i]) exact++;
  }
  final remaining = [...candidate];
  for (final color in proposal) {
    if (remaining.remove(color)) total++;
  }
  return (exact, total - exact);
}

List<int> nextPegProposal(GuessCodeRoad run) {
  if (run.attempts.isEmpty) return [1, 1, 2];
  for (var a = 1; a <= run.colorCount; a++) {
    for (var b = 1; b <= run.colorCount; b++) {
      for (var c = 1; c <= run.colorCount; c++) {
        final candidate = [a, b, c];
        if (run.attempts.every(
          (row) =>
              _feedback(row.colors, candidate) == (row.exact, row.misplaced),
        )) {
          return candidate;
        }
      }
    }
  }
  throw StateError('Inconsistent feedback from native peg game');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  for (final missed in [2, 3]) {
    test(
      'Sum uses ten original timed rounds and passes at eight hits ($missed missed)',
      () {
        final run = CounterRoad(174)..resume();
        expect((run.possible, run.goal, run.seconds), (10, 8, 15));
        run.pause();
        tickCounting(run, 3);
        expect(run.seconds, 15);
        run.resume();
        for (var round = 1; round <= 10; round++) {
          expect(run.round, round);
          expect(run.seconds, 15);
          if (round <= missed) {
            tickCounting(run, 14.9);
            run.selectRow(0);
            final before = run.road.nextRow;
            run.choose(1);
            tickCounting(run, .11);
            expect(run.feedback, CounterRoadFeedback.timeout);
            expect(run.road.nextRow, before);
            expect(run.aimedGate, isNull);
          } else {
            for (final i in tilesForTotal(
              run,
              alternate: round == missed + 1,
            )) {
              run.selectRow(i ~/ 3);
              crossCounting(run, i % 3);
            }
            expect(run.feedback, CounterRoadFeedback.hit);
          }
          tickCounting(run, .81);
        }
        expect(run.score, 10 - missed);
        expect(run.timeouts, missed);
        expect(
          run.phase,
          missed == 2 ? RunnerPhase.passed : RunnerPhase.missed,
        );
      },
    );
  }

  test(
    'Mines crosses to reveal, flag, unflag, chord and finish the native board',
    () async {
      final run = MinesRoad(
        await NativeRouteBoardRunner.loadTask(NativeRouteBoardKind.mines),
        freshEngine(),
      )..resume();
      void act(MinesRoadTool tool, int cell) {
        run.setTool(tool);
        run.selectBoardPoint(run.cellRect(cell).center);
        crossCounting(run, cell % 3);
      }

      expect((run.columns, run.rows, run.mineCount), (9, 9, 10));
      expect(run.revealed, isEmpty);
      act(MinesRoadTool.open, 40);
      expect(run.revealed[40], 0);
      final covered = List.generate(run.area, (i) => i).firstWhere(run.covered);
      act(MinesRoadTool.flag, covered);
      expect(run.flagged, contains(covered));
      act(MinesRoadTool.flag, covered);
      expect(run.flagged, isNot(contains(covered)));
      var swept = false;
      for (var i = 0; i < run.area * 2 && run.status == 0; i++) {
        final (tool, cell) = visibleMineAction(run);
        if (tool == MinesRoadTool.neighbours) swept = true;
        act(tool, cell);
      }
      expect(swept, isTrue);
      expect(run.status, 1);
      expect(run.score, 71);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'Guess submits only full rows, keeps held pegs and reports native feedback',
    () async {
      final run = GuessCodeRoad(
        await NativeRouteBoardRunner.loadTask(NativeRouteBoardKind.code),
        freshEngine(),
      )..resume();
      expect((run.colorCount, run.places, run.attemptLimit), (4, 3, 8));
      for (var row = 0; row < run.attemptLimit && run.status == 0; row++) {
        final proposal = nextPegProposal(run);
        for (final (slot, color) in proposal.indexed) {
          if (run.draft[slot] == color) continue;
          run.carryColor(color);
          crossCounting(run, slot);
        }
        expect(run.moves, row);
        expect(run.draft, proposal);
        if (row == 0) {
          run.setTool(CodeRoadTool.hold);
          crossCounting(run, 0);
          expect(run.holds, {0});
        }
        run.setTool(CodeRoadTool.send);
        crossCounting(run, 1);
        expect(run.moves, row + 1);
        expect(run.attempts.last.colors, proposal);
        if (row == 0 && run.status == 0) {
          expect(run.draft, [1, 0, 0]);
          expect(run.holds, {0});
        }
      }
      expect(run.status, 1);
      expect(run.attempts.last.exact, 3);
      expect(run.phase, RunnerPhase.passed);
    },
  );
}

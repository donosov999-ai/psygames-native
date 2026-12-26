import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/animal_queue/model.dart';
import 'package:psygames_flutter/games/kids_sort/model.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/sorting_task_roads.dart';
import 'package:psygames_flutter/games/tower_london/level_bank.dart';
import 'package:psygames_flutter/games/tower_london/puzzle.dart' show tolRoute;

import 'runner_counting_puzzles_test.dart' show crossCounting;

void move(LondonRoad road, int from, int to) {
  final state = road.board;
  road.selectPeg(from);
  expect(road.board, same(state));
  crossCounting(road, to);
}

int kidsBox(KidsSortTask task, KidsCard card) =>
    [0, 1].firstWhere((box) => task.check(card, box));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final laps in [0, 3]) {
    test(
      'London: five real target positions, per-session budget ($laps laps)',
      () async {
        final bank = await loadTowerLondonLevelBank();
        final run = LondonRoad(bank)..resume();
        final level = bank.byLevel(1);
        expect(run.rounds, 5);
        final initial = run.board.key;
        move(run, 0, 2);
        final before = run.board;
        run.selectPeg(0);
        expect(run.question!.answerMask! & (1 << 2), 0);
        crossCounting(run, 2);
        expect(run.board, same(before));
        expect(run.errors, 1);
        expect(run.source, isNull);
        run.undoMove();
        expect(run.board.key, initial);

        for (var round = 0; round < run.rounds; round++) {
          final puzzle = level.puzzles[round];
          expect(run.puzzle, same(puzzle));
          expect(run.board.key, puzzle.start.key);
          final plan = tolRoute(puzzle.start, puzzle.goal);
          expect(plan.length, puzzle.minMoves);
          if (round == 0) {
            final first = plan.first;
            for (var i = 0; i < laps; i++) {
              move(run, first.from, first.to);
              move(run, first.to, first.from);
            }
          }
          var source = puzzle.start;
          for (final step in plan) {
            source = source.move(step.from, step.to)!;
            move(run, step.from, step.to);
            expect(run.board.key, source.key);
          }
          if (round < run.rounds - 1) {
            expect(run.reviewing, isTrue);
            expect(run.inputUnlocked, isFalse);
            run.pause();
            run.advance(.65);
            expect(run.round, round + 1);
            run.resume();
            run.advance(.61);
            expect(run.reviewing, isFalse);
          }
        }
        expect((run.cleared, run.extra, run.errors), (5, laps * 2, 1));
        expect(run.phase, laps == 0 ? RunnerPhase.passed : RunnerPhase.missed);
      },
    );
  }

  test('Queue: only the original first-deal clues and order decide a move', () {
    const seed = 555;
    final original = generateQueue(1, Random(seed));
    final run = AnimalQueueRoad(seed)..resume();
    expect(run.game.animals, original.game.animals);
    expect(run.game.clues, original.game.clues);
    expect(run.possible, 3);
    crossCounting(run, (original.order.first + 1) % 3);
    expect(run.errors, 1);
    expect(run.game.queue, isEmpty);
    for (final (i, animal) in original.order.indexed) {
      crossCounting(run, animal);
      expect(run.game.queue, original.order.take(i + 1));
    }
    expect(run.game.clues.every((clue) => clue.holds(run.game.queue)), isTrue);
    expect(run.phase, RunnerPhase.passed);
  });

  for (final wrong in [1, 2]) {
    test(
      'Kids sort: a silent switch, original cards and per-phase pass ($wrong)',
      () {
        const seed = 616;
        final original = KidsSortSession(
          Random(seed),
          nCards: kidsCardsFor(1),
          phases: kidsPhasesFor(1),
        );
        final run = KidsSortRoad(seed)..resume();
        final signs = run.question!.choices;
        expect(run.possible, 12);
        expect(run.canAim(1), isFalse);
        for (final (phase, task) in original.phases.indexed) {
          for (final (index, card) in task.cards.indexed) {
            expect(run.card.toString(), card.toString());
            expect(run.question!.choices, signs);
            expect(run.question!.prompt, isEmpty);
            final asBefore = phase == 1 && index < wrong;
            final box = kidsBox(asBefore ? original.phase1 : task, card);
            final ok = original.answer(phase + 1, card, box);
            crossCounting(run, box * 2);
            expect(run.lastCorrect, ok);
            expect(run.session.phaseErrors, original.phaseErrors);
          }
        }
        expect(run.session.phaseErrors, [0, wrong]);
        expect(run.session.perseverative, wrong);
        expect(run.session.stars, original.stars);
        expect(run.phase, wrong == 1 ? RunnerPhase.passed : RunnerPhase.missed);
      },
    );
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/math_slider/bracket_extrema.dart';
import 'package:psygames_flutter/games/math_slider/equal_expression_strips.dart';
import 'package:psygames_flutter/games/math_slider/exact_arithmetic.dart';
import 'package:psygames_flutter/games/math_slider/exact_expression.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/math_sprint/practice_bank.dart';
import 'package:psygames_flutter/games/pattern/model.dart' as pattern;

void main() {
  test('each sprint bank serves all 12 exact, keypad-sized questions', () {
    const firstLevel = {
      'plus-minus': 1,
      'mult': 5,
      'div': 9,
      'chain': 13,
      'equation': 25,
    };
    expect(sprintPracticeBank.keys.toSet(), firstLevel.keys.toSet());
    for (final MapEntry(key: kind, value: start) in firstLevel.entries) {
      final served = <String>{};
      for (final level in [start, start + 2, start + 3]) {
        expect(sprintPracticeProblem(level, 0), isNull);
        expect(sprintPracticeProblem(level, 1), isNull);
        for (var answered = 2; answered <= 11; answered += 3) {
          final problem = sprintPracticeProblem(level, answered)!;
          String canonical(String s) => s
              .replaceAll(' ', '')
              .replaceAll('×', '*')
              .replaceAll('÷', '/')
              .replaceAll('−', '-');
          final display = canonical(problem.display);
          final answer = ExactNumber.integer(problem.answer);
          expect(problem.kind, kind);
          expect(
            problem.answer.toString().length,
            lessThanOrEqualTo(sprintMaxDigits),
          );
          expect(served.add(display), isTrue);
          if (kind == 'equation') {
            final parts = display.split(',');
            final [left, right] = parts.first.split('=');
            ExactNumber? substitute(int x) =>
                ExactExpression.evaluate(left.replaceAll('x', '*$x'));
            expect(substitute(problem.answer), ExactExpression.evaluate(right));
            expect(
              substitute(problem.answer + 1),
              isNot(ExactExpression.evaluate(right)),
            );
          } else {
            final expression = display.split('=').first;
            expect(ExactExpression.evaluate(expression), answer);
            expect(
              ExactExpression.evaluate(expression),
              isNot(ExactNumber.integer(problem.answer + 1)),
            );
          }
        }
      }
      expect(served, hasLength(12));
    }
    expect(sprintPracticeProblem(18, 2), isNull);
    expect(sprintPracticeProblem(30, 2), isNull);
  });

  test(
    '12 authored progressions have a fair continuation and distinct inputs',
    () {
      final rows = <String>{};
      for (final level in [1, 3, 13]) {
        expect(pattern.practiceSequence(level, 2), isNull);
        for (var round = 3; round <= 9; round += 2) {
          final entry = pattern.practiceSequence(level, round)!;
          final items = entry.items;
          expect(rows.add(items.join(',')), isTrue);
          final independent = switch (level) {
            1 => items.last + (items[1] - items[0]),
            3 => items.last * items[1] ~/ items[0],
            _ => items[4] + (items[2] - items[0]),
          };
          expect(entry.answer, independent);
          expect(pattern.fair(items, entry.answer, proof: level != 13), isTrue);
          expect(
            pattern.fair(items, entry.answer + 1, proof: level != 13),
            isFalse,
          );
          final options = pattern.makeOptions(
            entry.answer,
            pattern.createRng('$level/$round'),
          );
          expect(options.toSet(), hasLength(4));
          expect(options, contains(entry.answer));
        }
      }
      expect(rows, hasLength(12));
      expect(pattern.practiceSequence(18, 3), isNull);
    },
  );

  test('both extrema on all 12 new boards are attainable by legal taps', () {
    final boards = BracketPuzzle.boards.skip(3).toList();
    expect(boards, hasLength(12));
    for (final board in boards) {
      // Enumerate actual UI moves independently of the interval solver.
      final paths = <List<int>>[];
      void visit(List<int> prefix, int choices) {
        if (choices == 0) {
          paths.add(prefix);
          return;
        }
        for (var choice = 0; choice < choices; choice++) {
          visit([...prefix, choice], choices - 1);
        }
      }

      visit([], board.numbers.length - 1);
      for (final goal in BracketGoal.values) {
        final finished = <BracketRound>[];
        for (final path in paths) {
          final round = BracketRound(board, goal);
          if (path.every((tap) => round.group(tap) == BracketMove.grouped)) {
            finished.add(round);
          }
        }
        final magnitudes =
            finished.map((round) => round.result!.absolute).toList()..sort();
        final target = goal == BracketGoal.minimum
            ? magnitudes.first
            : magnitudes.last;
        expect(magnitudes.first, isNot(magnitudes.last));
        expect(board.target(goal), target);
        expect(finished.any((round) => round.solved), isTrue);
        expect(finished.any((round) => !round.solved), isTrue);
        for (final round in finished) {
          expect(round.solved, round.result!.absolute == target);
        }
      }
    }
  });

  test(
    'all 12 new strips boards reach the maximum with non-overlapping strips',
    () {
      const largePaths = [
        [0, 1, 2],
        [3, 8, 13],
        [4, 9, 14],
        [5, 6, 7],
        [10, 15, 20],
        [11, 16, 21],
        [17, 18, 19],
        [22, 23, 24],
      ];
      const smallPaths = [
        [0, 1, 2],
        [3, 4, 5],
        [6, 7, 8],
      ];
      const signs = [
        '+++',
        '+++',
        '+++',
        '+++',
        '+++',
        '+++',
        '---+*-+-',
        '-+/--+*+',
        '+*-+*-+-',
        '++/+-*--',
        '-*++++-/',
        '*+++-++*',
      ];
      final boards = EqualExpressionStrips.boards.skip(2).toList();
      expect(boards, hasLength(12));
      for (final (index, board) in boards.indexed) {
        final turn = index - 6;
        int rotate(int cell) {
          var x = cell % 5;
          var y = cell ~/ 5;
          if (turn >= 4) x = 4 - x;
          for (var i = 0; i < turn % 4; i++) {
            (x, y) = (4 - y, x);
          }
          return y * 5 + x;
        }

        final strips = turn < 0
            ? smallPaths
            : [
                for (final strip in largePaths)
                  strip.map(rotate).toList()..sort(),
              ];
        final replacements = {
          for (final (i, strip) in strips.indexed) strip[1]: signs[index][i],
        };
        expect(
          board.solves(strips, replacements),
          isTrue,
          reason: 'board ${index + 3}',
        );
        expect(
          board.commonResult(strips, replacements),
          ExactNumber.integer(turn < 0 ? index + 5 : turn + 4),
        );
        expect(board.solves(strips.skip(1).toList(), replacements), isFalse);
        expect(
          board.solves(strips, {...replacements}..remove(strips.first[1])),
          isFalse,
        );
        expect(
          board.solves([...strips.skip(1), strips.last], replacements),
          isFalse,
        );
      }
    },
  );
}

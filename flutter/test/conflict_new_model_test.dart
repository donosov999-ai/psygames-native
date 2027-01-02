import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';

void main() {
  test('each generated round has one possible answer', () {
    for (final game in ConflictGame.values) {
      for (var level = 1; level <= conflictLevelCounts[game]!; level++) {
        for (var index = 0; index < 24; index++) {
          final trial = conflictTrial(game, level, index);
          expect(trial.options.where((x) => x == trial.correct).length, 1);
          if (game == ConflictGame.oddDigit) {
            expect(trial.items.where((x) => x == trial.correct).length, 1);
          }
          if (game == ConflictGame.numberSize &&
              trial.rule == ConflictRule.value) {
            expect(
              int.parse(trial.correct),
              greaterThan(
                int.parse(trial.items.firstWhere((x) => x != trial.correct)),
              ),
            );
          }
          if (game == ConflictGame.numberSize &&
              trial.rule == ConflictRule.size) {
            expect(
              trial.emphasis[trial.items.indexOf(trial.correct)],
              greaterThan(
                trial.emphasis[trial.items.indexWhere(
                  (x) => x != trial.correct,
                )],
              ),
            );
          }
          if (game == ConflictGame.nestedShapes) {
            expect(
              trial.correct,
              trial.items[trial.rule == ConflictRule.outer ? 0 : 1],
            );
          }
          if (game == ConflictGame.opposite) {
            expect(
              trial.correct == trial.items.single,
              trial.rule == ConflictRule.direct,
            );
          }
        }
      }
    }
  });

  test('invalid levels and negative trial indices fail', () {
    expect(() => conflictTrial(ConflictGame.opposite, 0, 0), throwsRangeError);
    expect(() => conflictTrial(ConflictGame.oddDigit, 6, 0), throwsRangeError);
    expect(
      () => conflictTrial(ConflictGame.numberSize, 1, -1),
      throwsRangeError,
    );
  });

  test('switching trials are not tied to one direction or position', () {
    final reversed = <String>{};
    final direct = <String>{};
    final matches = <bool>{};
    for (var i = 0; i < 36; i++) {
      final arrow = conflictTrial(ConflictGame.opposite, 5, i);
      (arrow.rule == ConflictRule.direct ? direct : reversed).add(
        arrow.items.single,
      );
      final odd = conflictTrial(ConflictGame.oddDigit, 5, i);
      matches.add(odd.items.indexOf(odd.correct) + 1 == int.parse(odd.correct));
    }
    expect(direct, {'left', 'right', 'up', 'down'});
    expect(reversed, direct);
    expect(matches, {true, false});
  });

  test('odd-digit answers vary from the first level and later fields grow', () {
    expect(
      {
        for (var i = 0; i < 9; i++)
          conflictTrial(ConflictGame.oddDigit, 1, i).correct,
      },
      {'1', '2', '3'},
    );
    expect(conflictTrial(ConflictGame.oddDigit, 3, 0).items.length, 3);
    expect(conflictTrial(ConflictGame.oddDigit, 4, 0).items.length, 5);
    expect(
      {
        for (var i = 0; i < 30; i++)
          conflictTrial(
            ConflictGame.oddDigit,
            5,
            i,
          ).items.indexOf(conflictTrial(ConflictGame.oddDigit, 5, i).correct),
      },
      {0, 1, 2, 3, 4},
    );
  });

  test('opposite direction adds one kind of challenge at a time', () {
    expect(
      conflictTrial(ConflictGame.opposite, 1, 0).rule,
      ConflictRule.direct,
    );
    expect(
      conflictTrial(ConflictGame.opposite, 2, 0).rule,
      ConflictRule.reverse,
    );
    expect(
      {
        for (var i = 0; i < 8; i++)
          conflictTrial(ConflictGame.opposite, 3, i).rule,
      },
      {ConflictRule.direct, ConflictRule.reverse},
    );
    expect(conflictTrial(ConflictGame.opposite, 3, 0).options.length, 2);
    expect(conflictTrial(ConflictGame.opposite, 4, 0).options.length, 4);
    expect(conflictTrial(ConflictGame.opposite, 4, 0).distractors, isEmpty);
    expect(conflictTrial(ConflictGame.opposite, 5, 0).distractors.length, 2);
  });
}

// ignore_for_file: avoid_relative_lib_imports, avoid_print

import '../lib/games/conflict_new/model.dart';

void main() {
  var count = 0;
  for (final game in ConflictGame.values) {
    for (var level = 1; level <= conflictLevelCounts[game]!; level++) {
      for (var index = 0; index < 36; index++) {
        final trial = conflictTrial(game, level, index);
        if (trial.options.where((item) => item == trial.correct).length != 1) {
          throw StateError('$game level $level round $index: invalid answer');
        }
        if (game == ConflictGame.oddDigit &&
            trial.items.where((item) => item == trial.correct).length != 1) {
          throw StateError('The odd digit must occur once');
        }
        if (game == ConflictGame.numberSize) {
          final answer = trial.items.indexOf(trial.correct);
          final other = 1 - answer;
          final valid = trial.rule == ConflictRule.value
              ? int.parse(trial.items[answer]) > int.parse(trial.items[other])
              : trial.emphasis[answer] > trial.emphasis[other];
          if (!valid) throw StateError('Invalid number/size response');
        }
        if (game == ConflictGame.nestedShapes &&
            trial.correct !=
                trial.items[trial.rule == ConflictRule.outer ? 0 : 1]) {
          throw StateError('Invalid shape response');
        }
        if (game == ConflictGame.opposite &&
            (trial.correct == trial.items.single) !=
                (trial.rule == ConflictRule.direct)) {
          throw StateError('Invalid direction response');
        }
        count++;
      }
    }
  }
  final direct = <String>{};
  final reverse = <String>{};
  final positionMatches = <bool>{};
  for (var index = 0; index < 36; index++) {
    final arrow = conflictTrial(ConflictGame.opposite, 5, index);
    (arrow.rule == ConflictRule.direct ? direct : reverse).add(
      arrow.items.single,
    );
    final odd = conflictTrial(ConflictGame.oddDigit, 5, index);
    positionMatches.add(
      odd.items.indexOf(odd.correct) + 1 == int.parse(odd.correct),
    );
  }
  if (direct.length != 4 ||
      reverse.length != 4 ||
      positionMatches.length != 2) {
    throw StateError('The changing rule is correlated with the stimulus');
  }
  print('Checked $count deterministic rounds');
}

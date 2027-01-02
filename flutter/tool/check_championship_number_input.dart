import 'dart:io';

import 'package:psygames_flutter/games/championship_count/archive_exercises.dart';
import 'package:psygames_flutter/games/championship_count/model.dart';

// From flutter/: dart tool/check_championship_number_input.dart
void main() {
  var boards = 0;
  var prefixes = 0;
  for (final mode in ChampionshipCountMode.values) {
    if (mode == ChampionshipCountMode.weekday) continue;
    for (var level = 1; level <= mode.levelCount; level++) {
      if (mode.exercise case final kind?) {
        if (archiveExercise(kind, level).choices.isNotEmpty) continue;
      }
      final expected = championshipAnswer(mode, level);
      final decimal = mode == ChampionshipCountMode.roots;
      final text = decimal
          ? '${expected ~/ 100}.${(expected % 100).toString().padLeft(2, '0')}'
          : '$expected';
      final context = '${mode.name}/$level';
      for (var i = 0; i < text.length; i++) {
        if (completedChampionshipNumber(mode, level, text.substring(0, i)) !=
            null) {
          throw StateError('$context: graded incomplete answer');
        }
        prefixes++;
      }
      if (completedChampionshipNumber(mode, level, text) != expected) {
        throw StateError('$context: could not enter and grade $text');
      }
      final wrong =
          text.substring(0, text.length - 1) + (text.endsWith('0') ? '1' : '0');
      final result = completedChampionshipNumber(mode, level, wrong);
      if (decimal ? result == null || result == expected : result != null) {
        throw StateError('$context: incorrect completion of $wrong: $result');
      }
      boards++;
    }
  }
  stdout.writeln(
    '$boards numeric boards, $prefixes unfinished prefixes, and $boards wrong drafts checked',
  );
}

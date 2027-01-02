import 'dart:convert';
import 'dart:io';

import 'package:psygames_flutter/games/words_hub/championship/bank_codec.dart';
import 'package:psygames_flutter/games/words_hub/championship/model.dart';
import 'package:psygames_flutter/games/words_hub/championship/solution.dart';

// From flutter/: dart tool/check_championship_words.dart
void main() {
  var levels = 0;
  var moves = 0;
  var drafts = 0;
  for (final language in ['ru', 'en']) {
    final file = File.fromUri(
      Platform.script.resolve(
        '../assets/championship_content/words-$language.json',
      ),
    );
    final json = file.readAsStringSync();
    final bank = decodeChampionshipWordBank(
      jsonDecode(json),
      language: language,
    );
    final reopened = decodeChampionshipWordBank(
      jsonDecode(json),
      language: language,
    );
    var localLevels = 0;
    for (final mode in WordChampionshipMode.values) {
      for (final (index, board) in bank[mode]!.indexed) {
        final location = '$language/${mode.name}/${index + 1}';
        final solution = championshipSolution(board);
        if (solution.isEmpty) throw StateError('$location: no solution');
        final original = <List<int>>[];
        final reopenedBoard = reopened[mode]![index];
        final split = solution.length ~/ 2;
        List<List<int>>? restored;
        for (final (step, move) in solution.indexed) {
          if (split > 0 && step == split) {
            final saved = jsonDecode(jsonEncode(original)) as List<dynamic>;
            restored = saved.map((row) => (row as List).cast<int>()).toList();
            drafts++;
          }
          final want = step + 1 == solution.length
              ? ChampionshipMove.victory
              : ChampionshipMove.accepted;
          if (board.move(original, [-2, -2, -2]) != ChampionshipMove.wrong ||
              board.move(original, move) != want) {
            throw StateError('$location: unexpected move ${step + 1}');
          }
          if (restored != null) {
            if (reopenedBoard.move(restored, move) != want) {
              throw StateError('$location: restored move ${step + 1} failed');
            }
            restored.add(move);
          }
          original.add(move);
          moves++;
        }
        localLevels++;
      }
    }
    levels += localLevels;
    stdout.writeln('$language: ${bank.length} modes and $localLevels levels');
  }
  var rejected = false;
  try {
    decodeChampionshipWordBank({
      'version': 0,
      'language': 'en',
    }, language: 'en');
  } on FormatException {
    rejected = true;
  }
  if (!rejected) throw StateError('Invalid bank version accepted');
  stdout.writeln('$levels levels, $moves legal moves, $drafts reopened drafts');
}

import 'dart:math';
import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/progression.dart';
import 'package:psygames_flutter/games/schulte/progression_levels.dart';
import 'package:psygames_flutter/shell/l10n.dart';

int move(SequenceBoard board) {
  final hits = [
    for (var i = 0; i < board.cells.length; i++)
      if (board.cells[i].row == board.active &&
          board.cells[i].face == board.target &&
          !board.found(board.cells[i]))
        i,
  ];
  return hits.single;
}

void main() {
  test(
    'all forty levels on all twelve locales have a complete unique path',
    () {
      for (final locale in L.locales) {
        for (var level = 19; level <= 58; level++) {
          final data = jsonDecode(
            File('assets/l10n/schulte_progression.json').readAsStringSync(),
          ) as Map<String, dynamic>;
          final words =
              (data[locale] as Map<String, dynamic>)['schultePictureNames']
                  as String;
          final spec = progressionLevel(
            level,
            locale: locale,
            localizedPictures: words.split('|'),
          )!;
          final board = SequenceBoard(spec, Random(level));
          var turns = 0;
          while (!board.done) {
            expect(
              board.press(move(board)),
              anyOf(SequenceResult.hit, SequenceResult.finished),
            );
            turns++;
          }
          expect(turns, spec.side * spec.side, reason: '$locale $level');
        }
      }
    },
  );

  test('52 alternates four equivalent notations for each value', () {
    final board = SequenceBoard(progressionLevel(52)!, Random(9));
    const three = ['3', '٣', '三', 'III'];
    for (var i = 0; i < 12; i++) {
      if (i >= 8) expect(board.target.glyph, three[i - 8]);
      board.press(move(board));
    }
  });

  test('55: identical glyph in wrong row does not advance or shuffle; complete round shuffles', () {
    final board = SequenceBoard(
      progressionLevel(55, second: 'latin')!,
      Random(55),
    );
    final order = List.of(board.cells);
    final wrong = board.cells.indexWhere(
      (cell) => cell.row == 1 && cell.face == board.target,
    );
    expect(board.press(wrong), SequenceResult.miss);
    expect(board.active, 0);
    expect(board.cells, order);
    for (var i = 0; i < 3; i++) {
      board.press(move(board));
      expect(board.cells, order);
    }
    board.press(move(board));
    expect(board.cells, isNot(order));
    expect(board.cells.toSet(), order.toSet());
    expect(board.active, 0);
  });

  test('54 reverses only the last five numbers of the first row', () {
    final board = SequenceBoard(progressionLevel(54)!, Random(54));
    final firstRow = <String>[];
    while (!board.done) {
      if (board.active == 0) firstRow.add(board.target.glyph);
      board.press(move(board));
    }
    expect(firstRow, ['1', '2', '3', '4', '9', '8', '7', '6', '5']);
  });

  test('57 and 58 compute all sums, preserving distinct row identity', () {
    for (final level in [57, 58]) {
      final board = SequenceBoard(progressionLevel(level)!, Random(level));
      final sums = <String>[];
      while (!board.done) {
        if (board.active == 2) {
          final first = int.parse(board.previous(0)!.glyph);
          final second = int.parse(board.previous(1)!.glyph);
          expect(board.target.glyph, '${first + second}');
          sums.add(board.target.glyph);
        }
        board.press(move(board));
      }
      expect(sums.take(3), level == 57 ? ['2', '5', '8'] : ['2', '5', '9']);
      expect(sums.last, level == 57 ? '26' : '273');
    }
  });
}

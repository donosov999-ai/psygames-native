import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/summon/deals.dart';
import 'package:psygames_flutter/games/summon/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('the same digits give different sums when adjacent or reversed', () {
    expect(summonLineSum([1, 3, 0, 2]), 15);
    expect(summonLineSum([1, 0, 3, 2]), 33);
    expect(summonLineSum([3, 1, 0, 2]), 33);
    expect(summonLineSum([1, unentered, 3]), 4);
  });

  test('equal digits fail even across a diagonal region boundary', () {
    final board = summonCourse.first;
    final pair = [
      for (var i = 0; i < board.solution.length; i++)
        for (final j in board.layout.neighbors(i, corners: true))
          if (!board.layout.neighbors(i).contains(j) &&
              !board.regions.any(
                (region) => region.contains(i) && region.contains(j),
              ))
            (i, j),
    ].first;
    final dots = [...board.givens]..[pair.$1] = 1;
    expect(board.localConflict(pair.$1, dots), isFalse);
    dots[pair.$2] = 1;
    expect(board.localConflict(pair.$2, dots), isTrue);
  });

  test('all ten production boards are unique and blanks need no mark', () {
    expect(summonCourse, hasLength(10));
    for (final (index, board) in summonCourse.indexed) {
      final play = [
        for (final digit in board.solution) digit == 0 ? unentered : digit,
      ];
      expect(board.won(play), isTrue, reason: 'level ${index + 1}');
      play[play.indexWhere((cell) => cell > 0)] = unentered;
      expect(board.won(play), isFalse);
      expect(
        board.countSolutions(board.givens),
        1,
        reason: 'level ${index + 1}',
      );
    }
    expect(HybridApp.native['/games/summon'], isNotNull);
  });
}

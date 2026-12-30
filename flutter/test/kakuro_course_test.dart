import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/kakuro/deals.dart';
import 'package:psygames_flutter/games/kakuro/model.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test(
    'classic Kakuro checks individual runs and never accepts repeated digits',
    () {
      final board = KakuroPuzzle(
        shape: const ['###', '#..', '#..'],
        across: const {3: 4, 6: 4},
        down: const {1: 4, 2: 4},
        solution: const [0, 0, 0, 0, 1, 3, 0, 3, 1],
      );
      final repeated = [...board.solution]
        ..[4] = 2
        ..[5] = 2
        ..[7] = 2
        ..[8] = 2;
      expect(board.won(repeated), isFalse);
      expect(board.localConflict(4, repeated), isTrue);
      expect(board.won(board.solution), isTrue);
    },
  );

  test(
    'all ten published boards are unique and require filled white squares',
    () {
      expect(kakuroCourse, hasLength(10));
      for (final board in kakuroCourse) {
        expect(board.countSolutions(board.givens), 1);
        expect(board.won(board.solution), isTrue);
        final cell = board.givens.indexOf(unentered);
        expect(board.won([...board.solution]..[cell] = unentered), isFalse);
        expect(board.canRestore([...board.solution]..[cell] = 0), isFalse);
      }
      expect(HybridApp.native['/games/kakuro'], isNotNull);
    },
  );
}

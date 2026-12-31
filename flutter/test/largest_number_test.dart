import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/largest_number/deals.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('different-valued region maxima cannot be orthogonal neighbors', () {
    var checked = 0;
    for (final board in largestNumberCourse) {
      final sizes = {
        for (final region in board.regions)
          for (final cell in region) cell: region.length,
      };
      for (final rule in board.rules) {
        if (rule.cells.length != 2) continue;
        final a = rule.cells.first;
        final b = rule.cells.last;
        if (sizes[a] == sizes[b] || !board.layout.neighbors(a).contains(b)) {
          continue;
        }
        expect(rule.allows([sizes[a]!, sizes[b]!]), isFalse);
        expect(rule.allows([1, 2]), isTrue);
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  test('the ten boards have unique solutions and independent native entry', () {
    expect(largestNumberCourse, hasLength(10));
    for (final board in largestNumberCourse) {
      expect(board.countSolutions(board.givens), 1);
      expect(board.won(board.solution), isTrue);
      final incomplete = [...board.solution]
        ..[board.givens.indexOf(unentered)] = unentered;
      expect(board.won(incomplete), isFalse);
    }
    expect(HybridApp.native['/games/largest-number'], isNotNull);
  });
}

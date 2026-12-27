import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_polyhedron/screen.dart';

void main() {
  for (final (index, board) in flyBoards.indexed) {
    test(
      '137 solid ${index + 1}: exact vertex stops, nearby straight paths approach the bound',
      () {
        final bound = math.sqrt(board.boundSquared);
        final exact = flyAcross(board, board.criticalAngle);
        expect(exact.vertex, isTrue);
        expect(exact.distance, lessThan(bound - .15));
        final nearby = [
          flyAcross(board, board.criticalAngle - .000001),
          flyAcross(board, board.criticalAngle + .000001),
        ];
        expect(
          nearby.any(
            (run) =>
                !run.vertex &&
                run.distance < bound &&
                bound - run.distance < .00002,
          ),
          isTrue,
        );
        for (var step = 0; step <= 3600; step++) {
          final run = flyAcross(board, step * math.pi / 3600);
          expect(run.distance, lessThanOrEqualTo(bound + 1e-7));
          expect(run.unfolded.length, lessThanOrEqualTo(board.faces.length));
        }
        expect(flyAnswer(board, board.choices[2], false), isTrue);
        expect(flyAnswer(board, board.choices[2], true), isFalse);
        expect(flyAnswer(board, board.choices[1], false), isFalse);
      },
    );
  }
}

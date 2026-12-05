import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_common/board.dart';

void main() {
  testWidgets(
    'coordinates are outside the board and follow black orientation',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: ChessBoardView(pieces: {}, side: 310, whiteBottom: false),
          ),
        ),
      );
      final cell = tester.getRect(find.byKey(const Key('sq-0')));
      final bottom = tester.getRect(find.byKey(const Key('sq-56')));
      final h = tester.getRect(find.text('h'));
      final rank = tester.getRect(find.text('1'));
      expect(
        tester.getSize(find.byType(ChessBoardView)),
        const Size.square(310),
      );
      expect(h.center.dx, closeTo(bottom.center.dx, 0.01));
      expect(h.top, greaterThanOrEqualTo(bottom.bottom));
      expect(rank.center.dy, closeTo(cell.center.dy, 0.01));
      expect(rank.right, lessThan(cell.left));
    },
  );
}

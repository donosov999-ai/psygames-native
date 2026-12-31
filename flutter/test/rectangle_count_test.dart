import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/rectangle_count/deals.dart';
import 'package:psygames_flutter/games/rectangle_count/model.dart';
import 'package:psygames_flutter/games/rectangle_count/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

void main() {
  test('a joined rectangle counts alongside its component squares', () {
    const topAndBottom = {
      (row: 0, column: 0),
      (row: 0, column: 1),
      (row: 1, column: 0),
      (row: 1, column: 1),
    };
    const posts = {
      (row: 0, column: 0),
      (row: 0, column: 1),
      (row: 0, column: 2),
    };
    final full = RectangleFigure(
      width: 2,
      height: 1,
      horizontal: topAndBottom,
      vertical: posts,
    );
    expect(full.rectangles, contains((top: 0, left: 0, bottom: 1, right: 2)));
    expect(full.answer, 3);
    final broken = RectangleFigure(
      width: 2,
      height: 1,
      horizontal: {...topAndBottom}..remove((row: 1, column: 1)),
      vertical: posts,
    );
    expect(broken.answer, 1);
    expect(broken.accepts(3), isFalse);
  });

  test(
    'the authored bank has ten increasing exact counts and a native route',
    () {
      expect(rectangleCountCourse.map((figure) => figure.answer), [
        10,
        12,
        13,
        15,
        25,
        40,
        43,
        52,
        54,
        67,
      ]);
      for (final figure in rectangleCountCourse) {
        expect(figure.accepts(figure.answer), isTrue);
        expect(figure.accepts(figure.answer - 1), isFalse);
      }
      expect(HybridApp.native[rectangleCountRoute], isNotNull);
    },
  );
}

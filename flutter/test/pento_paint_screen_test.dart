import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_course.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));

  testWidgets(
    'paint completion starts division and only division earns the win',
    (tester) async {
      tester.view.physicalSize = const Size(312, 730);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final draft = ResumeStore(state, pentoPaintGameId, 1);
      final level = pentoPaintCourse.first;
      expect(HybridApp.routeOf('$pentoPaintRoute&auto=1'), pentoPaintRoute);

      Future<void> start() async {
        await tester.pumpWidget(
          MaterialApp(home: HybridApp.native[pentoPaintRoute]!(state)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sorting-ranked-start')));
        await tester.pumpAndSettle();
      }

      Future<void> tap(Cell cell) async {
        await tester.tap(
          find.byKey(Key('pento-paint-cell-${cell.x}-${cell.y}')),
        );
        await tester.pumpAndSettle();
      }

      await start();
      var board = PentoPaintBoard(level.puzzle);
      for (final cell in level.painted) {
        await tap(cell);
        board = board.tap(cell)!;
      }
      expect(find.text(L.t('wwPentoPaintDivide')), findsAtLeastNWidgets(1));
      expect(await store.readStars(pentoPaintGameId), isEmpty);
      expect(draft.peek()?['board'], hasLength(level.painted.length));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await start();
      expect(find.text(L.t('wwPentoPaintDivide')), findsAtLeastNWidgets(1));
      for (final group in level.solution) {
        final remaining = group.toSet();
        while (remaining.isNotEmpty) {
          final cell = remaining.firstWhere((cell) => board.tap(cell) != null);
          board = board.tap(cell)!;
          await tap(cell);
          remaining.remove(cell);
        }
      }
      expect(await store.readStars(pentoPaintGameId), {1: 3});
      expect(draft.peek(), isNull);
    },
  );
}

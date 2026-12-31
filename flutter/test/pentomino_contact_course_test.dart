import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/placement_variants.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart' show Cell;
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));
  for (final mode in PlacementVariant.values) {
    testWidgets('${mode.slug} opens, resumes a move and awards one win', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final draft = ResumeStore(state, mode.gameId, 1);
      final route = HybridApp.routeOf('${mode.route}&auto=1');
      expect(route, mode.route);
      final build = HybridApp.native[route]!;

      Future<void> start() async {
        await tester.pumpWidget(MaterialApp(home: build(state)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sorting-ranked-start')));
        await tester.pumpAndSettle();
      }

      Future<void> move(PlacementMove move) async {
        for (var i = 0; i < move.turns; i++) {
          await tester.tap(find.byKey(const Key('pento-rotate')));
          await tester.pump();
        }
        if (move.mirror) {
          await tester.tap(find.byKey(const Key('pento-mirror')));
          await tester.pump();
        }
        await tester.tap(
          find.byKey(Key('pento-cell-${move.cell.x}-${move.cell.y}')),
        );
        await tester.pumpAndSettle();
      }

      final levelIndex = mode.levels.indexWhere(
        (level) => level.solution.length > 1,
      );
      final level = mode.levels[levelIndex];
      final levelNumber = levelIndex + 1;
      await store.writeInt('${mode.gameId}.level', levelNumber);
      await store.writeInt('${mode.gameId}.best', levelNumber);
      await start();
      final steps = level.solution;
      await move((
        cell: Cell(level.puzzle.width - 1, level.puzzle.height - 1),
        turns: 0,
        mirror: false,
      ));
      expect(find.text(L.t('pentoDoesNotFit')), findsOneWidget);
      expect(draft.peek(), isNull);
      await move(steps.first);
      expect(draft.peek()?['board'], hasLength(1));
      expect(await store.readStars(mode.gameId), isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await start();
      for (final step in steps.skip(1)) {
        await move(step);
      }
      expect(await store.readStars(mode.gameId), {levelNumber: 3});
      expect(await store.readInt('${mode.gameId}.level'), levelNumber + 1);
      expect(draft.peek(), isNull);
      expect(await store.readStars('pentomino'), isEmpty);
    });
  }
}

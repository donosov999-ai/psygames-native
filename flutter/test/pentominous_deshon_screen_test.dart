import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/deshon_course.dart';
import 'package:psygames_flutter/games/pentomino/deshon_screen.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/partition.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));

  testWidgets('Deshon restores the partition in progress and credits one win', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(312, 730);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final draft = ResumeStore(state, deshonGameId, 1);
    expect(HybridApp.routeOf('$deshonRoute&auto=1'), deshonRoute);

    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[deshonRoute]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sorting-ranked-start')));
      await tester.pumpAndSettle();
    }

    final level = deshonCourse.first;
    var board = DeshonBoard(level.puzzle);
    final ordered = <Cell>[];
    for (final region in level.solution) {
      final remaining = region.toSet();
      while (remaining.isNotEmpty) {
        final next = remaining.firstWhere((cell) => board.select(cell) != null);
        board = board.select(next)!;
        ordered.add(next);
        remaining.remove(next);
      }
    }
    expect(board.solved, isTrue);

    Future<void> tap(Cell cell) async {
      await tester.tap(find.byKey(Key('deshon-cell-${cell.x}-${cell.y}')));
      await tester.pumpAndSettle();
    }

    await open();
    for (final cell in ordered.take(4)) {
      await tap(cell);
    }
    expect(draft.peek()?['board'], hasLength(4));
    expect(await store.readStars(deshonGameId), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await open();
    for (final cell in ordered.skip(4)) {
      await tap(cell);
    }
    expect(await store.readStars(deshonGameId), {1: 3});
    expect(await store.readInt('$deshonGameId.level'), 2);
    expect(draft.peek(), isNull);
  });
}

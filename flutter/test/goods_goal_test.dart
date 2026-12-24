import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/goal_strip.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ЦЕЛЬ УРОВНЯ ВИДНА: текст над шкафом, названные товары — картинками.
Future<GoodsField> _open(WidgetTester tester, int level) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final state = await SharedState.open();
  await tester.runAsync(() async {
    final store = SharedLevelStore(state);
    await store.writeInt('goods_sort.level', level);
    await store.writeInt('goods_sort.best', level);
    await tester.pumpWidget(MaterialApp(home: GoodsSortScreen(state: state)));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (find.byType(GoodsField).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
  return tester.widget<GoodsField>(find.byType(GoodsField));
}

void main() {
  setUpAll(() async => L.load('ru'));

  testWidgets('«Убрать названные»: каждый названный товар показан над шкафом', (tester) async {
    final field = await _open(tester, 5);
    final goal = field.level.goal;
    expect(goal.kind, 'pick');
    expect(find.text(L.t('goalShortPick')), findsOneWidget);
    for (final t in goal.types) {
      expect(find.byKey(Key('goods-goal-$t')), findsOneWidget);
      expect(find.byKey(Key('goods-goal-$t-done')), findsNothing);
    }
    expect(tester.getBottomLeft(find.byType(GoodsGoalStrip)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(GoodsField)).dy));
    expect(tester.takeException(), isNull);
  });

  for (final (level, kind, key) in [
    (1, 'all', 'goalShortAll'),
    (12, 'free', 'goalShortFree'),
    (16, 'moves', 'goalShortMoves'),
  ]) {
    testWidgets('цель $kind написана текстом над шкафом', (tester) async {
      final field = await _open(tester, level);
      expect(field.level.goal.kind, kind);
      expect(find.descendant(of: find.byType(GoodsGoalStrip), matching: find.text(L.t(key))), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('собранный товар отмечен, оставшийся — нет', (tester) async {
    final goal = Goal.fromJson(const {'kind': 'pick', 'types': [2, 43]});
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: GoodsGoalStrip(goal: goal, text: 'x', left: const {43}))));
    expect(find.byKey(const Key('goods-goal-2-done')), findsOneWidget);
    expect(find.byKey(const Key('goods-goal-43-done')), findsNothing);
  });

  test('товар в заднем ряду и в очереди ещё не собран', () {
    final goal = Goal.fromJson(const {'kind': 'pick', 'types': [1, 2, 3]});
    final board = GoodsBoard(
      cells: const [[7], []], caps: const [3, 3], back: const [[1], []],
      queue: const [Shelf(cell: [2], cap: 3)],
    );
    expect(typesLeft(board), {7, 1, 2});
    expect(goalProgress(board.cells, goal, left: typesLeft(board)), (done: 1, total: 3));
  });
}

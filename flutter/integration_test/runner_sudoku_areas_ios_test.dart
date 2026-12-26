import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/board_path_runner_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';

import '../test/runner_sudoku_areas_test.dart'
    show
        fenceColour,
        fenceWitness,
        fillingWitness,
        rectangleWitness,
        tentsWitness;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_geometry_actions_ios_test.dart' show pick;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends NativeRouteBoardRunner>(
  WidgetTester tester,
  String slug,
) async {
  await openPilot(tester, slug);
  final hud = find.byType(BoardPathRunnerHud);
  await until(tester, hud);
  return tester.widget<BoardPathRunnerHud>(hud).run as T;
}

Future<void> press(WidgetTester tester, String name) async {
  await tester.tap(key(name).hitTestable());
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Filling: lock clues, assign several real cells at once, then finish',
    (tester) async {
      final run = await open<FillingAreaRoad>(tester, 'filling');
      final answer = fillingWitness(run);
      final pair = run.editable.take(2).toList();
      for (final c in pair) {
        await pick(tester, run, run.cellRect(c).center);
      }
      expect(run.moves, 0);
      await press(tester, 'runner-filling-next');
      await drive(tester, run, run.gates.indexOf('9'), realtime: true);
      expect(pair.map((c) => run.marks[c]), [9, 9]);
      await press(tester, 'runner-native-route-undo');
      expect(run.moves, 0);
      for (final entry in answer.entries) {
        for (final c in entry.value) {
          await pick(tester, run, run.cellRect(c).center);
        }
        final digit = '${entry.key}';
        if (!run.gates.contains(digit)) {
          await press(tester, 'runner-filling-next');
        }
        await drive(tester, run, run.gates.indexOf(digit));
      }
      expect(run.status, 1);
      await result(tester);
    },
  );

  testWidgets('Tents: grass strip drag and full tree-and-tent matching', (
    tester,
  ) async {
    final run = await open<TentsAreaRoad>(tester, 'tents');
    final answer = tentsWitness(run);
    final from = run.editable.firstWhere(
      (c) => c % run.columns < run.columns - 1 && run.editable.contains(c + 1),
    );
    await press(tester, 'runner-native-route-tool');
    for (final c in [from, from + 1]) {
      await pick(tester, run, run.cellRect(c).center);
    }
    await drive(tester, run, 1, realtime: true);
    expect([run.marks[from], run.marks[from + 1]], [2, 2]);
    await press(tester, 'runner-native-route-undo');
    expect(run.marks, isEmpty);
    await press(tester, 'runner-native-route-tool');
    for (final c in answer) {
      await pick(tester, run, run.cellRect(c).center);
      await drive(tester, run, 0);
    }
    expect(run.status, 1);
    await result(tester);
  });

  testWidgets(
    'Rectangles: two touches stage a real grid drag and tile the original board',
    (tester) async {
      final run = await open<RectangleAreaRoad>(tester, 'rectangles');
      final answer = rectangleWitness(run);
      Future<void> stage(int a, int b) async {
        for (final c in [a, b]) {
          await pick(tester, run, run.cellRect(c).center);
        }
        expect(run.staged, isNotNull);
      }

      await stage(0, 0);
      expect(run.moves, 0);
      expect(run.canAim(2), isFalse);
      await drive(tester, run, 1, realtime: true);
      expect(run.moves, 1);
      await stage(0, run.columns + 1);
      await drive(tester, run, 2);
      expect(run.moves, 2);
      for (final (from, to) in answer) {
        await stage(from, to);
        await drive(tester, run, 1);
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      await result(tester);
    },
  );

  testWidgets(
    'Palisade: leave outer edges alone, mark an opening, then close each real region',
    (tester) async {
      final run = await open<PalisadeAreaRoad>(tester, 'palisade');
      final answer = fenceWitness(run);
      await pick(tester, run, run.cellRect(0).center);
      expect(run.canAim(run.slots.indexOf(GridRoadDirection.west)), isFalse);
      await press(tester, 'runner-native-route-tool');
      await drive(
        tester,
        run,
        run.slots.indexOf(GridRoadDirection.east),
        realtime: true,
      );
      expect(fenceColour(run, run.frame, 0, GridRoadDirection.east), 4);
      await press(tester, 'runner-native-route-undo');
      expect(run.moves, 0);
      await press(tester, 'runner-native-route-tool');
      for (final (cell, d) in answer) {
        await pick(tester, run, run.cellRect(cell).center);
        await drive(tester, run, run.slots.indexOf(d));
        if (run.status > 0) break;
      }
      expect(run.status, 1);
      await result(tester);
    },
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/cake_sort/board.dart' show CakeSkin;
import 'package:psygames_flutter/games/cake_sort/model.dart' as cake;
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/culinary_road_hud.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';

import '../test/runner_culinary_test.dart' show sliceSolution;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<void> tap(WidgetTester tester, String id) async {
  final target = key(id).hitTestable();
  expect(target, findsOneWidget);
  await tester.tap(target);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final (slug, skin, avatar) in [
    ('cake-sort', CakeSkin.cake, RunnerRoadAvatar.cakeSlice),
    ('pizza-sort', CakeSkin.pizza, RunnerRoadAvatar.pizzaSlice),
  ]) {
    testWidgets('$slug: real 3D cargo and authored opening through victory', (
      tester,
    ) async {
      await openPilot(tester, slug, waitForSteering: false);
      final hud = find.byType(CulinaryRoadHud);
      await until(tester, hud);
      final run = tester.widget<CulinaryRoadHud>(hud).sort!;
      final original = run.board;
      expect(run.skin, skin);
      final path = await sliceSolution();
      final (plate, topping, destination) = path.first;
      await tap(tester, 'runner-slice-plate-$plate');
      await tap(tester, 'runner-slice-type-$topping');
      expect(original.plates[plate].last, isNot(topping));
      expect(tester.widget<Road3d>(find.byType(Road3d)).avatarOverride, avatar);
      await drive(tester, run, 0, realtime: true);
      expect(run.board, same(original));
      expect(run.wrongTurns, 1);
      await drive(tester, run, destination);
      expect(run.moves, 1);
      await tap(tester, 'runner-slice-undo');
      expect(run.board, same(original));
      var source = original;
      for (final (from, type, to) in path) {
        await tap(tester, 'runner-slice-plate-$from');
        await tap(tester, 'runner-slice-type-$type');
        source = cake.moveType(source, from, type, to)!;
        await drive(tester, run, to);
        expect(run.board.plates, source.plates);
      }
      await result(tester);
      expect((run.moves, run.stars, run.score), (11, 3, 3));
      expect(key('runner-culinary-result'), findsOneWidget);
    });
  }

  testWidgets('cake-place: 3D platter, source transfers and full opening', (
    tester,
  ) async {
    await openPilot(tester, 'cake-place', waitForSteering: false);
    final hud = find.byType(CulinaryRoadHud);
    await until(tester, hud);
    final run = tester.widget<CulinaryRoadHud>(hud).placeRoad!;
    final solution = run.level.solution;
    final cols = run.level.cols;
    var source = run.game;
    var sawTransfer = false;
    for (var i = 0; i < solution.length; i += 2) {
      final slot = solution[i], cell = solution[i + 1];
      await tap(tester, 'runner-place-hand-$slot');
      await tap(tester, 'runner-place-cell-$cell');
      final road = tester.widget<Road3d>(find.byType(Road3d));
      expect(road.theme?.avatar, RunnerRoadAvatar.cakeTray);
      expect(road.avatarFoodColors, hasLength(run.cargo!.length));
      final frames = source.place(slot, cell)!;
      await drive(tester, run, cell % cols, realtime: i == 0);
      if (frames.length > 1) {
        sawTransfer = true;
        expect(run.animating, isTrue);
        expect(run.shown.toJson(), frames.first.toJson());
        expect(key('runner-pilot-lane-0').hitTestable(), findsNothing);
        await seek(tester, run, () => !run.animating);
      }
      source = frames.last;
      expect(run.shown.toJson(), source.toJson());
      if (i == 0) {
        await drive(tester, run, cell % cols);
        expect(run.rejected, 1);
        await tap(tester, 'runner-place-undo');
        expect(run.moves, 0);
        await tap(tester, 'runner-place-hand-$slot');
        await tap(tester, 'runner-place-cell-$cell');
        await drive(tester, run, cell % cols);
        await seek(tester, run, () => !run.animating);
      }
    }
    expect(sawTransfer, isTrue);
    await result(tester);
    expect((run.moves, run.score, run.stars), (5, 2, 3));
    expect(key('runner-culinary-result'), findsOneWidget);
  });
}

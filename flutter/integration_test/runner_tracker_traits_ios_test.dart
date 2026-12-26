import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/monster_trait_road.dart';
import 'package:psygames_flutter/games/runner/object_tracker_road.dart';
import 'package:psygames_flutter/games/runner/object_tracker_road_hud.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';
import 'package:psygames_flutter/games/runner/search_board_hud.dart';

import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Tracker: visible 3D orbs, hidden target in motion, final gate', (
    tester,
  ) async {
    await openPilot(tester, 'object-tracker', waitForSteering: false);
    final hud = find.byType(ObjectTrackerRoadHud);
    await until(tester, hud);
    final run = tester.widget<ObjectTrackerRoadHud>(hud).run;
    final scene = find.byType(Road3d);
    Road3d view() => tester.widget<Road3d>(scene);
    expect(view().trackingOrbs, hasLength(4));
    expect(view().trackingOrbs.where((o) => o.marked), hasLength(1));
    expect(view().trackingOrbs.every((o) => o.label.isEmpty), isTrue);
    await drive(tester, run, ObjectTrackerRoad.startLane, realtime: true);
    expect(run.stage, TrackingStage.moving);
    expect(
      view().trackingOrbs.every((o) => !o.marked && o.label.isEmpty),
      isTrue,
    );
    expect(key('runner-pilot-lane-0'), findsNothing);
    final before = run.world.objects.first.x;
    for (var frame = 0; frame < 6; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(run.world.objects.first.x, isNot(before));
    await seek(
      tester,
      run,
      () => run.stage == TrackingStage.recall,
      steps: 4000,
    );
    expect(view().trackingOrbs.map((orb) => orb.label), ['A', 'B', 'C', 'D']);
    final target = run.world.objects.indexWhere(
      (o) => run.trial.targetIds.contains(o.id),
    );
    await drive(tester, run, target);
    expect(run.metrics, isNull);
    expect(view().trackingOrbs[target].picked, isTrue);
    await drive(tester, run, ObjectTrackerRoad.sendLane);
    await result(tester);
    expect(run.metrics!.hits, 1);
    expect(key('runner-tracker-result'), findsOneWidget);
  });

  testWidgets(
    'Find the Trait: select and unselect in real 3D, then exact win',
    (tester) async {
      await openPilot(tester, 'monster-traits', waitForSteering: false);
      final hud = find.byType(SearchBoardHud);
      await until(tester, hud);
      final run = tester.widget<SearchBoardHud>(hud).run as MonsterTraitRoad;
      expect(key('runner-traits-card-5'), findsOneWidget);
      expect(key('runner-traits-target'), findsOneWidget);
      final targets = run.deal.target.toList();
      final first = targets.first;
      await tap(tester, 'runner-traits-row-${first ~/ 3}');
      final row = run.road.nextRow;
      await tap(tester, 'runner-pilot-lane-${first % 3}');
      expect(
        tester.widget<Road3d>(find.byType(Road3d)).avatarOverride,
        RunnerRoadAvatar.traitMonster,
      );
      expect(run.selected, isEmpty);
      await seek(tester, run, () => run.road.nextRow == row + 1);
      expect(run.selected, {first});
      await drive(tester, run, first % 3);
      expect(run.selected, isEmpty);
      for (final id in targets) {
        await tap(tester, 'runner-traits-row-${id ~/ 3}');
        await drive(tester, run, id % 3);
      }
      expect(run.selected, run.deal.target);
      expect(run.grade!.missed, isEmpty);
      expect(run.grade!.extras, isEmpty);
      await result(tester);
      expect(key('runner-traits-result'), findsOneWidget);
    },
  );

  testWidgets('Find the Trait: a wrong extra ends the run with real misses', (
    tester,
  ) async {
    await openPilot(tester, 'monster-traits', waitForSteering: false);
    final hud = find.byType(SearchBoardHud);
    await until(tester, hud);
    final run = tester.widget<SearchBoardHud>(hud).run as MonsterTraitRoad;
    final bad = List.generate(
      6,
      (id) => id,
    ).firstWhere((id) => !run.deal.target.contains(id));
    await tap(tester, 'runner-traits-row-${bad ~/ 3}');
    await drive(tester, run, bad % 3, realtime: true);
    await result(tester, win: false);
    expect(run.grade!.missed, run.deal.target);
    expect(run.grade!.extras, {bad});
    expect(key('runner-traits-result'), findsOneWidget);
  });
}

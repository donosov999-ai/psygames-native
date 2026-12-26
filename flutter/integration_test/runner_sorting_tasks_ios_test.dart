import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/animal_queue/model.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';
import 'package:psygames_flutter/games/runner/sorting_task_hud.dart';
import 'package:psygames_flutter/games/runner/sorting_task_roads.dart';
import 'package:psygames_flutter/games/tower_london/puzzle.dart' show tolRoute;

import '../test/runner_sorting_tasks_test.dart' show kidsBox;
import 'runner_culinary_ios_test.dart' show tap;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> openSorting<T>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(SortingTaskHud);
  await until(tester, hud);
  return tester.widget<SortingTaskHud>(hud).run as T;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('London: move only on crossing, undo, five native goals', (
    tester,
  ) async {
    final run = await openSorting<LondonRoad>(tester, 'tower-london');
    final before = run.board.key;
    expect(key('runner-london-goal'), findsOneWidget);
    await tap(tester, 'runner-london-peg-0');
    expect(
      tester.widget<Road3d>(find.byType(Road3d)).avatarTint,
      SortingTaskHud.ballRgb(run.cargo),
    );
    expect(run.board.key, before);
    await drive(tester, run, 2, realtime: true);
    await tap(tester, 'runner-london-peg-0');
    await drive(tester, run, 2);
    expect(run.errors, 1);
    expect(run.board.pegs[2], ['B']);
    await tap(tester, 'runner-london-undo');
    expect(run.board.key, before);
    for (var i = 0; i < run.rounds; i++) {
      final plan = tolRoute(run.board, run.puzzle.goal);
      for (final step in plan) {
        await tap(tester, 'runner-london-peg-${step.from}');
        await drive(tester, run, step.to);
      }
      if (i < run.rounds - 1) {
        expect(run.reviewing, isTrue);
        expect(run.board.key, run.puzzle.goal.key);
        await seek(tester, run, () => !run.reviewing);
      }
    }
    expect((run.cleared, run.extra, run.stars), (5, 0, 3));
    await result(tester);
    expect(key('runner-london-result'), findsOneWidget);
  });

  testWidgets('Queue: see all clues, wrong animal does not advance queue', (
    tester,
  ) async {
    final run = await openSorting<AnimalQueueRoad>(tester, 'animal-queue');
    expect(key('runner-queue-clues'), findsOneWidget);
    expect(key('runner-queue-line'), findsOneWidget);
    final incorrect = (run.game.legal().single + 1) % run.possible;
    await tap(tester, 'runner-pilot-lane-$incorrect');
    final road = tester.widget<Road3d>(find.byType(Road3d));
    expect(road.theme?.avatar, RunnerRoadAvatar.queueAnimal);
    expect(road.avatarNumber, animalFaces.indexOf(run.game.animals[incorrect]));
    expect(run.score, 0);
    await seek(tester, run, () => run.errors == 1);
    expect(run.score, 0);
    while (!run.game.done) {
      await drive(
        tester,
        run,
        run.game.legal().single,
        realtime: run.score == 0,
      );
    }
    expect(run.game.clues.every((clue) => clue.holds(run.game.queue)), isTrue);
    await result(tester);
    expect(key('runner-queue-result'), findsOneWidget);
  });

  testWidgets(
    'Colours and Shapes: both 3D baskets and a silent source switch',
    (tester) async {
      final run = await openSorting<KidsSortRoad>(tester, 'kids-sort');
      expect(key('runner-kids-card'), findsOneWidget);
      final road = tester.widget<Road3d>(find.byType(Road3d));
      expect(road.theme?.avatar, RunnerRoadAvatar.shapeToken);
      expect(road.gateColors, KidsSortRoad.gatePalette);
      final basketSigns = run.question!.choices;
      for (var i = 0; i < run.possible; i++) {
        expect(run.question!.choices, basketSigns);
        expect(run.question!.prompt, isEmpty);
        final priorRule = i == run.session.nCards;
        final task = run.session.phases[priorRule ? 0 : run.phaseIndex];
        await drive(
          tester,
          run,
          kidsBox(task, run.card!) * 2,
          realtime: i == 0,
        );
      }
      expect(run.session.phaseErrors, [0, 1]);
      expect(run.session.perseverative, 1);
      await result(tester);
      expect(key('runner-kids-result'), findsOneWidget);
    },
  );
}

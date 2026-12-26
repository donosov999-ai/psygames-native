import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/counter_road.dart';
import 'package:psygames_flutter/games/runner/counting_road_hud.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import '../test/runner_counting_puzzles_test.dart'
    show nextPegProposal, tilesForTotal, visibleMineAction;
import 'runner_followup_ios_test.dart' show drive, result, seek;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

Future<T> open<T extends LanePilotRun>(WidgetTester tester, String slug) async {
  await openPilot(tester, slug, waitForSteering: false);
  final hud = find.byType(CountingRoadHud);
  await until(tester, hud);
  return tester.widget<CountingRoadHud>(hud).run as T;
}

Future<void> tap(WidgetTester tester, String target) async {
  final control = key(target).hitTestable();
  expect(control, findsOneWidget);
  await tester.tap(control);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Build the Sum plays its ten timed puzzles on the 3D road', (
    tester,
  ) async {
    final run = await open<CounterRoad>(tester, 'counter');
    expect(key('runner-counter-time'), findsOneWidget);
    var first = true;
    for (var round = 1; round <= run.possible; round++) {
      expect(run.round, round);
      if (round == 2) {
        await seek(
          tester,
          run,
          () => run.feedback == CounterRoadFeedback.timeout,
          steps: 1950,
        );
      } else {
        for (final cell in tilesForTotal(run)) {
          await tap(tester, 'runner-counter-tile-$cell');
          await drive(tester, run, cell % 3, realtime: first);
          first = false;
        }
        expect(run.feedback, CounterRoadFeedback.hit);
      }
      await seek(
        tester,
        run,
        () => run.round > round || run.phase != RunnerPhase.running,
      );
    }
    expect(run.score, 9);
    await result(tester);
  });

  testWidgets('Mines opens and chords the native board via visible 3D gates', (
    tester,
  ) async {
    final run = await open<MinesRoad>(tester, 'mines');
    Future<void> act(
      MinesRoadTool tool,
      int cell, {
      bool realtime = false,
    }) async {
      await tap(tester, 'runner-mines-tool-${tool.name}');
      final bounds = tester.getRect(key('runner-mines-board'));
      final view = PuzzleViewport.fit(bounds.size, run.size, run.viewport);
      final point =
          bounds.topLeft + view.origin + run.cellRect(cell).center * view.scale;
      expect(bounds.contains(point), isTrue);
      await tester.tapAt(point);
      await tester.pump();
      expect(run.selection, cell);
      await drive(tester, run, cell % 3, realtime: realtime);
    }

    await act(MinesRoadTool.open, 40, realtime: true);
    expect(run.revealed[40], 0);
    for (var i = 0; i < run.area * 2 && run.status == 0; i++) {
      final (tool, cell) = visibleMineAction(run);
      await act(tool, cell);
    }
    expect(run.status, 1);
    await result(tester);
  });

  testWidgets(
    'Guess carries colors into slots and sends each attempt through its own gate',
    (tester) async {
      final run = await open<GuessCodeRoad>(tester, 'guess-code');
      var first = true;
      for (var i = 0; i < run.attemptLimit && run.status == 0; i++) {
        final proposal = nextPegProposal(run);
        for (final (slot, color) in proposal.indexed) {
          if (run.draft[slot] == color) continue;
          await tap(tester, 'runner-code-carry-$color');
          await drive(tester, run, slot, realtime: first);
          first = false;
        }
        expect(run.moves, i);
        await tap(tester, 'runner-code-send');
        await drive(tester, run, 1);
        expect(run.moves, i + 1);
        if (run.status == 0) {
          expect(key('runner-code-attempt-$i'), findsOneWidget);
        }
      }
      expect(run.attempts.last.exact, 3);
      await result(tester);
    },
  );
}

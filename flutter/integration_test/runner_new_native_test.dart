import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/hanoi/model.dart';
import 'package:psygames_flutter/games/hanoi/puzzle.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/rotation_flight.dart';
import 'package:psygames_flutter/games/runner/visual_runner.dart';
import 'package:psygames_flutter/games/runner/water_runner.dart';
import 'package:psygames_flutter/runner_pilot_preview.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_pilot_native_test.dart' show key, until;

Future<void> openPilot(
  WidgetTester tester,
  String name, {
  bool flight = false,
  bool waitForSteering = true,
}) async {
  await L.load('ru');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(const RunnerPilotPreview());
  final preview = key('preview-$name');
  // The full catalogue is lazy-built. Find the tile first, then let
  // scrollUntilVisible reveal it, including tiles near the very end.
  await tester.scrollUntilVisible(preview, 350, maxScrolls: 100);
  await tester.pumpAndSettle();
  await tester.tap(preview.hitTestable());
  await until(tester, key(flight ? 'runner-flight-3d' : 'nr-road-3d'));
  await until(tester, key('runner-pilot-start').hitTestable());
  await tester.tap(key('runner-pilot-start').hitTestable());
  if (waitForSteering) {
    await until(tester, key('runner-pilot-steering'));
  } else {
    await tester.pump();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('visual search runs through four genuine windows in native 3D', (
    tester,
  ) async {
    await openPilot(tester, 'visual');
    await until(tester, key('runner-visual-hud'));
    final rows = VisualRunner('visual-preview').windows;
    for (final (index, row) in rows.indexed) {
      final choice = index == 0 ? (row.answer + 1) % 3 : row.answer;
      expect(key('runner-visual-window-$choice'), findsOneWidget);
      await tester.tap(key('runner-pilot-lane-$choice'));
      if (index == 0) {
        await until(tester, key('runner-cue-gateWrong'));
      } else {
        await until(tester, find.text('$index/4'));
      }
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'rotation flight rejects the foil and clears two 3D checkpoints',
    (tester) async {
      final level = buildRotationFlight();
      await openPilot(tester, 'rotation', flight: true);
      await until(tester, key('rotation-flight-task'));
      for (final (index, station) in level.stations.indexed) {
        final correct = station.rotation!.correctIdx;
        final choice = index == 0 ? (correct + 1) % 3 : correct;
        final gate = station.gates[choice];
        final field = tester.getRect(key('runner-pilot-steering'));
        final margin = (field.height * .1).clamp(0.0, 70.0);
        await tester.tapAt(
          Offset(
            field.center.dx + field.width * gate.x / (2 * SpaceRun.maxX),
            field.center.dy -
                (field.height - 2 * margin) * gate.y / (2 * SpaceRun.maxY),
          ),
        );
        if (index == 0) {
          await until(tester, key('runner-cue-gateWrong'));
        } else {
          // A previous green badge can still be visible while the ship is
          // approaching the next gate. Wait for the new committed result.
          await until(tester, find.text('$index/3'));
          expect(key('runner-cue-gateCorrect'), findsOneWidget);
        }
        expect(tester.widget<Text>(key('orbit-gate-score')).data, '$index/3');
        if (index < 2) {
          expect(key('rotation-figure--1'), findsOneWidget);
        }
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  for (final mode in ['balls', 'nuts']) {
    testWidgets(
      '$mode uses its native road and completes the entire sorting puzzle',
      (tester) async {
        final run = WaterRunner(await WaterRunner.loadLevel())..resume();
        await openPilot(tester, mode);
        await until(tester, key('runner-water-board'));
        final prefix = mode == 'balls'
            ? 'assets/balls/glossy-'
            : 'assets/nuts/nut-';
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName.startsWith(prefix),
          ),
          findsWidgets,
        );
        for (final (from, to) in [
          (0, 3),
          (1, 0),
          (1, 3),
          (2, 1),
          (2, 3),
          (0, 2),
          (0, 1),
          (0, 2),
        ]) {
          if (from != run.source) {
            await tester.tap(key('runner-water-source-$from'));
            await tester.pump();
            run.selectSource(from);
          }
          if (!run.targets.contains(to)) {
            await tester.tap(key('runner-water-cycle'));
            await tester.pump();
            run.cycleGates();
          }
          final lane = run.targets.indexOf(to);
          expect(lane, isNonNegative);
          await tester.tap(key('runner-pilot-lane-$lane'));
          final before = run.road.nextRow;
          run.choose(lane);
          for (var i = 0; i < 85 && run.road.nextRow == before; i++) {
            run.advance(.1);
          }
          expect(run.road.nextRow, before + 1);
          final last = run.lastPour!;
          if (run.phase != RunnerPhase.passed) {
            await until(
              tester,
              find.text(
                '${WaterRunner.tubeName(from)} → ${WaterRunner.tubeName(to)} · ${L.t('runnerTubeMoved')} ${last.amount}',
              ),
            );
          }
        }
        await until(tester, find.text(L.t('runnerPilotPassed')));
        expect(find.text('3/3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }

  testWidgets(
    'native Hanoi rejects a wrong crossing then wins in seven moves',
    (tester) async {
      await openPilot(tester, 'hanoi');
      await until(tester, key('runner-hanoi-board'));
      await tester.tap(key('runner-pilot-lane-0'));
      await until(tester, key('runner-cue-gateWrong'));
      expect(key('runner-hanoi-disc-1-on-0'), findsOneWidget);
      final model = HanoiState.start(1);
      var current = model;
      for (final move in hanoiRoute(model)) {
        await tester.tap(key('runner-hanoi-source-${move.from}'));
        await tester.pump();
        final disc = current.pegs[move.from].last;
        await tester.tap(key('runner-pilot-lane-${move.to}'));
        current = current.move(move.from, move.to)!;
        if (!current.solved) {
          await until(tester, key('runner-hanoi-disc-$disc-on-${move.to}'));
        }
      }
      await until(tester, key('runner-hanoi-result'));
      expect(
        tester.widget<Text>(key('runner-hanoi-result')).data,
        contains('7 · ★★★'),
      );
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hanoi/model.dart';
import 'package:psygames_flutter/games/hanoi/puzzle.dart';
import 'package:psygames_flutter/games/mental_rotation/geometry.dart';
import 'package:psygames_flutter/games/runner/hanoi_runner.dart';
import 'package:psygames_flutter/games/runner/live_lane_run.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/rotation_flight.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/tube_runner_mode.dart';
import 'package:psygames_flutter/games/runner/visual_runner.dart';
import 'package:psygames_flutter/games/runner/water_runner.dart';
import 'package:psygames_flutter/games/sort_tubes/level_bank.dart';

void cross(LiveLaneRun run, int lane) {
  expect(lane, inInclusiveRange(0, 2));
  final before = run.road.nextRow;
  run.choose(lane);
  for (var i = 0; i < 85 && run.road.nextRow == before; i++) {
    run.advance(.1);
  }
  expect(run.road.nextRow, before + 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'visual windows contain the generated target only in the scored lane',
    () {
      final run = VisualRunner('visual-preview')..resume();
      for (final (index, window) in run.windows.indexed) {
        expect(
          window.arches.map(
            (group) => group.where((item) => item.isTarget).length,
          ),
          [for (var i = 0; i < 3; i++) i == window.answer ? 1 : 0],
        );
        expect(
          window.arches[window.answer]
              .singleWhere((item) => item.isTarget)
              .shape,
          window.target.shape,
        );
        final lane = index == 0 ? (window.answer + 1) % 3 : window.answer;
        run.choose(lane);
        for (var frame = 0; frame < 90 && run.road.nextRow == index; frame++) {
          run.advance(.1);
        }
        expect(run.road.nextRow, index + 1);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, 3);
    },
  );

  for (final mode in [TubeRunnerMode.balls, TubeRunnerMode.nuts]) {
    test(
      '${mode.name}: bundled pieces, distinct course and genuine full run',
      () async {
        final assets = await loadTubeLevelBank();
        final level = assets.bank.byLevel(1);
        for (final type in level.field.tubes.expand((part) => part).toSet()) {
          expect(
            (await rootBundle.load(mode.assetFor(assets.palette[type])!))
                .lengthInBytes,
            isPositive,
          );
        }
        final run = WaterRunner(level, roadId: mode.roadId)..resume();
        expect(run.course.levelId, mode.roadId);
        cross(run, run.targets.indexOf(1));
        expect(run.lastAnswer?.ok, isFalse);
        expect(run.field.toJson(), level.field.toJson());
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
          run.selectSource(from);
          if (!run.targets.contains(to)) run.cycleGates();
          cross(run, run.targets.indexOf(to));
        }
        expect(run.phase, RunnerPhase.passed);
        expect(run.score, 3);
      },
    );
  }

  test('Hanoi admits both legal pegs, rejects a larger disc and solves in seven moves', () {
    final original = HanoiState.start(1);
    final run = HanoiRunner()..resume();
    final route = hanoiRoute(original);
    expect(route.length, 7);
    expect(run.question!.answerMask, 0x6);
    cross(run, 1);
    expect(run.lastAnswer?.ok, isTrue);
    run.undoMove();
    expect(run.pegs, original.pegs);
    cross(run, 2);
    run.selectSource(0);
    expect(run.carried, 2);
    cross(run, 2);
    expect(run.lastAnswer?.ok, isFalse);
    expect(run.moves, 1);
    expect(run.pegs, [
      [3, 2],
      [],
      [1],
    ]);
    run.undoMove();
    for (final move in route) {
      run.selectSource(move.from);
      cross(run, move.to);
    }
    expect(run.pegs.last, [3, 2, 1]);
    expect(run.phase, RunnerPhase.passed);
    expect(run.moves, 7);
    expect(run.stars, 3);
    expect(run.takeCues().last.kind, RunnerCueKind.won);
  });

  test(
    'each orbit gate uses the original 3D rotation verdict, not its glyph',
    () {
      for (var seed = 0; seed < 12; seed++) {
        final level = buildRotationFlight(seed: 'audit-$seed');
        for (final station in level.stations) {
          final rotation = station.rotation!;
          expect(station.gates.map((gate) => gate.glyph).toSet(), {
            FlightGlyph.ring,
          });
          final matches = [
            for (final option in rotation.options)
              isValidRotation(rotation.base, option.shape),
          ];
          expect(matches.where((match) => match), hasLength(1));
          expect(station.gates.map(station.accepts), matches);
        }
      }
      final run = SpaceRun(buildRotationFlight())..resume();
      for (var i = 0; i < 3; i++) {
        final station = run.station!;
        final correct = station.rotation!.correctIdx;
        final gate = station.gates[i == 0 ? (correct + 1) % 3 : correct];
        run.aim(gate.x / SpaceRun.maxX, gate.y / SpaceRun.maxY);
        for (
          var frame = 0;
          frame < 300 && run.gateResults.length == i;
          frame++
        ) {
          run.advance(.1);
        }
        expect(run.gateResults, hasLength(i + 1));
      }
      while (run.phase == RunnerPhase.running) {
        run.advance(.1);
      }
      expect(run.gateResults, [false, true, true]);
      expect(run.phase, RunnerPhase.passed);
    },
  );
}

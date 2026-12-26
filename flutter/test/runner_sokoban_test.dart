import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/sokoban_runner.dart';

import 'fixtures/runner_sokoban_path.dart';
import 'runner_counting_new_test.dart' show tickCounting;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'native Sokoban gates push both boards and preserve another engine owner',
    () async {
      final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
      expect(
        library.existsSync(),
        isTrue,
        reason: 'run bash tool/build_tatham.sh first',
      );
      final other = TathamEngine.open(library.path);
      expect(other.start(other.indexOf('Sokoban'), '10x8', 2), isTrue);
      final beforeMove = other.statePos;
      other.cursor(
        1,
      ); // Move an existing crate onto a goal in the suspended board.
      expect(other.statePos, beforeMove + 1);
      final foreign = other.saveGame();
      final foreignFrame = other.draw();
      expect(foreign, isNotNull);

      final tasks = await SokobanRunner.loadTasks();
      expect(tasks.intro.params, '5x4');
      expect(tasks.main.seed, 533773843);
      final run = SokobanRunner(
        TathamEngine.open(library.path),
        tasks.intro,
        tasks.main,
      )..resume();
      expect(other.ownsBoard, isTrue);
      expect(run.inTutorial, isTrue);
      expect(run.art!.tiles, hasLength(20));
      expect(run.score, 0);

      void cross(int column) {
        final station = run.road.nextRow;
        run.choose(column);
        tickCounting(run, 1.05);
        expect(run.road.nextRow, station + 1);
        expect(other.ownsBoard, isTrue);
        expect(other.statePos, beforeMove + 1);
      }

      cross(0); // A wall; the C engine rejects it and the crate never moves.
      expect(run.lastMoved, isFalse);
      expect(run.moves, 0);
      run.choose(3);
      expect(run.pushing, isTrue);
      tickCounting(run, .2);
      expect(run.inTutorial, isTrue);
      tickCounting(run, .85);
      expect(run.inTutorial, isFalse);
      expect(run.phase, RunnerPhase.running);
      expect(run.art!.tiles, hasLength(80));

      final initial = run.frame;
      cross(runnerSokobanLane[runnerSokobanPath[0]]!);
      expect(run.moves, 1);
      expect(run.frame, isNot(same(initial)));
      run.undoMove();
      expect(run.moves, 0);
      expect(other.saveGame(), foreign);
      expect(other.draw(), foreignFrame);

      for (final (i, direction) in runnerSokobanPath.split('').indexed) {
        cross(runnerSokobanLane[direction]!);
        expect(run.moves, i + 1);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, run.possible);
      expect(run.score, greaterThan(1));
      expect(
        other.draw(),
        foreignFrame,
        reason: 'the other route never gets the runner board',
      );
    },
  );
}

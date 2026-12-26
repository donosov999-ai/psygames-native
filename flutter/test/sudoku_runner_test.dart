import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/sudoku_runner.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'road never resets between stations, including after a wrong turn',
    () async {
      final levels = await SudokuLevels.load();
      final source = levels.boardFor(5, seed: 29)!;
      final run = SudokuRunner(source);
      final course = run.course;

      void cross(int lane) {
        final row = run.road.nextRow;
        run.choose(lane);
        for (var i = 0; i < 85 && run.road.nextRow == row; i++) {
          run.advance(.1);
        }
        expect(run.road.nextRow, row + 1);
        expect(run.course, same(course));
      }

      run.resume();
      cross((run.question!.correctLane + 1) % 3);
      expect(run.board.grid, source.puzzle);
      expect(run.takeCues().single.kind, RunnerCueKind.gateWrong);
      expect(run.score, 0);
      run.pause();
      final pausedAt = run.road.z;
      run.advance(.2);
      expect(run.road.z, pausedAt);
      run.resume();
      for (var i = 0; i < source.blanks; i++) {
        final previousZ = run.road.z;
        cross(run.question!.correctLane);
        expect(run.road.z, greaterThan(previousZ));
        expect(run.score, i + 1);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.progress, 1);
      expect(run.board.grid, source.solution);
      expect(run.takeCues().last.kind, RunnerCueKind.won);
      run.restart();
      expect(run.phase, RunnerPhase.ready);
      expect(run.board.grid, source.puzzle);
      expect(run.takeCues(), isEmpty);
    },
  );
}

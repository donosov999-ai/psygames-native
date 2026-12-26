import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/fixed_task.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;
import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;

/// Test oracle from the exact native first board, not a fixed replacement.
List<int> signpostPath(SignpostLinkRoad run) => withReference(run, (engine) {
  final desc = engine
      .saveGame()!
      .split('\n')
      .lastWhere((r) => r.startsWith('SOLVE'))
      .split(':')
      .last;
  final nums = [
    for (final m in RegExp(r'(\d+)[a-h]').allMatches(desc)) int.parse(m[1]!),
  ];
  expect(nums, hasLength(run.rows * run.columns));
  return [for (var n = 1; n <= nums.length; n++) nums.indexOf(n)];
});

List<int> inertiaPath(InertiaSlideRoad run) => withReference(run, (engine) {
  final line = engine
      .saveGame()!
      .split('\n')
      .lastWhere((r) => r.startsWith('SOLVE'))
      .split(':')
      .last;
  expect(line, matches(RegExp(r'^S[0-7]+$')));
  return [for (final char in line.substring(1).split('')) int.parse(char)];
});

bool isAngled(int d) => d.isOdd;

void sendDirection(TathamEngine e, int dir) {
  if (dir.isEven) {
    e.cursor([0, 3, 1, 2][dir ~/ 2]);
  } else {
    e.diagonal(['9', '3', '1', '7'][dir ~/ 2]);
  }
}

List<int> minePath(InertiaSlideRoad run) {
  final probe = freshEngine();
  return probe.withBoardPreserved(() {
    var pending = [(run.snapshot, <int>[])];
    for (var depth = 0; depth < 4; depth++) {
      final next = <(String, List<int>)>[];
      for (final (snapshot, path) in pending) {
        for (var d = 0; d < 8; d++) {
          expect(probe.restoreGame(run.game, snapshot), isTrue);
          final before = probe.statePos;
          sendDirection(probe, d);
          if (probe.statePos == before) continue;
          final travelled = [...path, d];
          probe.draw();
          if (probe.statusText.contains('DEAD!')) return travelled;
          if (probe.status == 0) next.add((probe.saveGame()!, travelled));
        }
      }
      pending = next;
    }
    throw StateError('The initial Inertia board has no mine within four moves');
  });
}

/// Pegs' native generator has no solver button. Replay a search over its
/// exact drawn layout, using the native game to accept each actual move.
List<(int, int)> pegPath(PegJumpRoad run) {
  final candidates = <(int, int, int)>[];
  final field = run.playable;
  for (final from in field) {
    for (final d in GridRoadDirection.values) {
      final middle = run.neighbour(from, d);
      if (middle == null) continue;
      final end = run.neighbour(middle, d);
      if (end != null && field.contains(middle) && field.contains(end)) {
        candidates.add((from, middle, end));
      }
    }
  }
  final stopped = <int>{};
  List<(int, int)>? visit(int mask) {
    if (mask & (mask - 1) == 0) return const [];
    if (!stopped.add(mask)) return null;
    for (final (from, middle, end) in candidates) {
      final clear = (1 << from) | (1 << middle);
      final target = 1 << end;
      if (mask & clear != clear || mask & target != 0) continue;
      final rest = visit((mask & ~clear) | target);
      if (rest == null) continue;
      final direction = GridRoadDirection.values.indexWhere(
        (d) => run.neighbour(from, d) == middle,
      );
      return [(from, direction), ...rest];
    }
    return null;
  }

  return visit(run.pegs.fold(0, (b, id) => b | 1 << id))!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  Future<({FixedPuzzleTask task, TathamEngine engine})> first(
    NativeRouteBoardKind kind,
  ) async {
    final engine = freshEngine();
    final task = await NativeRouteBoardRunner.loadTask(kind, engine: engine);
    final step = resolveSteps(
      PuzzleModes.all[kind.mode]!,
      engine,
      engine.indexOf(kind.mode),
    ).first;
    expect(task.params, step.params);
    expect(task.level, 1);
    return (task: task, engine: engine);
  }

  test(
    'Pegs: original first field, legal lanes, undo and one peg win',
    () async {
      final setup = await first(NativeRouteBoardKind.pegs);
      final run = PegJumpRoad(setup.task, setup.engine)..resume();
      expect(run.columns, 5);
      expect(run.pegs, hasLength(greaterThan(1)));
      final solution = pegPath(run);
      final (from, lane) = solution.first;
      run.selectBoardPoint(run.cellRect(from).center);
      final destination = run.destination(
        from,
        GridRoadDirection.values[lane],
      )!;
      expect(run.moves, 0);
      crossCounting(run, lane);
      expect(run.pegs, contains(destination));
      expect(run.pegs, isNot(contains(from)));
      run.undoNative();
      expect(run.pegs, contains(from));
      for (final (cell, lane) in solution) {
        run.selectBoardPoint(run.cellRect(cell).center);
        crossCounting(run, lane);
      }
      expect(run.pegs, hasLength(1));
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'Signpost: real links and native removal, full original sequence',
    () async {
      final setup = await first(NativeRouteBoardKind.signpost);
      final run = SignpostLinkRoad(setup.task, setup.engine)..resume();
      final solution = signpostPath(run);
      void link(int a, int b) {
        run.selectBoardPoint(run.cellRect(a).center);
        run.selectBoardPoint(run.cellRect(b).center);
        crossCounting(run, 1);
      }

      link(solution[0], solution[1]);
      expect(run.moves, 1);
      run.selectBoardPoint(run.cellRect(solution[0]).center);
      crossCounting(run, 0);
      expect(run.moves, 2);
      for (var i = 1; i < solution.length; i++) {
        // The author may close the last inferable link automatically.
        if (run.phase == RunnerPhase.passed) break;
        link(solution[i - 1], solution[i]);
      }
      expect(run.phase, RunnerPhase.passed);
      expect(run.status, 1);
    },
  );

  test('Inertia: native mine blocks steering, undo and all gems through eight directions', () async {
    final setup = await first(NativeRouteBoardKind.inertia);
    final run = InertiaSlideRoad(setup.task, setup.engine)..resume();
    expect(run.gems, greaterThan(0));
    final initial = run.gems;
    final solve = inertiaPath(run);
    expect(solve.where(isAngled), isNotEmpty);
    void travel(int d) {
      if (run.angled != isAngled(d)) run.changeBank();
      crossCounting(run, run.directions.indexOf(d));
    }

    final failure = minePath(run);
    for (final d in failure) {
      travel(d);
    }
    expect(run.dead, isTrue);
    expect(run.phase, RunnerPhase.running);
    expect(List.generate(4, run.canAim), everyElement(false));
    for (var i = 0; i < failure.length; i++) {
      run.undoNative();
    }
    expect(run.dead, isFalse);
    expect(run.gems, initial);
    for (final d in solve) {
      // The solver's path can return to its start after collecting every
      // gem; a normal game ends the instant the final gem is collected.
      if (run.phase == RunnerPhase.passed) break;
      travel(d);
    }
    expect(run.gems, 0);
    expect(run.phase, RunnerPhase.passed);
  });
}

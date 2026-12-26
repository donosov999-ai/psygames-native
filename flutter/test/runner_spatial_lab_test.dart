import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/runner_cues.dart';
import 'package:psygames_flutter/games/runner/spatial_lab_runner.dart';
import 'package:psygames_flutter/games/spatial_lab/board.dart';
import 'package:psygames_flutter/games/spatial_lab/deal.dart';
import 'package:psygames_flutter/games/spatial_lab/net.dart';
import 'package:psygames_flutter/games/spatial_lab/netslide.dart';
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

int cellFor(SpatialLabRunner run, Command command) => switch (command.kind) {
  CommandKind.block => run.board.at(command.row, command.col),
  CommandKind.tile => command.index,
  CommandKind.row => run.board.at(command.index, 0),
  CommandKind.column => run.board.at(0, command.index),
};

int laneFor(SpatialLabRunner run, Command command) =>
    Iterable<int>.generate(run.question!.choices.length)
        .firstWhere((lane) => run.commandFor(lane) == command);

({int cell, int lane, Command command}) detour(SpatialLabRunner run) {
  final original = run.selection;
  for (var cell = 0; cell < run.possible; cell++) {
    if (!run.maySelect(cell)) continue;
    run.selectCell(cell);
    for (var lane = 0; lane < run.question!.choices.length; lane++) {
      final command = run.commandFor(lane);
      if (command == null) continue;
      final next = apply(run.board, command);
      if (labWon(run.mode, next) ||
          next.cells.indexed.every((e) => e.$2 == run.board.cells[e.$1])) {
        continue;
      }
      run.selectCell(original);
      return (cell: cell, lane: lane, command: command);
    }
  }
  throw StateError('No reversible detour');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mode in LabMode.values) {
    test(
      '${mode.name}: source board, physical crossing, pause, reversible detour and victory',
      () async {
        final run = await SpatialLabRunner.load(mode, 174)
          ..resume();
        final original = run.board;
        expect(run.task.level, 1);
        expect(run.board.width, 3);
        expect(run.board.height, 3);
        expect(labWon(mode, original), isFalse);
        expect(run.board.cells, run.task.initial.cells);
        expect(labWon(mode, replay(original, run.task.solution)), isTrue);
        expect(run.question!.choices, hasLength(run.shifts ? 4 : 3));
        tickCounting(run, 4);
        expect(run.road.z, 0);
        final wrong = detour(run);
        run.selectCell(wrong.cell);
        final selected = run.selection;
        if (!run.shifts) {
          run.choose(1);
          tickCounting(run, 3);
          expect(run.moves, 0);
          expect(run.road.z, 0);
        }
        run.choose(wrong.lane);
        expect(run.moves, 0, reason: 'steering alone cannot change the board');
        tickCounting(run, .26);
        run.selectCell((selected + 1) % run.possible);
        expect(
          run.selection,
          selected,
          reason: 'a departing move retains its target',
        );
        run.pause();
        final pausedAt = run.road.z;
        tickCounting(run, 4);
        expect(run.road.z, pausedAt);
        expect(run.moves, 0);
        run.resume();
        cross(run, wrong.lane);
        expect(run.deal.state.past, [wrong.command]);
        final changed = apply(original, wrong.command);
        expect(run.board.cells, changed.cells);
        expect(run.phase, RunnerPhase.running);
        expect(run.takeCues().single.kind, RunnerCueKind.boardMove);
        final distance = run.road.z;
        run.undo();
        expect(run.board.cells, original.cells);
        expect(run.moves, 0);
        expect(run.road.z, distance);
        run.redo();
        expect(run.board.cells, changed.cells);
        expect(run.road.z, distance);
        run.undo();
        for (final command in run.task.solution) {
          run.selectCell(cellFor(run, command));
          cross(run, laneFor(run, command));
        }
        expect(run.phase, RunnerPhase.passed);
        expect(run.score, run.possible);
        if (run.pipes) expect(run.leaks, 0);
        expect(run.progress, 1);
        expect(run.deal.state.future, isEmpty);
        run.restart();
        expect(run.phase, RunnerPhase.ready);
        expect(run.board.cells, original.cells);
      },
    );
  }

  test('fixed pipes cannot become the source of a move', () async {
    final run = await SpatialLabRunner.load(LabMode.net, 174)
      ..resume();
    final selection = run.selection;
    expect(run.task.locked, isNotEmpty);
    for (final locked in run.task.locked) {
      expect(run.maySelect(locked), isFalse);
      run.selectCell(locked);
      expect(run.selection, selection);
    }
  });

  test(
    'netslide follows the travelling source rather than assuming tile zero',
    () async {
      final run = await SpatialLabRunner.load(LabMode.netslide, 174)
        ..resume();
      final source = sourceAt(run.board);
      run.selectCell(source);
      cross(run, 0);
      final moved = sourceAt(run.board);
      expect(moved, isNot(source));
      final water = network(run.board, moved);
      expect(run.connected, water.connected);
      expect(run.leaks, water.leaks);
    },
  );

  test(
    'all four entries are localized in the bundled Russian and English copy',
    () async {
      for (final locale in ['ru', 'en']) {
        await L.load(locale);
        for (final key in [
          'runnerTwiddle',
          'runnerNet',
          'runnerSixteen',
          'runnerNetslide',
          'runnerLabLeaks',
        ]) {
          expect(L.t(key), isNot(key));
          if (key != 'runnerLabLeaks') {
            expect(L.t('${key}Desc'), isNot('${key}Desc'));
          }
        }
      }
    },
  );
}

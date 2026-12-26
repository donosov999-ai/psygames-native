import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/runner/native_route_board_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_native_route_board_test.dart'
    show ensureTestEngine, freshEngine, withReference;
import 'runner_reading_test.dart' show cross;

const sudokuCellFirst = {
  NativeRouteBoardKind.unruly: '8x8dt',
  NativeRouteBoardKind.singles: '5x5de',
  NativeRouteBoardKind.undead: '4x4de',
  NativeRouteBoardKind.keen: '4de',
};

Future<SudokuCellRoad> loadSudokuCell(NativeRouteBoardKind kind) async {
  final task = await NativeRouteBoardRunner.loadTask(kind);
  final engine = freshEngine();
  return switch (kind) {
    NativeRouteBoardKind.unruly => UnrulyCellRoad(task, engine),
    NativeRouteBoardKind.singles => SinglesCellRoad(task, engine),
    NativeRouteBoardKind.undead => UndeadCellRoad(task, engine),
    NativeRouteBoardKind.keen => KeenCellRoad(task, engine),
    _ => throw ArgumentError.value(kind),
  };
}

/// Reference witness comes from solving a separate instance of the real
/// puzzle. The run must still succeed without ever calling Solve on its board.
Map<int, int> sourceCellMoves(SudokuCellRoad run) =>
    withReference(run, (engine) {
      // Undead draws the solution but deliberately refuses to count Solve as
      // a win. The normal-input replay below must still return status 1.
      expect(engine.status, run is UndeadCellRoad ? 0 : 1);
      final solved = PuzzleFrame.parse(engine.draw());
      int? index(Offset o) => run.cellAt(o);
      final result = <int, int>{};
      switch (run.kind) {
        case NativeRouteBoardKind.unruly:
        case NativeRouteBoardKind.singles:
          final binary = run.kind == NativeRouteBoardKind.unruly;
          final side = binary ? run.tile - 1 : run.tile;
          for (final t in solved.ops.whereType<OpRect>()) {
            if (t.w != side || t.h != side) continue;
            final cell = index(Offset(t.x + side / 2, t.y + side / 2));
            if (!run.editable.contains(cell)) continue;
            if (binary && (t.colour == 3 || t.colour == 6)) {
              result[cell!] = t.colour == 3 ? 0 : 1;
            }
            if (!binary && t.colour == 3) result[cell!] = 0;
          }
        case NativeRouteBoardKind.keen:
          for (final t in solved.ops.whereType<OpText>()) {
            final digit = int.tryParse(t.text);
            final cell = index(Offset(t.x.toDouble(), t.y.toDouble()));
            if (t.size == run.tile ~/ 2 &&
                digit != null &&
                run.editable.contains(cell)) {
              result[cell!] = digit - 1;
            }
          }
        case NativeRouteBoardKind.undead:
          for (final stamp in puzzleSpriteStamps(solved, 'Undead').values) {
            final cell = index(stamp.box.center);
            if (!run.editable.contains(cell)) continue;
            result[cell!] = switch (stamp.piece.name) {
              'ghost' => 0,
              'vampire' => 1,
              'zombie' => 2,
              _ => throw StateError('Unexpected source monster'),
            };
          }
        default:
          throw StateError('Unrecognized field');
      }
      expect(result, isNotEmpty);
      if (run is! SinglesCellRoad) expect(result.length, run.editable.length);
      return result;
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureTestEngine);

  test('Sudoku flag adds four standalone route cards without replacing ordinary games', () async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    final hub = HybridApp.native['/games/sudoku-hub']!(state) as HubScreen;
    expect(HybridApp.native.containsKey('/games/puzzles'), isTrue);
    for (final name in ['unruly', 'singles', 'undead', 'keen']) {
      final path = '/games/$name-runner';
      expect(HybridApp.native.containsKey(path), runnerPilotEnabled);
      expect(
        hub.additionalCards.any((card) => card.route == path),
        runnerPilotEnabled,
      );
    }
  });

  for (final entry in sudokuCellFirst.entries) {
    test(
      '${entry.key.mode}: source difficulty, undo and native victory through gates',
      () async {
        final run = await loadSudokuCell(entry.key)
          ..resume();
        expect(run.task.params, entry.value);
        expect(run.task.level, 1);
        final winning = sourceCellMoves(run);
        if (run.editable.length < run.area) {
          final immutable = List.generate(
            run.area,
            (i) => i,
          ).firstWhere((i) => !run.editable.contains(i));
          run.selectBoardPoint(run.cellRect(immutable).center);
          expect(run.selection, isNull);
        }
        final (cell, correct) = (
          winning.entries.first.key,
          winning.entries.first.value,
        );
        void pick(int at) => run.selectBoardPoint(run.cellRect(at).center);
        final before = Map.of(run.marks);
        if (run is KeyedSudokuCellRoad) run.changeTool();
        pick(cell);
        expect(run.moves, 0);
        cross(run, run is SinglesCellRoad ? 1 : correct);
        expect(run.moves, 1);
        if (run is KeyedSudokuCellRoad) {
          expect(
            run.marks[cell],
            isNull,
            reason: 'a pencil note is not a real placement',
          );
          run.changeTool();
        }
        if (run is SinglesCellRoad) {
          expect(run.marks[cell], 2);
          pick(cell);
          expect(run.canAim(0), isFalse);
          expect(run.canAim(2), isTrue);
        }
        run.undoNative();
        expect(run.moves, 0);
        expect(run.marks, before);
        // Put a real mark down and erase it through an actual gate before
        // demonstrating that the ordinary move graph can reach a win.
        pick(cell);
        cross(run, correct);
        expect(run.moves, 1);
        expect(run.marks.containsKey(cell), isTrue);
        pick(cell);
        cross(run, run.gates.indexOf(SudokuCellRoad.erase));
        expect(run.moves, 2);
        expect(run.marks, before);
        for (final e in winning.entries) {
          pick(e.key);
          cross(run, e.value);
          if (run.status > 0) break;
        }
        expect(run.status, 1);
        expect(run.phase, RunnerPhase.passed);
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_run/road_3d.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/road_theme.dart';
import 'package:psygames_flutter/games/runner/sudoku_variant_road.dart';
import 'package:psygames_flutter/games/runner/sudoku_variant_road_hud.dart';

import '../test/runner_sudoku_variants_test.dart'
    show blankCells, sudokuVariants, verifyExtraRule;
import 'runner_followup_ios_test.dart' show drive, result;
import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;
import 'runner_sudoku_areas_ios_test.dart' show press;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final e in sudokuVariants.entries) {
    testWidgets(
      '${e.key.slug}: source clues, chosen cargo and a complete native run',
      (tester) async {
        await openPilot(tester, e.key.slug);
        final hud = find.byType(SudokuVariantRoadHud);
        await until(tester, hud);
        final run = tester.widget<SudokuVariantRoadHud>(hud).run;
        final board = key('runner-sudoku-variant-board');
        expect(run.variant, e.value);
        expect(run.board.level, 1);
        expect(board.hitTestable(), findsOneWidget);
        switch (run.variant) {
          case SudokuRoadVariant.towers:
            expect(
              find.descendant(
                of: board,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Text &&
                      w.key.toString().contains('clue_') &&
                      (w.data?.isNotEmpty ?? false),
                ),
              ),
              findsWidgets,
            );
          case SudokuRoadVariant.unequal:
            expect(
              find.descendant(
                of: board,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Text && const ['‹', '›', '⌃', '⌄'].contains(w.data),
                ),
              ),
              findsWidgets,
            );
          case SudokuRoadVariant.killer:
            expect(
              find.descendant(
                of: board,
                matching: find.byWidgetPredicate(
                  (w) => w is Text && w.key.toString().contains('cage-sum-'),
                ),
              ),
              findsWidgets,
            );
          case SudokuRoadVariant.junior:
            expect(
              find.descendant(
                of: hud,
                matching: find.byWidgetPredicate(
                  (w) =>
                      w is Image &&
                      w.image is AssetImage &&
                      (w.image as AssetImage).assetName.startsWith(
                        'assets/pairs/animals/',
                      ),
                ),
              ),
              findsWidgets,
            );
        }

        Future<void> prepare(GridAddress at, int number) async {
          await press(
            tester,
            number == 0
                ? 'runner-sudoku-erase-cargo'
                : 'runner-sudoku-carry-$number',
          );
          await press(tester, 'cell_${at.r}_${at.c}');
          expect(run.gates, contains(run.cellName(at)));
          final scene = tester.widget<Road3d>(find.byType(Road3d));
          if (run.animals) {
            expect(scene.theme?.avatar, RunnerRoadAvatar.sudokuAnimal);
            expect(scene.avatarNumber, run.animalId);
          } else {
            expect(scene.avatarNumber, number);
          }
        }

        final cell = blankCells(run).first;
        final value = run.board.solution[cell.r][cell.c];
        final wrong = value % run.board.n + 1;
        await prepare(cell, wrong);
        expect(run.moves, 0);
        await tester.tap(key('field-only-pause').hitTestable());
        // The renderer still schedules display frames while the game's
        // position is frozen. Wait for the pause control, not for zero frames.
        await until(tester, key('pause-resume').hitTestable());
        final roadPosition = run.road.z;
        await tester.pump(const Duration(milliseconds: 400));
        expect(run.road.z, roadPosition);
        expect(run.moves, 0);
        await press(tester, 'pause-resume');
        await until(tester, key('runner-pilot-steering'));
        await drive(tester, run, cell.c % 3, realtime: true);
        expect(run.grid[cell.r][cell.c], wrong);
        expect(run.errors, 1);
        expect(key('runner-cue-gateWrong'), findsOneWidget);
        await press(tester, 'runner-sudoku-variant-undo');
        expect(run.grid[cell.r][cell.c], 0);
        expect(run.errors, 1);
        for (final at in blankCells(run)) {
          final correct = run.board.solution[at.r][at.c];
          await prepare(at, correct);
          await drive(tester, run, at.c % 3);
          expect(run.grid[at.r][at.c], correct);
        }
        expect(run.phase, RunnerPhase.passed);
        expect(run.road.mistakes, run.errors);
        verifyExtraRule(run);
        await result(tester);
      },
    );
  }
}

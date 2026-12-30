import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/rectangle_modes.dart';
import 'package:psygames_flutter/games/sudoku/rules.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/games/sudoku/variant_boards.dart';
import 'package:psygames_flutter/games/sudoku/variant_modes.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Варианты лестницы «Судоку» отдельными режимами (решение Дениса 30.12.2026): в уровнях они
/// остаются, а режим открывает то же правило сам по себе и продолжает его досками посложнее.
void main() {
  setUpAll(() async => L.load('ru'));
  TestWidgetsFlutterBinding.ensureInitialized();

  test('десять уровней: сначала ступени лестницы, дальше свои, без повторов', () async {
    final ladder = await SudokuLevels.load();
    expect(sudokuVariantModes, hasLength(31));
    for (final mode in sudokuVariantModes) {
      final boards = await loadVariantBoards(mode, ladder);
      final old = variantLadderLevels(ladder, mode);
      expect(boards.authoredSteps(mode), sudokuVariantLevels, reason: mode.name);
      final seen = <String>{};
      for (var step = 1; step <= sudokuVariantLevels; step++) {
        final count = boards.boardsFor(mode, step);
        expect(count, greaterThanOrEqualTo(4), reason: '${mode.name} $step');
        for (var i = 0; i < count; i++) {
          final b = boards.boardAt(mode, step, i)!;
          expect(b.step, step);
          expect(seen.add('${b.puzzle}'), isTrue, reason: '${mode.name} $step/$i: повтор доски');
          if (step <= old.length) {
            expect(b.puzzle, ladder.boardAt(old[step - 1], i)!.puzzle);
          }
          for (var r = 0; r < b.n; r++) {
            for (var c = 0; c < b.n; c++) {
              final v = b.solution[r][c];
              if (b.puzzle[r][c] != 0) expect(b.puzzle[r][c], v);
              if (mode == SideMode.schrodinger) continue; // коды пар, своя проверка выгрузки
              final rest = [for (final row in b.solution) [...row]];
              rest[r][c] = 0;
              expect(
                isValid(rest, r, c, v, b.n, b.br, b.bc, variant: mode.name, geometry: b.geometry),
                isTrue,
                reason: '${mode.name} $step/$i: решение нарушает правило в $r,$c',
              );
            }
          }
        }
      }
    }
  });

  test('ступень техник новых уровней не падает и не ниже середины лестницы', () async {
    final ladder = await SudokuLevels.load();
    int middle(List<int> xs) => (xs..sort())[xs.length ~/ 2];
    for (final mode in sudokuVariantModes) {
      final boards = await loadVariantBoards(mode, ladder);
      final old = variantLadderLevels(ladder, mode).length;
      int tier(int from, int to) => middle([
        for (var s = from; s <= to; s++)
          for (var i = 0; i < boards.boardsFor(mode, s); i++) boards.boardAt(mode, s, i)!.tier!,
      ]);
      expect(tier(sudokuVariantLevels, sudokuVariantLevels), greaterThanOrEqualTo(tier(1, old)),
          reason: mode.name);
      for (var s = old + 2; s <= sudokuVariantLevels; s++) {
        expect(tier(s, s), greaterThanOrEqualTo(tier(s - 1, s - 1)), reason: '${mode.name} $s');
      }
    }
  });

  test('у режима есть адрес, место в семье, имя и своё правило', () async {
    final family = sudokuModeGroups.firstWhere((g) => g.titleKey == 'worldSudokuFamily');
    final names = <String>{};
    for (final mode in sudokuVariantModes) {
      final route = sudokuVariantRoute(mode);
      expect(HybridApp.native, contains(route));
      expect(sideModeFrom(mode.name), mode);
      expect(family.routes, contains(route));
      expect(family.setupLevelLimits[route], sudokuVariantLevels);
      expect(L.has(sudokuVariantNameKey(mode)), isTrue, reason: mode.name);
      expect(names.add(L.t(sudokuVariantNameKey(mode))), isTrue);
      expect(L.has(GameRules.fullKeyFor(route)!), isTrue);
    }
    expect({for (final m in sudokuVariantModes) GameRules.fullKeyFor(sudokuVariantRoute(m))}, hasLength(31));
  });

  testWidgets('в тропу идут только новые уровни, сами по себе они выключены', (tester) async {
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await tester.runAsync(() async {
      final ladder = await SudokuLevels.load();
      final trail = (await openSudokuTrail(state, ladder))!;
      expect(trail.canConfigure, isTrue);
      final all = {
        for (final route in trail.roster.routes) route,
      };
      for (final mode in sudokuVariantModes) {
        final route = sudokuVariantRoute(mode);
        expect(all, contains(route));
        final old = variantLadderLevels(ladder, mode).length;
        final listed = [
          for (final MapEntry(key: id, value: game) in trail.roster.byTask.entries)
            if (game == route)
              for (var n = 1; n <= sudokuVariantLevels; n++)
                if (id == SudokuTrailStep(route, n).taskId) n,
        ]..sort();
        expect(listed, [for (var n = old + 1; n <= sudokuVariantLevels; n++) n], reason: mode.name);
        expect(trail.enabledGames, isNot(contains(route)));
      }
    });
  });

  for (final mode in sudokuVariantModes) {
    testWidgets('${mode.name}: решается касаниями, лестница не тронута', (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_sudoku_${mode.name}_level___shared__': '9',
        'psygames_sudoku_level___shared__': '42',
      });
      final state = await SharedState.open();
      late final SideModes boards;
      await tester.runAsync(() async {
        boards = await loadVariantBoards(mode);
        await tester.pumpWidget(MaterialApp(home: SudokuScreen(state: state, mode: mode)));
        for (var i = 0; i < 100; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (find.byType(SudokuBoardView).evaluate().isNotEmpty) break;
        }
      });
      await tester.pump();
      expect(find.text(L.t(sudokuVariantNameKey(mode))), findsWidgets);
      final view = tester.widget<SudokuBoardView>(find.byType(SudokuBoardView).first).board;
      expect(view.variant, mode.name);
      expect(
        [for (var i = 0; i < boards.boardsFor(mode, 9); i++) '${boards.boardAt(mode, 9, i)!.puzzle}'],
        contains('${view.puzzle}'),
        reason: 'открылся девятый уровень режима',
      );
      final left = {
        for (var r = 0; r < view.n; r++)
          for (var c = 0; c < view.n; c++)
            if (view.puzzle[r][c] == 0) (r, c),
      };
      // Под туманом клетка открывается соседями, поэтому идём кругами.
      for (var round = 0; round < 81 && left.isNotEmpty; round++) {
        for (final (r, c) in left.toList()) {
          final grid = tester.widget<SudokuBoardView>(find.byType(SudokuBoardView).first).grid;
          final fog = view.geometry.fog;
          if (fog != null && !fogRevealed(fog, grid, view.solution)[r][c]) continue;
          await tester.tap(find.byKey(Key('cell_${r}_$c')));
          await tester.pump();
          final v = view.solution[r][c];
          for (final d in mode == SideMode.schrodinger ? schroDigits(v) : [v]) {
            await tester.tap(find.byKey(Key('digit${d == 10 ? 0 : d}')));
            await tester.pump();
          }
          left.remove((r, c));
        }
      }
      expect(left, isEmpty);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(state.get('psygames_sudoku_${mode.name}_level___shared__'), '10');
      expect(state.get('psygames_sudoku_level___shared__'), '42', reason: 'лестница на месте');
      expect(tester.takeException(), isNull);
    });
  }

  for (final mode in sudokuVariantModes) {
    testWidgets('${mode.name}: ушёл посреди доски — вернулся к ней же', (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const ladderSlot = 'psygames_resume_sudoku___shared__';
      const ladderSnapshot = '{"v":4,"savedAt":1,"state":{"mode":"levels"}}';
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_sudoku_${mode.name}_level___shared__': '9',
        ladderSlot: ladderSnapshot,
      });
      final state = await SharedState.open();
      Future<SudokuBoardView> open() async {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(home: SudokuScreen(key: UniqueKey(), state: state, mode: mode)),
          );
          for (var i = 0; i < 100; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 20));
            if (find.byType(SudokuBoardView).evaluate().isNotEmpty) break;
          }
        });
        await tester.pump();
        return tester.widget<SudokuBoardView>(find.byType(SudokuBoardView).first);
      }

      final first = await open();
      final board = first.board;
      final fog = board.geometry.fog;
      final seen = fog == null ? null : fogRevealed(fog, first.grid, board.solution);
      final (r, c) = [
        for (var r = 0; r < board.n; r++)
          for (var c = 0; c < board.n; c++)
            if (board.puzzle[r][c] == 0 && (seen == null || seen[r][c])) (r, c),
      ].first;
      await tester.tap(find.byKey(Key('cell_${r}_$c')));
      await tester.pump();
      final v = board.solution[r][c];
      for (final d in mode == SideMode.schrodinger ? schroDigits(v) : [v]) {
        await tester.tap(find.byKey(Key('digit${d == 10 ? 0 : d}')));
        await tester.pump();
      }
      final before = '${tester.widget<SudokuBoardView>(find.byType(SudokuBoardView).first).grid}';
      expect(before, isNot('${board.puzzle}'), reason: 'ход лёг на доску');
      await tester.runAsync(() async {
        await tester.pumpWidget(const SizedBox());
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      expect(state.get('psygames_resume_sudoku_${mode.name}___shared__'), isNotNull);
      final again = await open();
      expect('${again.board.puzzle}', '${board.puzzle}', reason: 'та же доска');
      expect('${again.grid}', before, reason: 'ход на месте');
      expect(state.get(ladderSlot), ladderSnapshot, reason: 'партия лестницы не тронута');
    });
  }
}

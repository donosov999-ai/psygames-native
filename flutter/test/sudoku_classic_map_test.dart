import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/sudoku/classic_map.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/one_map.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart' show LevelSetupTrail;
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Классика и «Судоку Тэтхэма» — одна карта (Денис, 24.12.2026).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Имена — как в tool/build_tatham.sh: проверка GitHub идёт на Linux.
  final library = 'build/tatham/libtatham.${Platform.isMacOS ? 'dylib' : 'so'}';
  const step = 'psygames_sudoku_classic_step___shared__';
  const solo = 'psygames_puzzles_solo_level___shared__';
  const soloStars = 'psygames_puzzles_solo_stars___shared__';
  const soloEasy = 'psygames_puzzles_solo_sizes_level___shared__';
  late ClassicBoards boards;

  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
    TathamEngine.debugLibraryPath = library;
    boards = ClassicBoards(await SideModes.load(), await SudokuLevels.load());
  });
  tearDownAll(() => TathamEngine.debugLibraryPath = null);
  tearDown(GamePreset.clear);

  Future<SharedState> state([Map<String, String> saved = const {}]) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48', ...saved});
    return SharedState.open();
  }

  int place(int tatham) => classicOneMap.indexWhere((e) => e.level == 0 && e.tatham == tatham) + 1;

  test('48 places: six sizes, 31 bank levels and Tatham 2–12, difficulty never falls', () {
    expect(classicOneMap, hasLength(48));
    expect([for (final e in classicOneMap) if (e.level == 0) e.tatham], [for (var i = 2; i <= 12; i++) i]);
    expect([for (final e in classicOneMap) if (e.level > 0) e.level], [for (var i = 1; i <= 37; i++) i]);
    final ratings = [for (final e in classicOneMap.skip(6)) e.rating!];
    expect(ratings, [...ratings]..sort());
    expect(PuzzleModes.all['Solo']!.steps, hasLength(12), reason: 'новая ступень Тэтхэма обязана встать на карту');
  });

  test('every place deals a plain valid board; Tatham places come from his engine', () {
    for (var at = 1; at <= classicOneMap.length; at++) {
      for (final seed in [1, 77]) {
        final b = boards.board(at, seed: seed)!;
        expect(b.step, at);
        expect(b.n, at <= 6 ? at + 3 : 9);
        for (var i = 0; i < b.n; i++) {
          expect(b.solution[i].toSet(), hasLength(b.n));
          expect({for (final row in b.solution) row[i]}, hasLength(b.n));
          for (var c = 0; c < b.n; c++) {
            expect(b.puzzle[i][c], anyOf(0, b.solution[i][c]));
          }
        }
        expect('${boards.board(at, seed: seed)!.puzzle}', '${b.puzzle}', reason: 'одно зерно — одна доска');
      }
    }
    final engine = TathamEngine.open(library);
    for (final e in classicOneMap.where((e) => e.level == 0)) {
      final own = PuzzleModes.all['Solo']!.steps[e.tatham! - 1];
      expect(engine.start(engine.indexOf('Solo'), own.params, own.seed ?? 5), isTrue);
      final desc = RegExp(r'^DESC *:\d+:(.*)$', multiLine: true).firstMatch(engine.saveGame()!)![1]!;
      expect('${boards.board(place(e.tatham!), seed: 5, authored: true)!.puzzle}', '${soloGrid(desc)}');
    }
  });

  test('without the engine Tatham places fall back to a board of the same difficulty', () async {
    final bare = ClassicBoards(await SideModes.load(), await SudokuLevels.load(), enginePath: '/нет');
    for (var t = 2; t <= 12; t++) {
      expect(bare.board(place(t), seed: 3), isNotNull);
    }
  });

  test('a new player walks all 48 places in order', () async {
    final s = await state();
    final p = SudokuMapProgress.classic(s);
    for (var i = 1; i <= 48; i++) {
      expect((p.current, p.best), (i, i));
      await p.recordWin(i, 2);
    }
    expect(p.current, 48);
    expect(await p.readStars(), {for (var i = 1; i <= 48; i++) i: 2});
    expect((s.get(step), s.get(solo)), ('37', '12'));
  });

  test('who went further in either game stays there; the start counts without stars', () async {
    var p = SudokuMapProgress.classic(await state({step: '6', 'psygames_sudoku_classic_stars___shared__': '{"6":3}'}));
    expect(p.current, 7);
    for (var t = 2; t <= 12; t++) {
      p = SudokuMapProgress.classic(await state({solo: '$t', soloStars: '{"1":3}'}));
      expect((p.current, p.best), (place(t), place(t)));
      expect(await p.readStars(), {6: 3}, reason: 'звёзды только за сыгранное');
    }
    p = SudokuMapProgress.classic(await state({soloEasy: '4', step: '2'}));
    expect((p.current, p.best), (4, 4));
    p = SudokuMapProgress.classic(await state({solo: '5'}));
    await p.recordWin(place(5), 3);
    expect(p.current, place(5) + 1);
  });

  String soloSave(TathamEngine engine, List<String> moves) {
    final own = PuzzleModes.all['Solo']!.steps[3];
    engine.start(engine.indexOf('Solo'), own.params, 9);
    final head = engine.saveGame()!.split('\n').where((l) => !l.startsWith('NSTATES') && !l.startsWith('STATEPOS') && l.isNotEmpty);
    return [
      ...head, 'NSTATES :${'${moves.length + 1}'.length}:${moves.length + 1}',
      'STATEPOS:${'${moves.length + 1}'.length}:${moves.length + 1}',
      for (final m in moves) 'MOVE    :${m.length}:$m', '',
    ].join('\n');
  }

  test('an unfinished Tatham game becomes a game of our screen', () {
    final engine = TathamEngine.open(library);
    final first = soloGrid(RegExp(r'^DESC *:\d+:(.*)$', multiLine: true).firstMatch(soloSave(engine, []))![1]!)!;
    final free = [for (var r = 0; r < 9; r++) for (var c = 0; c < 9; c++) if (first[r][c] == 0) (r, c)];
    final (r, c) = free[0];
    final (pr, pc) = free[1];
    final save = soloSave(engine, ['R$c,$r,7', 'P$pc,$pr,3', 'P$pc,$pr,5', 'P$pc,$pr,3']);
    expect(engine.restoreGame(engine.indexOf('Solo'), save), isTrue, reason: 'запись, которую читает и сам движок');
    final got = sudokuFromSnapshot(
      soloResume({'snapshot': save, 'elapsedMs': 65000}, place(4))!, mode: 'classic')!;
    expect((got.level, got.elapsed, got.grid[r][c], got.marks[pr][pc]), (place(4), 65, 7, 1 << 4));
    expect(got.puzzle, first);
    expect(soloResume({'snapshot': save, 'elapsedMs': 1, 'lesson': true}, place(4)), isNull);
    expect(soloResume({'snapshot': save, 'elapsedMs': 1}, place(3)), isNull, reason: 'чужая ступень');
  });

  testWidgets('the unfinished Tatham game opens on our screen, home shows the place', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final save = soloSave(TathamEngine.open(library), []);
    final first = soloGrid(RegExp(r'^DESC *:\d+:(.*)$', multiLine: true).firstMatch(save)![1]!)!;
    late SharedState s;
    await t.runAsync(() async => s = await state({
      solo: '4',
      'psygames_resume_puzzles_native_puzzles_solo___shared__': jsonEncode({
        'v': 1, 'savedAt': DateTime.now().millisecondsSinceEpoch,
        'state': {'scope': 'level:9', 'snapshot': save, 'elapsedMs': 5000},
      }),
    }));
    LevelLadder.newScreen();
    GamePreset.set(HybridApp.queryOf('/games/sudoku-classic'));
    await t.pumpWidget(MaterialApp(home: HybridApp.native['/games/sudoku-classic']!(s)));
    Future<void> until(Finder f) async {
      for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(f, findsWidgets);
    }

    await until(find.byType(LevelSetupTrail));
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current, place(4));
    expect(t.widget<SudokuBoardView>(find.byType(SudokuBoardView)).board.puzzle, first);
    await t.tap(find.byKey(const Key('game-start')));
    await until(find.byKey(const Key('cell_0_0')));
    expect(t.widget<SudokuBoardView>(find.byType(SudokuBoardView)).board.puzzle, first);
    expect(find.text('${place(4)}/48'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a real win on a Tatham board is saved in his record and leads on', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late SharedState s;
    await t.runAsync(() async => s = await state({solo: '2'}));
    LevelLadder.newScreen();
    GamePreset.set(HybridApp.queryOf('/games/sudoku-classic?auto=1'));
    await t.pumpWidget(MaterialApp(home: HybridApp.native['/games/sudoku-classic']!(s)));
    Future<void> until(Finder f) async {
      for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(f, findsWidgets);
    }

    await until(find.byKey(const Key('cell_0_0')));
    final board = t.widget<SudokuBoardView>(find.byType(SudokuBoardView)).board;
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        if (board.puzzle[r][c] != 0) continue;
        await t.tap(find.byKey(Key('cell_${r}_$c')));
        await t.pump();
        await t.tap(find.byKey(Key('digit${board.solution[r][c]}')));
        await t.pump();
      }
    }
    await until(find.byKey(const Key('next')));
    expect(s.get(soloStars), contains('"2":3'));
    await t.tap(find.byKey(const Key('next')));
    await t.pump(const Duration(milliseconds: 400));
    await until(find.text('${place(2) + 1}/48'));
    await t.pumpWidget(const SizedBox());
  });
}

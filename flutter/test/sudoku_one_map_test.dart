import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/grade.dart';
import 'package:psygames_flutter/games/cats/ladder.dart';
import 'package:psygames_flutter/games/cats/one_map.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/sudoku/junior.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/one_map.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Одна карта вместо «Полегче» и обычных уровней: классика, детское, «Кошки»
/// (Денис, 24.12.2026). Сохранения обеих прежних дорожек читаются и не теряются.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kidsStep = 'psygames_sudoku_junior_level___shared__';
  const kidsStars = 'psygames_sudoku_junior_stars___shared__';
  const easyStep = 'psygames_sudoku_animals_growth_step___shared__';
  const easyStars = 'psygames_sudoku_animals_growth_stars___shared__';
  const classicStep = 'psygames_sudoku_classic_step___shared__';
  const classicEasy = 'psygames_sudoku_classic_growth_step___shared__';
  late KidsBoards kids;
  late SideModes modes;
  late List<SudokuMapStep> junior;

  setUpAll(() async {
    await L.load('ru');
    kids = await KidsBoards.load();
    modes = await SideModes.load();
    junior = juniorOneMap(kids, modes);
  });
  tearDown(GamePreset.clear);

  Future<SharedState> state([Map<String, String> saved = const {}]) {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48', ...saved});
    LevelLadder.newScreen();
    return SharedState.open();
  }

  int place(List<SudokuMapStep> map, bool size, int level) =>
      map.indexWhere((e) => e.size == size && e.level == level) + 1;

  test('junior map holds every level of both tracks once, fields only grow', () {
    expect(junior.where((e) => e.size).map((e) => e.level), [1, 2, 3, 4, 5, 6]);
    expect(junior.where((e) => !e.size).map((e) => e.level), [for (var i = 1; i <= 12; i++) i]);
    var n = 0;
    for (var p = 1; p <= junior.length; p++) {
      final boards = [for (var i = 0; i < 12; i++) juniorMapBoard(junior, kids, modes, p, i)!];
      expect(boards.map((b) => b.n).toSet(), hasLength(1));
      expect(boards.first.n, greaterThanOrEqualTo(n), reason: 'уровень $p');
      expect(boards.every((b) => b.level == p), isTrue);
      n = boards.first.n;
    }
  });

  test('cats map stands by measured difficulty after the two tiny fields', () {
    final places = [for (var p = 1; p <= 156; p++) catsMapAt(p)];
    expect(places.toSet(), hasLength(156));
    expect(places.take(2), [(size: true, level: 1), (size: true, level: 2)]);
    for (final (i, e) in places.indexed) {
      expect(catsMapPosition(size: e.size, level: e.level), i + 1);
    }
    for (var level = 3; level <= catsSizeLadderLength; level++) {
      final before = catsLevel(catsSizeAfterRegular[level - 1]);
      final after = catsLevel(catsSizeAfterRegular[level - 1] + 1);
      for (var v = 0; v < 4; v++) {
        final g = gradeCats(dealCatsSizeLevel(level, v)!.puzzle.board);
        expect((g.tier, g.cost >= before.minCost), (before.tier, true), reason: 'поле $level');
        expect(g.tier < after.tier || g.cost <= after.maxCost, isTrue, reason: 'поле $level');
      }
    }
  });

  test('junior: no saved level or star is lost for any pair of old steps', () async {
    for (var k = 1; k <= 12; k++) {
      for (var e = 1; e <= 6; e++) {
        final s = await state({
          kidsStep: '$k', easyStep: '$e',
          if (k > 1) kidsStars: jsonEncode({for (var i = 1; i < k; i++) '$i': 2}),
          if (e > 1) easyStars: jsonEncode({for (var i = 1; i < e; i++) '$i': 3}),
        });
        final p = SudokuMapProgress.junior(s, junior);
        expect(p.best, greaterThanOrEqualTo(place(junior, false, k)));
        expect(p.best, greaterThanOrEqualTo(place(junior, true, e)));
        expect((await p.readStars()).length, k - 1 + e - 1);
        final before = p.current;
        await p.recordWin(before, 3);
        expect(int.parse(s.get(kidsStep)!), greaterThanOrEqualTo(k));
        expect(int.parse(s.get(easyStep)!), greaterThanOrEqualTo(e));
        expect((await p.readStars())[before], 3);
      }
    }
  });

  test('a returning junior player goes on, not back to the added easy fields', () async {
    final p = SudokuMapProgress.junior(await state({kidsStep: '8'}), junior);
    expect(p.current, place(junior, false, 8));
  });

  test('a new junior player walks the whole map in order', () async {
    final p = SudokuMapProgress.junior(await state(), junior);
    for (var i = 1; i <= junior.length; i++) {
      expect(p.current, i);
      await p.recordWin(i, 3);
    }
    expect(p.current, junior.length);
    expect(await p.readStars(), hasLength(junior.length));
  });

  test('classic keeps the better of two steps and stars, a win is seen by both', () async {
    final s = await state({
      classicStep: '2', classicEasy: '5',
      'psygames_sudoku_classic_stars___shared__': '{"1":3}',
      'psygames_sudoku_classic_growth_stars___shared__': '{"1":1,"2":2,"3":2,"4":2}',
    });
    final p = SudokuMapProgress.classic(s);
    expect((p.current, p.best, p.last), (5, 5, 48));
    expect(await p.readStars(), {1: 3, 2: 2, 3: 2, 4: 2});
    await p.recordWin(5, 3);
    expect((s.get(classicStep), s.get(classicEasy), p.current), ('6', '6', 6));
  });

  test('cats: levels, bests and stars of both tracks stay reachable', () async {
    for (final (main, easy) in [(1, 6), (3, 4), (12, 2), (40, 6), (150, 1)]) {
      final s = await state({
        'psygames_cats_level___shared__': '$main', 'psygames_cats_best___shared__': '$main',
        'psygames_cats_sizes_level___shared__': '$easy', 'psygames_cats_sizes_best___shared__': '$easy',
        'psygames_cats_stars___shared__': '{"1":3}', 'psygames_cats_sizes_stars___shared__': '{"1":2}',
      });
      final store = CatsMapStore(s);
      final at = (await store.readInt('cats.level'))!;
      expect(at, catsMapPosition(size: false, level: main));
      final best = (await store.readInt('cats.best'))!;
      expect(best, greaterThanOrEqualTo(at));
      expect(best, greaterThanOrEqualTo(catsMapPosition(size: true, level: easy)));
      expect(await store.readStars('cats'), {1: 2, 3: 3});
      for (var p = 1; p <= 16; p++) {
        await store.writeInt('cats.level', p);
        expect(await store.readInt('cats.level'), p);
        expect(await store.readInt('cats.best'), greaterThanOrEqualTo(best));
      }
    }
  });

  Future<void> wait(WidgetTester t, Finder f) async {
    await t.runAsync(() async {
      for (var i = 0; i < 120 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }
    });
    expect(f, findsOneWidget);
  }

  Future<void> open(WidgetTester t, SharedState s, String url) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    LevelLadder.newScreen();
    GamePreset.set(HybridApp.queryOf(url));
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(home: HybridApp.native[HybridApp.routeOf(url)!]!(s)));
      await t.pump();
    });
  }

  testWidgets('cats: real wins walk the map 4×4 → 5×5 → regular levels, cold reopen keeps the place', (t) async {
    var s = await state();
    for (final (i, n) in [4, 5, 6, 7].indexed) {
      await open(t, s, '/games/cats?auto=1');
      await wait(t, find.byType(CatsBoardView));
      final board = t.widget<CatsBoardView>(find.byType(CatsBoardView)).board;
      expect((LevelLadder.current!.level, board.n), (i + 1, n));
      for (var r = 0; r < n; r++) {
        await t.longPress(find.byKey(Key('cell_${r}_${board.solution[r]}')));
        await t.pump();
      }
      await wait(t, find.byKey(const Key('level-result-next')));
      await t.pumpWidget(const SizedBox());
      s = await SharedState.open();
    }
    expect(s.get('psygames_cats_level___shared__'), '3');
    expect(s.get('psygames_cats_stars___shared__'), contains('"2"'));
  });

  SudokuBoardView view(WidgetTester t) => t.widget(find.byType(SudokuBoardView));

  Future<(int, int, int)> oneDigit(WidgetTester t) async {
    final b = view(t);
    final r = b.grid.indexWhere((row) => row.contains(0));
    final c = b.grid[r].indexOf(0);
    final v = b.board.solution[r][c];
    await t.tap(find.byKey(Key('cell_${r}_$c')));
    await t.pump();
    await t.tap(find.byKey(Key('digit$v')));
    await t.pump();
    return (r, c, v);
  }

  testWidgets('preschool workout opens the first 4×4 junior board over a later save', (t) async {
    final s = await state({kidsStep: '11', kidsStars: '{"10":3}'});
    await open(t, s, '/games/sudoku?mode=junior&wu=1&preschoolWarmup=1&level=1');
    await wait(t, find.byType(SudokuBoardView));
    expect(view(t).board.n, 4);
    expect(view(t).board.level, 1);
    expect(s.get(kidsStep), '11');
    expect(s.get(kidsStars), '{"10":3}');
  });

  for (final (route, saved, n) in [
    ('/games/sudoku?mode=junior', {kidsStep: '2'}, 4),
    ('/games/sudoku-classic', {classicEasy: '3'}, 6),
  ]) {
    testWidgets('$route: an unfinished board of the easy track goes on', (t) async {
      // Партию пишет сама игра; старая запись лёгкой дорожки — тот же слот и вид.
      final s = await state(saved);
      if (n == 4) await s.set(kidsStep, '1');
      await open(t, s, '$route&auto=1'.replaceFirst('classic&', 'classic?'));
      await wait(t, find.byKey(const Key('cell_0_0')));
      if (n == 4) {
        final b = view(t);
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 4; c++) {
            if (b.board.puzzle[r][c] != 0) continue;
            await t.tap(find.byKey(Key('cell_${r}_$c')));
            await t.pump();
            await t.tap(find.byKey(Key('digit${b.board.solution[r][c]}')));
            await t.pump();
          }
        }
        await wait(t, find.byKey(const Key('next')));
        await t.tap(find.byKey(const Key('next')));
        await t.pump(const Duration(milliseconds: 400));
        await wait(t, find.byKey(const Key('cell_0_0')));
      }
      expect(view(t).board.n, n);
      final (r, c, v) = await oneDigit(t);
      final puzzle = view(t).board.puzzle;
      // Уход с экрана пишет снимок ещё раз — записи переставляются только после него.
      await t.pumpWidget(const SizedBox());
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      final again = await SharedState.open();
      if (n == 6) {
        // Та же партия, но в записи прежней лёгкой дорожки.
        const main = 'psygames_resume_sudoku_classic___shared__';
        await again.set('psygames_resume_sudoku_classic_growth___shared__', again.get(main)!);
        await again.remove(main);
      } else {
        expect(again.get('psygames_resume_sudoku_animals_growth___shared__'), isNotNull);
      }
      await open(t, again, '$route&auto=1'.replaceFirst('classic&', 'classic?'));
      await wait(t, find.byKey(const Key('cell_0_0')));
      expect(view(t).board.puzzle, puzzle);
      expect(view(t).grid[r][c], v);
    });
  }

  testWidgets('junior: old step 8 opens as place 11 with the same sample and its own boards', (t) async {
    final s = await state({kidsStep: '8'});
    await open(t, s, '/games/sudoku?mode=junior');
    await wait(t, find.byType(LevelSetupTrail));
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current, 11);
    // 7301 + ступень — образец, который игрок видел до единой карты.
    expect(view(t).board.puzzle, kids.board(8, 7301 + 8).puzzle);
    await t.tap(find.byKey(const Key('game-start')));
    await wait(t, find.byKey(const Key('cell_0_0')));
    expect(
      [for (var i = 0; i < 12; i++) kids.board(8, i).puzzle.toString()],
      contains(view(t).board.puzzle.toString()),
    );
    expect(s.get(kidsStep), '8');
  });

  testWidgets('homes show one map without a track choice', (t) async {
    for (final (route, last) in [
      ('/games/sudoku-classic', 48),
      ('/games/sudoku?mode=junior', 18),
      ('/games/sudoku?mode=junior-size', 18),
    ]) {
      await open(t, await state(), route);
      await wait(t, find.byType(LevelSetupTrail));
      final map = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect((map.current, map.last), (1, last), reason: route);
      expect(find.text(L.t('sudokuRoadEasy')), findsNothing);
    }
  });

  testWidgets('cats: a new player opens 4×4, a returning one keeps the board of the old level', (t) async {
    for (final (saved, n, position) in [
      (<String, String>{}, 4, 1),
      ({'psygames_cats_level___shared__': '3'}, 9, 5),
      ({'psygames_cats_sizes_level___shared__': '4'}, 7, 12),
    ]) {
      await open(t, await state(saved), '/games/cats?auto=1');
      await wait(t, find.byType(CatsBoardView));
      expect(t.widget<CatsBoardView>(find.byType(CatsBoardView)).board.n, n);
      expect(LevelLadder.current!.level, position);
    }
  });

  testWidgets('a trail still opens levels by the old numbers', (t) async {
    for (final (url, n) in [
      ('/games/cats?ladderGame=sudoku&ladderLevel=93&lvl=1', 6),
      ('/games/cats?ladderGame=sudoku&ladderLevel=93&lvl=3&sudokuTrailIntro=1', 6),
      ('/games/sudoku?mode=junior&ladderGame=sudoku&ladderLevel=600&trailTask=probe&lvl=7', 6),
    ]) {
      await open(t, await state(), url);
      await wait(t, find.byKey(const Key('cell_0_0')));
      final cats = find.byType(CatsBoardView).evaluate().isNotEmpty;
      expect(cats ? t.widget<CatsBoardView>(find.byType(CatsBoardView)).board.n : view(t).board.n, n);
    }
  });

  test('карта детского для раздела совпадает с картой по доскам', () async {
    expect(
      juniorMapLayout,
      juniorOneMap(await KidsBoards.load(), await SideModes.load()),
    );
  });
}

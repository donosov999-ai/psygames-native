import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/sudoku/generator/store.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/mode_board.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/generator/contract.dart' show AdaptiveState;
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const profile = 'nzt48';
  const homeKey = Key('game-start');
  const step = 'psygames_sudoku_towers_step___shared__';
  const stars = 'psygames_sudoku_towers_stars___shared__';
  const resume = 'psygames_resume_sudoku_towers___shared__';

  setUpAll(() => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'psygames_sudoku_rulehint_towers': '1',
    });
    LevelLadder.newScreen();
  });
  tearDown(GamePreset.clear);

  Future<void> waitFor(WidgetTester t, Finder f) async {
    await t.runAsync(() async {
      for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 25));
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
    });
    expect(f, findsOneWidget);
  }

  Future<void> open(
    WidgetTester t,
    SharedState state,
    String url,
    Finder ready,
  ) async {
    await t.pumpWidget(const SizedBox());
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    LevelLadder.newScreen();
    GamePreset.set(HybridApp.queryOf(url));
    final route = HybridApp.routeOf(url)!;
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
      await t.pump();
    });
    await waitFor(t, ready);
  }

  Future<void> tap(WidgetTester t, Key key) async {
    final f = find.byKey(key);
    await t.ensureVisible(f);
    await t.pump();
    expect(f.hitTestable(), findsOneWidget);
    await t.tap(f);
    await t.pump();
  }

  testWidgets('Sudoku trail card ignores a saved pilot selection, not pilot progress', (t) async {
    const route = '/games/sudoku';
    const ladderKey = 'psygames_sudoku_level___shared__';
    const starsKey = 'psygames_sudoku_stars___shared__';
    const resumeKey = 'psygames_resume_sudoku___shared__';
    final pilot = AdaptiveState(adaptiveWins: 1, skillRating: 1540).encode();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      ladderKey: '5',
      starsKey: '{"4":2}',
      'psygames_sudoku_adaptive_on___shared__': '1',
      'psygames_sudoku_adaptive_pilot___shared__': '1',
      'psygames_sudoku_adaptive___shared__': pilot,
    });
    final state = await SharedState.open();
    final generator = GeneratorStore(state);
    final levels = (await t.runAsync(SudokuLevels.load))!;
    final board = levels.boardFor(5, seed: 104)!;
    final grid = [for (final row in board.puzzle) [...row]];
    final r = grid.indexWhere((row) => row.contains(0));
    final c = grid[r].indexOf(0);
    final given = [for (final row in grid) [for (final digit in row) digit != 0]];
    grid[r][c] = board.solution[r][c];
    await ResumeStore(state, 'sudoku', sudokuResumeVersion).save(sudokuSnapshot(
      level: 5,
      road: 'normal',
      variant: board.variant,
      n: board.n,
      br: board.br,
      bc: board.bc,
      puzzle: board.puzzle,
      solution: board.solution,
      grid: grid,
      given: given,
      colors: List.generate(board.n, (_) => List.filled(board.n, 0)),
      marks: List.generate(board.n, (_) => List.filled(board.n, 0)),
      geometry: board.geometryJson,
      errors: 0,
      hintUses: 0,
      hintMax: 1,
      backtracks: 0,
      elapsed: 23,
      moves: const [],
    ));
    final saved = state.get(resumeKey);
    expect(saved, isNotNull);
    await open(t, state, route, find.byKey(homeKey));
    final map = find.byType(LevelSetupTrail);
    expect(map, findsOneWidget);
    expect(t.widget<LevelSetupTrail>(map).current, 5);
    await waitFor(t, find.byWidgetPredicate(
      (widget) => widget is LevelSetupTrail && widget.stars[4] == 2,
    ));
    expect(t.widget<LevelSetupTrail>(map).stars[4], 2);
    expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
    expect(generator.enabled, isTrue, reason: 'opening the trail is not a profile migration');
    expect(state.get(generator.stateKey), pilot);
    expect(state.get(resumeKey), saved);

    await tap(t, homeKey);
    await waitFor(t, find.byKey(const Key('cell_0_0')));
    expect(t.widget<SudokuBoardView>(find.byType(SudokuBoardView)).grid, grid);
    await t.tap(find.byTooltip(L.t('teachPause')));
    await t.pumpAndSettle();
    final generated = find.text(L.t('sudokuPilotOn'));
    await t.ensureVisible(generated);
    await t.tap(generated);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip(L.t('teachPause')));
    await t.pumpAndSettle();
    expect(find.text(L.t('sudokuPilotOff')), findsOneWidget);
    expect(state.get(generator.stateKey), pilot);
    expect(generator.load().adaptiveWins, 1);
    expect(state.get(ladderKey), '5');
    expect(state.get(starsKey), '{"4":2}');
    expect(state.get(resumeKey), saved);

    await open(t, await SharedState.open(), route, find.byKey(homeKey));
    expect(t.widget<LevelSetupTrail>(map).current, 5);
    expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
  });

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Sudoku trail: loss, retry, and three native wins (returning=$returning)',
      (t) async {
        const hub = '/games/sudoku-hub';
        const route = '/games/sudoku';
        const levelKey = 'psygames_sudoku_level___shared__';
        const starsKey = 'psygames_sudoku_stars___shared__';
        const classic = 'psygames_sudoku_classic_step___shared__';
        final first = returning ? 5 : 1;
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': profile,
          if (returning) levelKey: '$first',
          if (returning) starsKey: '{"4":2}',
          if (returning) classic: '9',
        });
        var state = await SharedState.open();
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final effects = LevelResult.effects;
        LevelResult.effects = true;
        addTearDown(() => LevelResult.effects = effects);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;

        Future<void> openTrail() async {
          final selected = nav.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final card = find.byKey(const Key('hub-card-$route'));
          await waitFor(t, card);
          await t.pumpAndSettle();
          expect(find.text('Судоку и логика'), findsWidgets);
          expect(find.text('Общая тропа и логические игры'), findsOneWidget);
          expect(find.text('Выбери игру'), findsOneWidget);
          expect(find.text('Судоку: три доски'), findsNothing);
          final cards = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('hub-card-'),
          );
          expect(
            cards.evaluate().first.widget.key,
            const Key('hub-card-$route'),
          );
          await t.tap(card);
          await t.pumpAndSettle();
          expect((await selected)?.route, route);
          LevelLadder.newScreen();
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await waitFor(t, find.byKey(homeKey));
          await t.pumpAndSettle();
        }

        Finder boardAt(int level) => find.byWidgetPredicate(
          (w) =>
              w is SudokuBoardView &&
              w.board.level == level &&
              w.key != const Key('sudoku-sample-preview'),
        );
        final result = find.byType(LevelResult);
        final journey = find.byKey(const Key('level-advance-trail'));
        final cat = find.byKey(const Key('level-map-synapse'));
        await openTrail();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          first,
        );
        await tap(t, homeKey);
        await waitFor(t, boardAt(first));
        final lossBoard = t.widget<SudokuBoardView>(boardAt(first)).board;
        for (var r = 0; r < lossBoard.n && result.evaluate().isEmpty; r++) {
          for (var c = 0; c < lossBoard.n && result.evaluate().isEmpty; c++) {
            if (lossBoard.puzzle[r][c] != 0) continue;
            final wrong = lossBoard.solution[r][c] % lossBoard.n + 1;
            await tap(t, Key('cell_${r}_$c'));
            await tap(t, Key('digit$wrong'));
          }
        }
        await waitFor(t, result);
        expect(t.widget<LevelResult>(result).passed, false);
        expect(state.get(levelKey) ?? '1', '$first');
        expect(state.get(starsKey), returning ? '{"4":2}' : null);
        expect(journey, findsNothing);
        await tap(t, const Key('next'));
        await waitFor(t, boardAt(first));
        expect(result, findsNothing);

        final stars = <String, int>{if (returning) '4': 2};
        for (var level = first; level < first + 3; level++) {
          final board = t.widget<SudokuBoardView>(boardAt(level)).board;
          for (var r = 0; r < board.n; r++) {
            for (var c = 0; c < board.n; c++) {
              if (board.puzzle[r][c] != 0) continue;
              await tap(t, Key('cell_${r}_$c'));
              await tap(t, Key('digit${board.solution[r][c]}'));
            }
          }
          await waitFor(t, result);
          expect(t.widget<LevelResult>(result).passed, true);
          await t.pump();
          await t.pump(VictoryTrailTiming.result);
          // Create the animated map in the fake clock's zone. A runAsync
          // pump here can schedule its departure/arrival timers on wall time.
          for (var tick = 0; tick < 30 && journey.evaluate().isEmpty; tick++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(journey, findsOneWidget);
          final before = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(before));
          for (
            var tick = 0;
            tick < 45 && journey.evaluate().isNotEmpty;
            tick++
          ) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(journey, findsNothing);
          await waitFor(t, boardAt(level + 1));
          expect(state.get(levelKey), '${level + 1}');
          stars['$level'] = 3;
          expect(jsonDecode(state.get(starsKey)!), stars);
        }

        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openTrail();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          first + 3,
        );
        expect(jsonDecode(state.get(starsKey)!), stars);
        expect(state.get(classic), returning ? '9' : null);
      },
    );
  }

  const entries = [
    ('/games/sudoku', true),
    ('/games/sudoku?mode=towers', true),
    ('/games/sudoku?mode=unequal', true),
    ('/games/sudoku?mode=killer', true),
    ('/games/sudoku?mode=junior', true),
    ('/games/sudoku?mode=free', false),
    ('/games/cats', true),
  ];
  for (final (url, ranked) in entries) {
    testWidgets('$url: manual native route opens the common home', (t) async {
      final state = await SharedState.open();
      if (url == '/games/cats') {
        await state.set('psygames_cats_level___shared__', '2');
      }
      final before = state.snapshot();
      final start = url == '/games/cats'
          ? const Key('cats-home-start')
          : homeKey;
      await open(t, state, url, find.byKey(start));
      final preview = find.byType(GameSetupPreview);
      final trail = find.byType(LevelSetupTrail);
      final previewField = find.byKey(Key(url == '/games/cats'
          ? 'cats-setup-field' : 'sudoku-sample-preview'));
      await waitFor(t, previewField);
      expect(t.widget<GameSetupPreview>(preview).art, isNull);
      final cell = find.byKey(const Key('setup-cell_0_0'));
      expect(t.widget<InkWell>(cell).onTap, isNull);
      expect(find.byKey(const Key('cell_0_0')), findsNothing);
      expect(trail, ranked ? findsOneWidget : findsNothing);
      if (ranked) {
        expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
      }
      expect(find.byKey(start).hitTestable(), findsOneWidget);
      expect(state.snapshot(), before);
      if (url == '/games/cats') {
        expect(t.widget<CatsBoardView>(previewField).board.n, 7);
        await tap(t, const Key('level-node-1'));
        await waitFor(t, previewField);
        expect(t.widget<CatsBoardView>(previewField).board.n, 6);
        expect(state.snapshot(), before);
      }
      final catsBoard = url == '/games/cats'
          ? t.widget<CatsBoardView>(previewField).board : null;
      await tap(t, start);
      await waitFor(t, find.byKey(const Key('cell_0_0')));
      expect(previewField, findsNothing);
      if (catsBoard == null) {
        expect(find.byKey(const Key('digit1')), findsOneWidget);
      } else {
        expect(t.widget<CatsBoardView>(find.byType(CatsBoardView)).board, same(catsBoard));
      }
    });
  }

  testWidgets('Towers growth wins advance 4×4 through 9×9 and resume after reopening', (t) async {
    final effects = LevelResult.effects;
    final autoAdvance = LevelResult.autoAdvance;
    LevelResult.effects = true;
    LevelResult.autoAdvance = true;
    addTearDown(() {
      LevelResult.effects = effects;
      LevelResult.autoAdvance = autoAdvance;
    });
    final state = await SharedState.open();
    const url = '/games/sudoku?mode=towers';
    const growthStep = 'psygames_sudoku_towers_growth_step___shared__';
    const growthStars = 'psygames_sudoku_towers_growth_stars___shared__';
    const growthSave = 'psygames_resume_sudoku_towers_growth___shared__';
    await open(t, state, url, find.byKey(homeKey));
    await waitFor(t, find.byKey(const Key('setup-towers-growth')));
    expect(t.widget<ChoiceChip>(find.byKey(const Key('setup-towers-growth'))).selected, isTrue);
    await tap(t, homeKey);
    await waitFor(t, find.byKey(const Key('cell_0_0')));

    final field = find.byType(ModeBoard);
    for (var size = 4; size <= 9; size++) {
      final board = t.widget<ModeBoard>(field).board;
      expect((board.n, board.step), (size, size - 3));
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          if (board.puzzle[r][c] != 0) continue;
          await tap(t, Key('cell_${r}_$c'));
          await tap(t, Key('digit${board.solution[r][c]}'));
        }
      }
      final next = find.byKey(const Key('next'));
      await waitFor(t, size == 4 ? find.byType(LevelResult) : next);
      expect(state.get(growthStep), '${size == 9 ? 6 : size - 2}');
      final scores = jsonDecode(state.get(growthStars)!) as Map;
      expect(scores['${size - 3}'], 3);
      expect(state.get(step), isNull);
      expect(state.get(resume), isNull);
      if (size == 4) {
        final nextBoard = find.byKey(const Key('cell_4_4'));
        for (var i = 0; i < 80 && nextBoard.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(nextBoard, findsOneWidget, reason: 'victory automatically deals 5×5');
        LevelResult.effects = false;
        LevelResult.autoAdvance = false;
      } else if (size == 5) {
        await open(t, state, url, find.byKey(homeKey));
        expect(t.widget<ModeBoard>(field).board.n, 6);
        await tap(t, homeKey);
      } else if (size < 9) {
        await tap(t, const Key('next'));
      }
      if (size < 9) {
        final nextCell = find.byKey(Key('cell_${size}_$size'));
        await waitFor(t, nextCell);
        expect(state.get(growthSave), isNotNull);
      }
    }
    expect(t.widget<LevelResult>(find.byType(LevelResult)).recordedJourney, isNull);
  });

  for (final (mode, alias, selectMode) in [
    ('classic', 'classic', false),
    ('unequal', 'unequal', true),
    ('killer', 'killer', true),
    ('free', 'free', true),
    ('animals', 'junior-size', false),
  ]) {
    testWidgets('$mode size ladder loads and saves each board shape 4–9', (t) async {
      final state = await SharedState.open();
      final progressKey = 'psygames_sudoku_${mode}_growth_step___shared__';
      final slot = ResumeStore(state, 'sudoku_${mode}_growth', sudokuResumeVersion);
      final url = '/games/sudoku?mode=$alias';
      for (var size = 4; size <= 9; size++) {
        await t.runAsync(() => state.set(progressKey, '${size - 3}'));
        await open(t, state, url, find.byKey(homeKey));
        if (selectMode) await tap(t, Key('setup-$mode-growth'));
        await tap(t, homeKey);
        await waitFor(t, find.byKey(const Key('cell_0_0')));
        final raw = slot.peek()!;
        final saved = sudokuFromSnapshot(raw, mode: mode)!;
        expect(saved.n, size);
        expect(saved.level, size - 3);
        if (mode == 'unequal') {
          expect(saved.boardGeometry.unequal, isNotNull);
        } else if (mode == 'killer') {
          expect(saved.boardGeometry.cages, isNotNull);
        } else if (size == 5 || size == 7) {
          expect(saved.variant, 'jigsaw');
          expect(saved.boardGeometry.regions, isNotNull);
        }
        expect(find.byKey(Key('digit$size')), findsOneWidget);
        expect(find.byKey(Key('digit${size + 1}')), findsNothing);
      }
    });
  }

  testWidgets('Towers practice sizes 4–9 launch and restore independently', (t) async {
    final state = await SharedState.open();
    const url = '/games/sudoku?mode=towers';
    await state.set(step, '3');
    final saves = <int, Map<String, Object?>>{};
    Finder field() => find.byType(ModeBoard);

    for (var size = 4; size <= 9; size++) {
      await open(t, state, url, find.byKey(homeKey));
      await tap(t, Key('setup-towers-size-$size'));
      expect(t.widget<ModeBoard>(field()).board.n, size);
      await tap(t, homeKey);
      await waitFor(t, find.byKey(const Key('cell_0_0')));
      final board = t.widget<ModeBoard>(field()).board;
      expect(board.n, size);
      expect(find.byKey(Key('digit$size')), findsOneWidget);
      expect(find.byKey(Key('digit${size + 1}')), findsNothing);
      final blanks = [
        for (var r = 0; r < size; r++)
          for (var c = 0; c < size; c++)
            if (board.puzzle[r][c] == 0) (r, c),
      ];
      final (r, c) = blanks.first;
      final (mr, mc) = blanks[1];
      await tap(t, Key('cell_${r}_$c'));
      await tap(t, Key('digit${board.solution[r][c]}'));
      await tap(t, const Key('pencil'));
      await tap(t, Key('cell_${mr}_$mc'));
      await tap(t, const Key('digit1'));
      final snapshotStore = ResumeStore(state, 'sudoku_towers_size_$size', sudokuResumeVersion);
      final snapshot = snapshotStore.peek()!;
      saves[size] = snapshot;
      final saved = sudokuFromSnapshot(snapshot, mode: 'towers')!;
      expect(saved.grid[r][c], board.solution[r][c]);
      expect(saved.marks[mr][mc], isNot(0));
      expect(state.get(step), '3');
      expect(state.get(resume), isNull);
    }

    for (final size in [4, 5, 9]) {
      await open(t, state, url, find.byKey(homeKey));
      await tap(t, Key('setup-towers-size-$size'));
      expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
      await tap(t, homeKey);
      await waitFor(t, find.byKey(const Key('cell_0_0')));
      final restored = t.widget<ModeBoard>(field());
      expect(restored.board.n, size);
      expect(restored.grid, saves[size]!['grid']);
      expect(restored.marks, saves[size]!['marks']);
    }
  });

  testWidgets('classic setup displays the saved board without changing the save',
      (t) async {
    final state = await SharedState.open();
    const level = 5;
    const key = 'psygames_resume_sudoku___shared__';
    await state.set('psygames_sudoku_level___shared__', '$level');
    final levels = (await t.runAsync(SudokuLevels.load))!;
    final board = levels.boardFor(level, seed: 104)!;
    final grid = [for (final row in board.puzzle) [...row]];
    final given = [for (final row in board.puzzle) [for (final n in row) n > 0]];
    final marks = List.generate(board.n, (_) => List.filled(board.n, 0));
    final colors = List.generate(board.n, (_) => List.filled(board.n, 0));
    final empty = [
      for (var r = 0; r < board.n; r++)
        for (var c = 0; c < board.n; c++)
          if (!given[r][c]) (r, c),
    ];
    final (r, c) = empty[0];
    final (mr, mc) = empty[1];
    grid[r][c] = board.solution[r][c];
    marks[mr][mc] = 4;
    colors[mr][mc] = 2;
    final snapshot = sudokuSnapshot(
      level: level, road: 'normal', variant: board.variant,
      n: board.n, br: board.br, bc: board.bc, puzzle: board.puzzle,
      solution: board.solution, geometry: board.geometryJson, grid: grid,
      given: given, colors: colors, marks: marks, errors: 0, hintUses: 0,
      hintMax: 1, backtracks: 0, elapsed: 23, moves: const [],
    );
    final store = ResumeStore(state, 'sudoku', sudokuResumeVersion);
    await store.save({...snapshot, 'thermo': 'not a clue grid'});
    final malformed = state.get(key);
    await open(t, state, '/games/sudoku', find.byKey(homeKey));
    expect(find.byKey(const Key('sudoku-sample-preview')), findsOneWidget);
    expect(state.get(key), malformed);
    await store.save(snapshot);
    final before = state.snapshot();
    await open(t, state, '/games/sudoku', find.byKey(homeKey));
    final display = find.byType(SudokuBoardView);
    final preview = t.widget<SudokuBoardView>(display);
    expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
    expect(preview.grid, grid);
    expect(preview.marks, marks);
    expect(preview.colors, colors);
    expect(preview.onTap, isNull);
    expect(find.byKey(const Key('digit1')), findsNothing);
    await t.pump(const Duration(seconds: 20));
    expect(state.snapshot(), before);
    await tap(t, homeKey);
    await waitFor(t, find.byKey(Key('cell_${r}_$c')));
    final live = t.widget<SudokuBoardView>(display);
    expect(live.onTap, isNotNull);
    expect(live.grid, grid);
    expect(live.marks, marks);
    expect(live.colors, colors);
    expect(jsonDecode(state.get(key)!)['state']['elapsed'], 23);
  });

  testWidgets(
    'a Towers replay preserves the live board and only awards its stars',
    (t) async {
      final state = await SharedState.open();
      const url = '/games/sudoku?mode=towers';
      await state.set(step, '2');
      final board = find.byType(ModeBoard);
      await open(t, state, url, find.byKey(homeKey));
      await tap(t, homeKey);
      await waitFor(t, board);
      final original = t.widget<ModeBoard>(board).board;
      final empty = [
        for (var r = 0; r < original.n; r++)
          for (var c = 0; c < original.n; c++)
            if (original.puzzle[r][c] == 0) (r, c),
      ].first;
      final (r, c) = empty;
      await tap(t, Key('cell_${r}_$c'));
      await tap(t, Key('digit${original.solution[r][c]}'));
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final saved = state.get(resume);
      expect(saved, isNotNull);

      await open(t, state, url, find.byKey(homeKey));
      expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
      expect(t.widget<ModeBoard>(board).grid[r][c], original.solution[r][c]);
      expect(t.widget<ModeBoard>(board).onTap, isNull);
      expect(state.get(resume), saved);
      await tap(t, const Key('level-node-1'));
      expect(find.byKey(const Key('sudoku-sample-preview')), findsOneWidget);
      expect(t.widget<ModeBoard>(board).board.step, 1);
      expect(state.get(resume), saved);
      expect(state.get(step), '2');
      await tap(t, homeKey);
      await waitFor(t, board);
      final replay = t.widget<ModeBoard>(board).board;
      expect(replay.step, 1);
      for (var r = 0; r < replay.n; r++) {
        for (var c = 0; c < replay.n; c++) {
          if (replay.puzzle[r][c] != 0) continue;
          await tap(t, Key('cell_${r}_$c'));
          await tap(t, Key('digit${replay.solution[r][c]}'));
        }
      }
      final next = find.byKey(const Key('next'));
      await waitFor(t, next);
      expect(
        t.widget<LevelResult>(find.byType(LevelResult)).recordedJourney,
        isNull,
      );
      expect(jsonDecode(state.get(stars)!), {'1': 3});
      expect(state.get(step), '2');
      expect(state.get(resume), saved);
      await tap(t, const Key('next'));
      await waitFor(t, board);
      expect(t.widget<ModeBoard>(board).board.puzzle, original.puzzle);
      expect(t.widget<ModeBoard>(board).grid[r][c], original.solution[r][c]);
    },
  );

  testWidgets(
    'a new Towers win passes only its saved step and stars to Synapse',
    (t) async {
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = false);
      final state = await SharedState.open();
      await open(t, state, '/games/sudoku?mode=towers', find.byKey(homeKey));
      await tap(t, const Key('setup-towers-ladder'));
      await tap(t, homeKey);
      final board = find.byType(ModeBoard);
      await waitFor(t, board);
      final current = t.widget<ModeBoard>(board).board;
      for (var r = 0; r < current.n; r++) {
        for (var c = 0; c < current.n; c++) {
          if (current.puzzle[r][c] != 0) continue;
          await tap(t, Key('cell_${r}_$c'));
          await tap(t, Key('digit${current.solution[r][c]}'));
        }
      }
      final result = find.byType(LevelResult);
      await waitFor(t, result);
      final confirmed = t.widget<LevelResult>(result).recordedJourney;
      expect(confirmed?.unlock, (from: 1, to: 2, stars: 3));
      expect(state.get(step), '2');
      expect(jsonDecode(state.get(stars)!), {'1': 3});
      expect(state.get('psygames_sudoku_level___shared__'), isNull);
      final victory = find.byKey(const Key('level-victory-overlay'));
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      expect(victory, findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      expect(
        victory,
        findsOneWidget,
        reason: 'victory stays visible before the walk',
      );
      await t.pump(VictoryTrailTiming.result);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('level-advance-trail')), findsOneWidget);
      expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
      expect(find.byKey(const Key('level-stars-1')), findsOneWidget);
    },
  );

  testWidgets(
    'free settings are draft until Start and have no progression map',
    (t) async {
      const selected = 'psygames_sudoku_free_step___shared__';
      final state = await SharedState.open();
      await open(t, state, '/games/sudoku?mode=free', find.byKey(homeKey));
      await tap(t, const Key('setup-free-4'));
      expect(state.get(selected), isNull);
      await tap(t, homeKey);
      await waitFor(t, find.byKey(const Key('cell_8_8')));
      expect(state.get(selected), '4');
    },
  );

  testWidgets(
    'classic Sudoku can resume separate unfinished boards after changing roads',
    (t) async {
      const url = '/games/sudoku';
      const legacy = 'psygames_resume_sudoku___shared__';
      const easy = 'psygames_resume_sudoku_road_easy___shared__';
      final state = await SharedState.open();
      await open(t, state, url, find.byKey(homeKey));
      await tap(t, homeKey);
      final board = find.byType(SudokuBoardView);
      await waitFor(t, board);
      final normal = t.widget<SudokuBoardView>(board).board;
      final (r, c) = [
        for (var r = 0; r < normal.n; r++)
          for (var c = 0; c < normal.n; c++)
            if (normal.puzzle[r][c] == 0) (r, c),
      ].first;
      await tap(t, Key('cell_${r}_$c'));
      await tap(t, Key('digit${normal.solution[r][c]}'));
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final original = state.get(legacy);
      expect(original, isNotNull);

      await open(t, state, url, find.byKey(homeKey));
      await tap(t, const Key('setup-road-easy'));
      expect(find.byKey(const Key('sudoku-sample-preview')), findsOneWidget);
      expect(state.get('psygames_sudoku_road___shared__'), isNull);
      await tap(t, homeKey);
      await waitFor(t, board);
      expect(state.get(easy), isNotNull);
      expect(state.get(legacy), original);

      await open(t, state, url, find.byKey(homeKey));
      expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
      await tap(t, const Key('setup-road-normal'));
      expect(find.byKey(const Key('sudoku-resume-preview')), findsOneWidget);
      expect(t.widget<SudokuBoardView>(board).grid[r][c], normal.solution[r][c]);
      await tap(t, homeKey);
      await waitFor(t, board);
      final restored = t.widget<SudokuBoardView>(board);
      expect(restored.board.puzzle, normal.puzzle);
      expect(restored.grid[r][c], normal.solution[r][c]);
      expect(state.get(easy), isNotNull);
    },
  );

  testWidgets(
    'a workout starts on the board and cannot change the personal Towers save',
    (t) async {
      const url = '/games/sudoku?mode=towers';
      final state = await SharedState.open();
      final board = find.byType(ModeBoard);
      await open(t, state, '$url&resume=1', board);
      expect(find.byKey(homeKey), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final before = state.get(resume);
      expect(before, isNotNull);
      await open(t, state, '$url&wu=1', board);
      expect(find.byKey(homeKey), findsNothing);
      final current = t.widget<ModeBoard>(board).board;
      for (var r = 0; r < current.n; r++) {
        for (var c = 0; c < current.n; c++) {
          if (current.puzzle[r][c] != 0) continue;
          await tap(t, Key('cell_${r}_$c'));
          await tap(t, Key('digit${current.solution[r][c]}'));
        }
      }
      await waitFor(t, find.byType(LevelResult));
      expect(
        t.widget<LevelResult>(find.byType(LevelResult)).recordedJourney,
        isNull,
      );
      expect(state.get(step), isNull);
      expect(state.get(stars), isNull);
      expect(state.get(resume), before);
    },
  );
}

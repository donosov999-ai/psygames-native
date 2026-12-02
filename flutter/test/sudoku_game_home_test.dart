import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/mode_board.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const profile = 'nzt48';
  const homeKey = Key('game-start');
  const step = 'psygames_sudoku_towers_step_$profile';
  const stars = 'psygames_sudoku_towers_stars_$profile';
  const resume = 'psygames_resume_sudoku_towers_$profile';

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

  const entries = [
    ('/games/sudoku', 'sudoku', true),
    ('/games/sudoku?mode=towers', 'skyscrapers', true),
    ('/games/sudoku?mode=unequal', 'inequalities', true),
    ('/games/sudoku?mode=killer', 'killer-sudoku', true),
    ('/games/sudoku?mode=junior', 'junior-sudoku', true),
    ('/games/sudoku?mode=free', 'free-sudoku', false),
    ('/games/cats', 'cats-regions', true),
  ];
  for (final (url, art, ranked) in entries) {
    testWidgets('$url: manual native route opens the common home', (t) async {
      final state = await SharedState.open();
      final before = state.snapshot();
      final start = url == '/games/cats'
          ? const Key('cats-home-start')
          : homeKey;
      await open(t, state, url, find.byKey(start));
      final preview = find.byType(GameSetupPreview);
      final trail = find.byType(LevelSetupTrail);
      expect(t.widget<GameSetupPreview>(preview).art, endsWith('/$art.webp'));
      expect(find.byKey(const Key('cell_0_0')), findsNothing);
      expect(trail, ranked ? findsOneWidget : findsNothing);
      if (ranked) {
        expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
      }
      expect(find.byKey(start).hitTestable(), findsOneWidget);
      expect(state.snapshot(), before);
    });
  }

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
      await tap(t, const Key('level-node-1'));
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
      expect(state.get('psygames_sudoku_level_$profile'), isNull);
      final victory = find.byKey(const Key('level-victory-overlay'));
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
      const selected = 'psygames_sudoku_free_step_$profile';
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
      const legacy = 'psygames_resume_sudoku_$profile';
      const easy = 'psygames_resume_sudoku_road_easy_$profile';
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
      expect(state.get('psygames_sudoku_road_$profile'), isNull);
      await tap(t, homeKey);
      await waitFor(t, board);
      expect(state.get(easy), isNotNull);
      expect(state.get(legacy), original);

      await open(t, state, url, find.byKey(homeKey));
      await tap(t, const Key('setup-road-normal'));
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

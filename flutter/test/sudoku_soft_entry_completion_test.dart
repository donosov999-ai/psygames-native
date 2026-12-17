import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/sudoku/mode_board.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _profile = 'nzt48';
const _oldProfile = String.fromEnvironment('SUDOKU_SOFT_ENTRY_OLD_PROFILE');
const _frames = String.fromEnvironment('SUDOKU_SOFT_ENTRY_VIDEO_FRAMES');
const _boundaryKey = Key('soft-entry-capture');
const _firstCell = Key('cell_0_0');

Future<void> _waitFor(WidgetTester t, Finder element) async {
  await t.runAsync(() async {
    for (var i = 0; i < 80 && element.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 25));
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  });
  expect(element, findsOneWidget);
}

Future<void> _tap(WidgetTester t, Finder element) async {
  await _waitFor(t, element);
  await t.ensureVisible(element);
  await t.pump();
  await t.tap(element);
  await t.pump();
}

Future<void> _open(WidgetTester t, SharedState state, String route) async {
  await t.pumpWidget(const SizedBox());
  await t.pump();
  LevelLadder.newScreen();
  GamePreset.set(HybridApp.queryOf(route));
  final path = HybridApp.routeOf(route)!;
  await t.runAsync(() async {
    await t.pumpWidget(
      RepaintBoundary(
        key: _boundaryKey,
        child: MaterialApp(
          theme: _frames.isEmpty
              ? null
              : ThemeData(fontFamily: 'SoftEntryCapture'),
          home: HybridApp.native[path]!(state),
        ),
      ),
    );
    await t.pump();
  });
}

({int n, List<List<int>> given, List<List<int>> solution, List<List<int>> grid})
_sudoku(WidgetTester t) {
  final mode = find.byType(ModeBoard);
  if (mode.evaluate().isNotEmpty) {
    final view = t.widget<ModeBoard>(mode);
    return (
      n: view.board.n,
      given: view.board.puzzle,
      solution: view.board.solution,
      grid: view.grid,
    );
  }
  final view = t.widget<SudokuBoardView>(find.byType(SudokuBoardView));
  return (
    n: view.board.n,
    given: view.board.puzzle,
    solution: view.board.solution,
    grid: view.grid,
  );
}

Future<void> _digit(WidgetTester t, int r, int c, int value) async {
  await _tap(t, find.byKey(Key('cell_${r}_$c')));
  await _tap(t, find.byKey(Key('digit$value')));
}

Future<void> _winSudoku(WidgetTester t) async {
  final board = _sudoku(t);
  for (var r = 0; r < board.n; r++) {
    for (var c = 0; c < board.n; c++) {
      if (board.given[r][c] != 0 || board.grid[r][c] == board.solution[r][c]) {
        continue;
      }
      await _digit(t, r, c, board.solution[r][c]);
    }
  }
}

Future<void> _frame(WidgetTester t, int index) async {
  if (_frames.isEmpty) return;
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(_boundaryKey),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await File('$_frames/frame-${index.toString().padLeft(3, '0')}.png')
        .writeAsBytes(data.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await L.load('ru');
    if (_frames.isEmpty) return;
    final font = File(
      const String.fromEnvironment('SUDOKU_SOFT_ENTRY_VIDEO_FONT'),
    );
    final icons = File(
      const String.fromEnvironment('SUDOKU_SOFT_ENTRY_VIDEO_ICONS'),
    );
    await (FontLoader('SoftEntryCapture')
          ..addFont(Future.value(font.readAsBytesSync().buffer.asByteData())))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(icons.readAsBytesSync().buffer.asByteData())))
        .load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': _profile,
      'psygames_sudoku_rulehint_towers': '1',
    });
  });
  tearDown(GamePreset.clear);

  for (final (mode, alias, settings, normal) in [
    ('classic', 'classic', false, null),
    ('towers', 'towers', true, 'towers'),
    ('unequal', 'unequal', true, 'unequal'),
    ('killer', 'killer', true, 'killer'),
    ('free', 'free', true, 'free'),
    ('animals', 'junior-size', false, 'junior'),
  ]) {
    testWidgets('$mode: six real wins, cold resume and first regular move', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final route = '/games/sudoku?mode=$alias';
      final progress = 'psygames_sudoku_${mode}_growth_step___shared__';
      final stars = 'psygames_sudoku_${mode}_growth_stars___shared__';
      final ordinaryKey = switch (normal) {
        null => 'psygames_sudoku_level___shared__',
        'junior' => 'psygames_sudoku_junior_level___shared__',
        _ => 'psygames_sudoku_${normal}_step___shared__',
      };
      var state = await SharedState.open();
      await _open(t, state, route);
      if (settings) await _tap(t, find.byKey(Key('setup-$mode-growth')));
      await _tap(t, find.byKey(const Key('game-start')));
      for (var size = 4; size <= 9; size++) {
        await _waitFor(t, find.byKey(_firstCell));
        expect(_sudoku(t).n, size);
        await _winSudoku(t);
        if (size < 9) {
          await _waitFor(t, find.byKey(const Key('next')));
          expect(state.get(progress), '${size - 2}');
          await _tap(t, find.byKey(const Key('next')));
          await _waitFor(t, find.byKey(Key('cell_${size}_$size')));
          expect(_sudoku(t).n, size + 1);
          await t.pumpWidget(const SizedBox());
          await t.pump();
          state = await SharedState.open();
          await _open(t, state, '$route&resume=1');
          await _waitFor(t, find.byKey(_firstCell));
          expect(_sudoku(t).n, size + 1);
        } else {
          final next = find.text(L.t('sudokuRegularLevels'));
          await _waitFor(t, next);
          expect(state.get(progress), '6');
          if (mode == 'towers') {
            for (var frame = 0; frame < 5; frame++) {
              await _frame(t, frame);
            }
          }
          await _tap(t, next);
          await _waitFor(t, find.byKey(_firstCell));
          expect(state.get(ordinaryKey), anyOf(isNull, '1'));
          final regular = _sudoku(t);
          final empty = [
            for (var r = 0; r < regular.n; r++)
              for (var c = 0; c < regular.n; c++)
                if (regular.grid[r][c] == 0) (r, c),
          ].first;
          if (mode == 'towers') await _frame(t, 5);
          await _digit(
            t,
            empty.$1,
            empty.$2,
            regular.solution[empty.$1][empty.$2],
          );
          expect(
            _sudoku(t).grid[empty.$1][empty.$2],
            regular.solution[empty.$1][empty.$2],
          );
          if (mode == 'towers') {
            for (var frame = 6; frame < 12; frame++) {
              await _frame(t, frame);
            }
          }
          expect(state.get(stars), contains('"6"'));
        }
      }
    });
  }

  testWidgets('old Towers profile keeps stage, stars, digit and pencil', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const route = '/games/sudoku?mode=towers';
    const progress = 'psygames_sudoku_towers_step___shared__';
    const stars = 'psygames_sudoku_towers_stars___shared__';
    const resume = 'psygames_resume_sudoku_towers___shared__';
    final state = await SharedState.open();
    await state.set(progress, '3');
    await state.set(stars, '{"1":3,"2":2}');
    await _open(t, state, '$route&auto=1');
    await _waitFor(t, find.byKey(_firstCell));
    final regular = _sudoku(t);
    final empty = [
      for (var r = 0; r < regular.n; r++)
        for (var c = 0; c < regular.n; c++)
          if (regular.grid[r][c] == 0) (r, c),
    ];
    final (r, c) = empty.first;
    final (pr, pc) = empty[1];
    await _digit(t, r, c, regular.solution[r][c]);
    await _tap(t, find.byKey(const Key('pencil')));
    await _digit(t, pr, pc, regular.solution[pr][pc]);
    await _waitFor(t, find.byKey(Key('marks_${pr}_$pc')));
    await t.pumpWidget(const SizedBox());
    await t.pump();
    final saved = state.get(resume);
    expect(saved, isNotNull);
    expect(state.get(stars), '{"1":3,"2":2}');
    if (_oldProfile.isNotEmpty) {
      await t.runAsync(
        () => File(_oldProfile).writeAsString(jsonEncode(state.snapshot())),
      );
    }

    final reopened = await SharedState.open();
    await reopened.set('psygames_sudoku_towers_growth_step___shared__', '6');
    await _open(t, reopened, route);
    await _tap(t, find.byKey(const Key('setup-towers-growth')));
    await _tap(t, find.byKey(const Key('game-start')));
    await _waitFor(t, find.byKey(const Key('cell_8_8')));
    await _winSudoku(t);
    await _tap(t, find.text(L.t('sudokuRegularLevels')));
    await _waitFor(t, find.byKey(_firstCell));
    expect(reopened.get(progress), '3');
    expect(reopened.get(stars), '{"1":3,"2":2}');
    expect(reopened.get(resume), saved);
    expect(_sudoku(t).given, regular.given);
    expect(_sudoku(t).grid[r][c], regular.solution[r][c]);
    expect(find.byKey(Key('marks_${pr}_$pc')), findsOneWidget);
    final (nr, nc) = empty[2];
    await _digit(t, nr, nc, regular.solution[nr][nc]);
    expect(_sudoku(t).grid[nr][nc], regular.solution[nr][nc]);
  });

  testWidgets('cats: six real wins, cold resume and first regular move', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const route = '/games/cats?mode=sizes';
    const progress = 'psygames_cats_sizes_level___shared__';
    var state = await SharedState.open();
    await _open(t, state, '$route&auto=1');
    for (var size = 4; size <= 9; size++) {
      await _waitFor(t, find.byKey(_firstCell));
      final board = t.widget<CatsBoardView>(find.byType(CatsBoardView)).board;
      expect(board.n, size);
      for (var row = 0; row < size; row++) {
        await t.longPress(
          find.byKey(Key('cell_${row}_${board.solution[row]}')),
        );
        await t.pump();
      }
      if (size < 9) {
        final next = find.byKey(const Key('level-result-next'));
        await _waitFor(t, next);
        expect(state.get(progress), '${size - 2}');
        await _tap(t, next);
        await _waitFor(t, find.byKey(Key('cell_${size}_$size')));
        await t.pumpWidget(const SizedBox());
        await t.pump();
        state = await SharedState.open();
        await _open(t, state, '$route&auto=1');
      } else {
        await _tap(t, find.text(L.t('sudokuRegularLevels')));
        await _waitFor(t, find.byKey(_firstCell));
        expect(state.get('psygames_cats_level___shared__'), anyOf(isNull, '1'));
        final regular = t
            .widget<CatsBoardView>(find.byType(CatsBoardView))
            .board;
        await t.longPress(find.byKey(Key('cell_0_${regular.solution.first}')));
        await t.pump();
        expect(
          find.byKey(Key('cat_0_${regular.solution.first}')),
          findsOneWidget,
        );
      }
    }
  });
}

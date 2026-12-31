import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/fixed_task.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/sudoku/championship/board.dart';
import 'package:psygames_flutter/games/sudoku/championship/puzzle.dart';
import 'package:psygames_flutter/games/traffic_jam/screen.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/games/word_search/skip_word_search.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';

import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('WORLD_REVIEW_OUTPUT');

void main() {
  if (_output.isEmpty) {
    test('manual integrated screenshots', () {}, skip: true);
    return;
  }
  for (final hub in ['sorting', 'words', 'counting', 'search', 'spatial']) {
    testWidgets('current $hub hub in the integrated catalogue', (t) async {
      final capture = SpatialFrameCapture(t, '$_output/hubs');
      await capture.prepare();
      LevelLadder.newScreen();
      await capture.open(
        '/games/$hub-hub',
        Brightness.light,
        initialPrefs: {'language': 'ru'},
        autoStart: false,
      );
      expect(find.byType(HubScreen), findsOneWidget);
      await capture.save(hub);
    });
  }

  for (final (width, height) in [(312.0, 730.0), (402.0, 874.0)]) {
    for (final brightness in Brightness.values) {
      testWidgets('Skip Word Search $width ${brightness.name}', (t) async {
        final capture = SpatialFrameCapture(
          t,
          '$_output/words/${width.toInt()}',
        );
        await capture.prepare();
        t.view.physicalSize = Size(width, height);
        final locale = brightness == Brightness.light ? 'ru' : 'en';
        await t.runAsync(() => L.load(locale));
        LevelLadder.newScreen();
        await capture.open(
          skipWordSearchRoute,
          brightness,
          initialPrefs: {'language': locale},
          autoStart: false,
        );
        final prefix = 'ww258-${brightness.name}';
        await capture.save('$prefix-entry');
        await capture.tap('game-start');
        await capture.save('$prefix-game');
        final board = skipWordSearchBanks[locale]!.first;
        for (final path in board.words.map((w) => board.solutions(w).single)) {
          await capture.tap('skip-word-cell-${path.first}');
          await capture.tap('skip-word-cell-${path.last}');
        }
        expect(find.byKey(const Key('level-result-next')), findsOneWidget);
        await capture.save('$prefix-win', settleArt: false);
      });
    }
  }

  testWidgets('carried parking and wide Sokoban fields', (t) async {
    final capture = SpatialFrameCapture(t, '$_output/previous');
    await capture.prepare();
    final bank = await loadTrafficJamBank();
    final sample = bank.firstWhere((level) {
      final long = level.board.cars.indexed
          .where((entry) => entry.$2.length == 3)
          .map((entry) => entry.$1);
      return long.any((i) => i.isEven) && long.any((i) => i.isOdd);
    });
    t.view.physicalSize = const Size(312, 730);
    LevelLadder.newScreen();
    await capture.open(
      '/games/traffic-jam',
      Brightness.light,
      create: (state) => TrafficJamScreen(state: state, levels: [sample]),
    );
    expect(find.byKey(const Key('tj-board')), findsOneWidget);
    await capture.save('parking');

    LevelLadder.newScreen();
    await capture.open(
      '/games/puzzles?mode=Sokoban',
      Brightness.light,
      create: (state) => PuzzlesScreen(
        state: state,
        mode: 'Sokoban',
        libraryPath: File('build/tatham/${TathamEngine.libraryName}')
            .absolute
            .path,
        fixedTask: const FixedPuzzleTask(
          id: 'tatham/Sokoban/16x12#2',
          mode: 'Sokoban',
          params: '16x12',
          seed: 2,
          level: 4,
        ),
      ),
    );
    final board = find.byKey(const Key('board'));
    expect(board, findsOneWidget);
    final size = t.getSize(board);
    expect(size.width / size.height, closeTo(12 / 16, .001));
    await capture.save('sokoban');
  });

  for (final kind in ChampionshipVariant.values) {
    for (final brightness in Brightness.values) {
      testWidgets('carried championship ${kind.id}, ${brightness.name}', (
        t,
      ) async {
        final capture = SpatialFrameCapture(t, '$_output/previous');
        await capture.prepare();
        final dark = brightness == Brightness.dark;
        if (dark) t.view.physicalSize = const Size(312, 730);
        LevelLadder.newScreen();
          final prefix = dark ? '${kind.id}-dark' : kind.id;
          await capture.open(kind.route, brightness, autoStart: false);
          expect(find.byKey(const Key('game-start')), findsOneWidget);
          await capture.save('$prefix-entry');
          await capture.tap('game-start');
        expect(find.byType(ChampionshipBoard), findsOneWidget);
        for (final item in ['level', 'progress', 'stars']) {
          expect(find.byKey(Key('championship-hud-$item')), findsOneWidget);
        }
          await capture.save(prefix);
      });
    }
  }
}

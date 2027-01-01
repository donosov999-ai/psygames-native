import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/gardens.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'diogen_variants_test.dart' show tap, until;
import 'hybrid_overlay_route_repro_test.dart'
    show FakeWebViewPlatform, resetHarnessSingletons;
import 'support/sudoku_hub.dart';

const fixedRegions = [(0, 6), (2, 14), (10, 10), (11, 11), (24, 24), (19, 19)];

String get _library =>
    '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (!File(_library).existsSync()) {
      final built = Process.runSync('bash', ['tool/build_tatham.sh']);
      expect(built.exitCode, 0, reason: '${built.stderr}');
    }
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
  });

  test('the authored garden has one exact cover by squares', () {
    final side = gardensBoard.size;
    final clues = gardensBoard.clues;
    final candidates = List.generate(side * side, (_) => <int>[]);
    for (var edge = 1; edge <= side; edge++) {
      for (var y = 0; y + edge <= side; y++) {
        for (var x = 0; x + edge <= side; x++) {
          final cells = [
            for (var i = y; i < y + edge; i++)
              for (var j = x; j < x + edge; j++) i * side + j,
          ];
          final labels = cells.where(clues.containsKey).toList();
          if (labels.length != 1 || clues[labels.single] != cells.length) {
            continue;
          }
          final mask = cells.fold<int>(0, (bits, cell) => bits | 1 << cell);
          for (final cell in cells) {
            candidates[cell].add(mask);
          }
        }
      }
    }
    int covers(int used) {
      for (var cell = 0; cell < candidates.length; cell++) {
        if (used & (1 << cell) != 0) continue;
        return candidates[cell]
            .where((square) => square & used == 0)
            .fold<int>(0, (count, square) => count + covers(used | square));
      }
      return 1;
    }

    expect(covers(0), 1);
  });

  testWidgets(
    'Square Gardens reuses Rectangles, rejects its non-square solution, and resumes',
    (t) async {
      resetHarnessSingletons();
      TathamEngine.debugLibraryPath = _library;
      addTearDown(() => TathamEngine.debugLibraryPath = null);
      SharedPreferences.setMockInitialValues({
        'psygames_first_run_done': '1',
        'psygames_rules_seen_/games/sudoku-hub': '1',
        'psygames_rules_seen_/games/square-gardens': '1',
        'psygames_puzzles_rectangles_level___shared__': '6',
      });
      final state = await SharedState.open();
      final server = (await t.runAsync(AssetServer.start))!;
      addTearDown(server.stop);
      final web = FakeWebViewPlatform();
      WebViewPlatform.instance = web;
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = effects);
      await t.pumpWidget(
        MaterialApp(
          home: HybridApp(state: state, server: server),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      web.controllers.first.emit(SharedState.channel, {
        'op': 'route',
        'url': '${server.origin}/games/sudoku-hub',
      });
      const route = '/games/square-gardens';
      final board = find.byKey(const Key('board'));

      Future<void> open({bool returning = false}) async {
        if (!returning) {
          final card = find.byKey(
            Key('hub-card-${sudokuHubCard(route)}'),
          );
          await until(t, card);
          await t.ensureVisible(card);
          await t.pump(const Duration(milliseconds: 500));
          await t.tap(card.hitTestable());
        }
        final mode = find.byKey(const Key('hub-mode-$route'));
        await showHubMode(t, route);
        await until(t, mode);
        await t.ensureVisible(mode);
        await t.pump(const Duration(milliseconds: 350));
        await tap(t, 'hub-mode-$route');
        await tap(t, 'hub-mode-play');
        await until(t, board);
        await t.pump(const Duration(milliseconds: 400));
      }

      Future<void> draw((int, int) corners) async {
        final rect = t.getRect(board);
        final paint = find.descendant(
          of: board,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is PuzzlePainter,
          ),
        );
        final painter = t.widget<CustomPaint>(paint).painter! as PuzzlePainter;
        final viewport = PuzzleViewport.fit(
          rect.size,
          painter.engineSize,
          painter.viewport,
        );
        final step = (painter.engineSize.w - 1) / 6.5;
        Offset at(int i) =>
            rect.topLeft +
            viewport.origin +
            Offset((i % 5 + 1.25) * step, (i ~/ 5 + 1.25) * step) *
                viewport.scale;
        final singleton = corners.$1 == corners.$2;
        final pad = singleton
            ? Offset(step, step) * viewport.scale * .40
            : Offset.zero;
        final from = at(corners.$1) - pad, to = at(corners.$2) + pad;
        final g = await t.startGesture(from);
        await g.moveTo((from + to) / 2);
        await g.moveTo(to);
        await g.up();
        await t.pump(const Duration(milliseconds: 180));
      }

      await open();
      expect(find.text(L.t('diogenGardens')), findsOneWidget);
      await tap(t, 'game-help-menu');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-lesson')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('game-rules')).hitTestable(), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await draw(fixedRegions.first);
      final position = PuzzlesScreen.debugEngine!.statePos;
      expect(position, greaterThan(1));
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pump(const Duration(milliseconds: 700));
      await open(returning: true);
      expect(PuzzlesScreen.debugEngine!.statePos, position);
      for (final region in fixedRegions.skip(1)) {
        await draw(region);
      }
      for (final wrong in [(15, 18), (20, 23)]) {
        await draw(wrong);
      }
      final engine = PuzzlesScreen.debugEngine!;
      expect(engine.status, 1);
      expect(gardensBoard.acceptsFinished(engine.saveGame()), isFalse);
      final store = SharedLevelStore(state);
      expect(await store.readStars(gardensGameId), isEmpty);
      expect(find.text(L.t('diogenOnlySquares')), findsWidgets);
      await draw((15, 21));
      await draw((17, 23));
      await until(t, find.byType(LevelResult));
      expect(gardensBoard.acceptsFinished(engine.saveGame()), isTrue);
      expect(await store.readStars(gardensGameId), {1: 3});
      expect(state.get('psygames_puzzles_rectangles_level___shared__'), '6');
      expect(t.takeException(), isNull);
    },
  );
}

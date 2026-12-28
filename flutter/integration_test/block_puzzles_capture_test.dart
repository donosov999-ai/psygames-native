import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native Sorting hub, three block modes, lessons and results', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    await L.load('ru');
    const output = String.fromEnvironment('BLOCK_CAPTURE_OUTPUT');
    Future<void> frame() async {
      await t.pump(const Duration(milliseconds: 260));
      await t.pump(const Duration(milliseconds: 60));
    }

    Future<void> tap(Finder finder) async {
      await t.ensureVisible(finder.last);
      await frame();
      await t.tap(finder.hitTestable().last);
      await frame();
    }

    Future<void> capture(String name) async {
      await frame();
      final bytes = await binding.takeScreenshot(name);
      if (output.isNotEmpty) {
        await File('$output/$name.png').writeAsBytes(bytes);
      }
    }

    for (final mode in [
      BlockMode.classic,
      BlockMode.squares,
      BlockMode.challenge,
    ]) {
      final tag = mode.name;
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      final bright = mode == BlockMode.squares
          ? Brightness.dark
          : Brightness.light;
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(
            state,
            brightness: bright,
            templateOverride: UiTemplate.aurora,
          ),
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      final pending = nav.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => SortingHubScreen(state: state, isNative: (_) => true),
        ),
      );
      await frame();
      final card = key('hub-card-/games/block-puzzles');
      if (card.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          card,
          140,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(card);
      await capture('$tag-hub');
      await tap(card);
      final suffix = mode == BlockMode.classic ? '' : '?mode=$tag';
      final route = '/games/block-puzzles$suffix';
      for (final path in [
        '/games/block-puzzles',
        '/games/block-puzzles?mode=squares',
        '/games/block-puzzles?mode=challenge',
      ]) {
        expect(key('hub-mode-$path'), findsOneWidget);
      }
      await tap(key('hub-mode-$route'));
      final modePreview = key('hub-mode-preview');
      expect(
        t.getBottomLeft(modePreview).dy,
        lessThan(t.getTopLeft(key('hub-mode-/games/block-puzzles')).dy),
      );
      expect(
        find.descendant(
          of: modePreview,
          matching: key('block-tile-${mode.size - 1}-${mode.size - 1}'),
        ),
        findsOneWidget,
      );
      await capture('$tag-modes');
      await tap(key('hub-mode-play'));
      await frame();
      expect(key('hub-field-/games/block-puzzles-1'), findsOneWidget);
      expect(
        key('block-tile-${mode.size - 1}-${mode.size - 1}'),
        findsOneWidget,
      );
      if (mode == BlockMode.challenge) {
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).last,
          20,
        );
      } else {
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).last,
          BlockMode.scoreGoals.length,
        );
      }
      await capture('$tag-entry');
      await tap(key('hub-mode-home-start'));
      final entry = await pending;
      expect(entry?.route, route);
      expect(entry?.launchParams['auto'], '1');
      LevelLadder.newScreen();
      final draft = ResumeStore(state, mode.gameId, 1);
      if (mode == BlockMode.classic) {
        final board = BlockBoard(
          mode: mode,
          occupied: {
            for (var x = 0; x < 7; x++) Point(x, 4),
            for (var y = 0; y < 8; y++)
              if (y != 4)
                for (var x = 0; x < 8; x++)
                  if ((x + y).isEven) Point(x, y),
          },
          tray: [0, 5, 5],
          seed: 1,
        );
        await draft.save({'level': 1, 'board': board.toJson()});
      }
      if (mode == BlockMode.squares && key('level-result').evaluate().isEmpty) {
        final board = BlockBoard(
          mode: mode,
          occupied: {
            for (var i = 0; i < 8; i++) Point(i % 3, i ~/ 3),
            for (var y = 0; y < 9; y++)
              for (var x = 0; x < 9; x++)
                if ((x >= 3 || y >= 3) && (x + y).isEven) Point(x, y),
          },
          tray: [0, 5, 5],
          seed: 1,
        );
        await draft.save({'level': 1, 'board': board.toJson()});
      }
      final build = HybridApp.native[route]!;
      GamePreset.set(entry!.launchParams);
      nav.push(
        MaterialPageRoute(
          builder: (_) => AuroraGameScope(route: route, child: build(state)),
        ),
      );
      await frame();
      await tap(key('game-lesson'));
      final player = key('lesson-play');
      if (player.evaluate().isNotEmpty) await tap(player);
      await capture('$tag-lesson-before');
      for (var i = 0; i < 3; i++) {
        final next = key('lesson-next');
        if (next.evaluate().isNotEmpty) await tap(next);
        await capture('$tag-lesson-$i');
      }
      nav.pop();
      await frame();
      // Re-enter a clean attempt after viewing the demonstration.
      LevelLadder.newScreen();
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) => AuroraGameScope(route: route, child: build(state)),
        ),
      );
      await t.pumpAndSettle();
      await capture('$tag-field');
      await tap(key('block-piece-0'));
      final anchor = mode == BlockMode.classic
          ? '7-4'
          : mode == BlockMode.squares
          ? '2-2'
          : '1-5';
      await tap(key('block-cell-$anchor'));
      await capture('$tag-cleared');
      if (mode == BlockMode.squares) {
        await tap(key('block-piece-1'));
        await tap(key('block-cell-0-0'));
      }
      if (mode != BlockMode.challenge) {
        expect(key('level-result'), findsOneWidget);
      }
      await capture('$tag-result');
      expect(t.takeException(), isNull);
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}

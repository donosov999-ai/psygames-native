import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/block_puzzles/challenges.dart';
import 'package:psygames_flutter/games/block_puzzles/daily.dart';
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
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Sorting hub expansion, rules, moves, resume and results', (
    t,
  ) async {
    await L.load('ru');
    const output = String.fromEnvironment('BLOCK_CAPTURE_OUTPUT');

    Future<void> frame() async {
      await t.pump(const Duration(milliseconds: 280));
      await t.pump(const Duration(milliseconds: 90));
    }

    Future<void> tap(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          finder,
          125,
          scrollable: find.byType(Scrollable).first,
        );
      }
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

    for (final (mode, brightness) in [
      (BlockMode.daily, Brightness.light),
      (BlockMode.wide, Brightness.dark),
      (BlockMode.rotate, Brightness.light),
      (BlockMode.challenge, Brightness.dark),
    ]) {
      await t.pumpWidget(const SizedBox.shrink());
      await frame();
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final round = mode == BlockMode.daily
          ? BlockDailyRound.today(DateTime(2026, 12, 1))
          : null;
      if (round != null) await BlockDailyStore(state).save(round);
      final level = mode == BlockMode.challenge ? 11 : 1;
      if (mode == BlockMode.challenge) {
        await store.writeInt('${mode.gameId}.level', level);
        await store.writeInt('${mode.gameId}.best', level);
        await store.writeStars(mode.gameId, {10: 3});
      }
      final modeTag = mode.name;
      final route = mode.route;
      GamePreset.clear();

      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(
            state,
            brightness: brightness,
            templateOverride: UiTemplate.aurora,
          ),
          home: const Scaffold(),
        ),
      );
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      final pending = nav.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => SortingHubScreen(state: state, isNative: (_) => true),
        ),
      );
      await frame();
      await tap(key('hub-card-/games/block-puzzles'));
      await tap(key('hub-mode-$route'));
      final preview = key('hub-mode-preview');
      final scroll = t.state<ScrollableState>(find.byType(Scrollable).first);
      scroll.position.jumpTo(0);
      await frame();
      expect(preview, findsOneWidget);
      expect(
        t.getBottomLeft(preview).dy,
        lessThan(t.getTopLeft(key('hub-mode-/games/block-puzzles')).dy),
      );
      await capture('$modeTag-modes');
      await tap(key('hub-mode-play'));
      expect(key('hub-field-/games/block-puzzles-$level'), findsOneWidget);
      if (mode.ranked) {
        final trail = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
        expect(trail.last, mode == BlockMode.rotate ? 10 : 20);
        expect(trail.current, level);
      }
      await capture('$modeTag-entry');
      await tap(key('hub-mode-home-start'));
      final entry = (await pending)!;
      expect(entry.route, route);

      if (mode == BlockMode.wide) {
        final board = BlockBoard(
          mode: mode,
          seed: 1,
          tray: [0, 5, 5],
          occupied: {
            for (var x = 0; x < 9; x++) Point(x, 4),
            for (var y = 0; y < 10; y++)
              if (y != 4)
                for (var x = 0; x < 10; x++)
                  if ((x + y).isEven) Point(x, y),
          },
        );
        await ResumeStore(
          state,
          mode.gameId,
          1,
        ).save({'level': 1, 'board': board.toJson()});
      }

      void openPlay() {
        GamePreset.set(entry.launchParams);
        LevelLadder.newScreen();
        nav.push(
          MaterialPageRoute(
            builder: (_) => AuroraGameScope(
              route: route,
              child: HybridApp.native[route]!(state),
            ),
          ),
        );
      }

      openPlay();
      await frame();
      await tap(key('game-lesson'));
      final player = key('lesson-play');
      if (player.evaluate().isNotEmpty) await tap(player);
      await capture('$modeTag-lesson-before');
      for (var i = 0; i < 3; i++) {
        final next = key('lesson-next');
        if (next.evaluate().isNotEmpty) await tap(next);
        await capture('$modeTag-lesson-$i');
      }
      nav.pop();
      await frame();
      // Start an independent attempt after the lesson.
      nav.pop();
      await frame();
      openPlay();
      await frame();
      await capture('$modeTag-field');

      if (mode == BlockMode.wide) {
        await tap(key('block-piece-0'));
        await tap(key('block-cell-9-4'));
        expect(key('level-result'), findsOneWidget);
      } else {
        final task = round?.task ?? blockLevelBank(mode)[level - 1];
        for (final (index, move) in task.solution.indexed) {
          await tap(key('block-piece-${move.slot}'));
          final orientation = task.solutionOrientations[index] ?? 0;
          for (var turn = 0; turn < orientation; turn++) {
            await tap(key('block-rotate'));
          }
          if (mode == BlockMode.rotate) await capture('rotate-turned-piece');
          await tap(key('block-cell-${move.anchor.x}-${move.anchor.y}'));
          if (mode == BlockMode.daily &&
              index == 0 &&
              task.solution.length > 1) {
            nav.pop();
            await frame();
            openPlay();
            await frame();
            expect(key('block-piece-${move.slot}'), findsNothing);
            await capture('daily-resumed');
          }
        }
        if (round != null) {
          expect(BlockDailyStore(state).completed(round.day), isTrue);
          expect(find.text(L.t('blockDailyWon')), findsWidgets);
        } else {
          expect(await store.readInt('${mode.gameId}.best'), level + 1);
          expect((await store.readStars(mode.gameId))[level], 3);
          if (mode == BlockMode.challenge) {
            expect((await store.readStars(mode.gameId))[10], 3);
          }
        }
      }
      await capture('$modeTag-result');
      if (round != null) {
        await tap(find.text(L.t('blockDailyToday')));
        final today = BlockDailyRound.dayOf(DateTime.now());
        expect(BlockDailyStore(state).open(DateTime.now()).day, today);
        expect(BlockDailyStore(state).completed(today), isFalse);
        await capture('daily-current-day');
      }
      expect(t.takeException(), isNull);
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}

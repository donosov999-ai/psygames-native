import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/words_hub/championship/bank.dart';
import 'package:psygames_flutter/games/words_hub/championship/model.dart';
import 'package:psygames_flutter/games/words_hub/families.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'attention_haptic_probe.dart';
import 'championship_word_moves.dart';
import 'sudoku_hub.dart' show hubCard, showHubMode;

Future<void> _tap(WidgetTester tester, String key) async {
  final control = find.byKey(ValueKey(key));
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget, reason: key);
  await tester.tap(control);
  await tester.pumpAndSettle();
}

Future<void> _turn(
  WidgetTester tester,
  ChampionshipBoard board,
  int step,
  List<int> turn,
) async {
  switch (board) {
    case RackChampionshipBoard():
    case DirectedPairBoard():
      for (final i in turn) {
        await _tap(tester, 'championship-rack-$i');
      }
    case PathChampionshipBoard():
      if (board.placementTurns != 0 && step == 0) {
        for (final (index, tile) in turn.indexed) {
          await _tap(tester, 'championship-cell-${board.blanks[index]}');
          await _tap(tester, 'championship-option-$tile');
        }
        return;
      }
      for (final i in turn) {
        await _tap(
          tester,
          step < board.pathFinish
              ? 'championship-cell-$i'
              : 'championship-option-$i',
        );
      }
    case CrosswordLoopBoard():
      for (final i in turn) {
        await _tap(
          tester,
          step < board.clues.length
              ? 'championship-option-$i'
              : 'championship-cell-$i',
        );
      }
    case RebusCrosswordBoard():
      final across = board.armCells(
        board.across.answer,
        board.acrossPair,
        across: true,
      );
      final down = board.armCells(
        board.down.answer,
        board.downPair,
        across: false,
      );
      for (final (square, tile) in turn.indexed) {
        final c = across.indexOf(square);
        final r = c == -1 ? down.indexOf(square) : board.downPair;
        await _tap(
          tester,
          'championship-cross-$r-${c == -1 ? board.acrossPair : c}',
        );
        await _tap(tester, 'championship-option-$tile');
      }
    case CrosswordBuildBoard():
      await _tap(tester, 'championship-clue-ending-${turn[0]}');
      await _tap(tester, 'championship-clue-answer-${turn[1]}');
    default:
      await _tap(tester, 'championship-option-${turn.single}');
  }
}

void registerChampionshipWordScenarios({
  Future<void> Function(String)? capture,
}) {
  final captures = capture != null;
  for (final mode in WordChampionshipMode.values) {
    for (final (language, brightness, size) in [
      ('en', Brightness.light, const Size(312, 680)),
      ('ru', Brightness.dark, const Size(402, 874)),
      if (captures) ('ru', Brightness.light, const Size(402, 874)),
      if (captures) ('en', Brightness.dark, const Size(312, 680)),
    ]) {
      final name =
          '${mode.name}-$language-${brightness.name}-${size.width.toInt()}x${size.height.toInt()}';
      testWidgets('words hub $name', (tester) async {
        final soundOn = brightness == Brightness.light;
        final pulses = recordAttentionHaptics();
        final id = mode.progressId(language);
        SharedPreferences.setMockInitialValues({
          'language': language,
          hapticKey: '$soundOn',
          'psygames_anagrams_level___shared__': '8',
        });
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.runAsync(() async {
          await L.load(language);
          await GameRules.load();
        });
        final state = await SharedState.open();
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              templateOverride: UiTemplate.aurora,
              brightness: brightness,
            ),
            home: const Scaffold(),
          ),
        );
        final nav = navigator.currentState!;
        final selection = nav.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native['/games/words-hub']!(state),
          ),
        );
        await tester.pumpAndSettle();
        final family = wordsFamilies.singleWhere(
          (family) => family.routes.contains(mode.route),
        );
        final card = hubCard(family.routes.first);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        expect(card.hitTestable(), findsOneWidget);
        await tester.tap(card);
        await tester.pumpAndSettle();
        await showHubMode(tester, mode.route);
        await _tap(tester, 'hub-mode-${mode.route}');
        await capture?.call('$name-01-entry');
        await _tap(tester, 'hub-mode-play');
        final chosen = (await selection)!;
        expect(chosen.route, mode.route);
        GamePreset.set({
          ...HybridApp.queryOf(chosen.route),
          ...chosen.launchParams,
          'hubModePicked': '1',
        });
        GameRules.currentRoute = mode.route;
        addTearDown(() {
          GamePreset.clear();
          GameRules.currentRoute = null;
        });

        Future<void> openGame() async {
          LevelLadder.newScreen();
          nav.push<void>(
            MaterialPageRoute(
              builder: (_) => RestartScope(
                builder: (_) => AuroraGameScope(
                  route: mode.route,
                  child: HybridApp.native[mode.route]!(state),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
            await _tap(tester, 'game-start');
          }
          expect(
            find.byKey(const Key('championship-playing-field')),
            findsOneWidget,
          );
        }

        await openGame();
        expect(find.byKey(const Key('game-header-aurora')), findsOneWidget);
        expect(
          find.byKey(const Key('game-pause')).hitTestable(),
          findsOneWidget,
        );
        await capture?.call('$name-02-play');
        final board = (await ChampionshipWordBank.load(language))!.levels(mode).first;
        final solution = championshipSolution(board);
        pulses.clear();
        if (mode == WordChampionshipMode.classicBank) {
          final field = find.byKey(const Key('championship-playing-field'));
          final footer = find.byKey(const Key('game-pause'));
          final fieldBefore = tester.getRect(field);
          final footerBefore = tester.getRect(footer);
          final wrong = solution.single.reversed.toList();
          for (final tile in wrong.take(wrong.length - 1)) {
            await _tap(tester, 'championship-rack-$tile');
          }
          expect(pulses, isEmpty);
          await _tap(tester, 'championship-rack-${wrong.last}');
          expect(
            pulses.where((pulse) => pulse.endsWith('heavyImpact')),
            hasLength(soundOn ? 1 : 0),
          );
          expect(tester.getRect(field), fieldBefore);
          expect(tester.getRect(footer), footerBefore);
          await capture?.call('$name-02b-error');
          await _tap(tester, 'championship-undo');
        }
        for (final (step, turn) in solution.indexed) {
          if (step == 1 && !captures) {
            nav.pop();
            await tester.pumpAndSettle();
            final afterExit = pulses.toList();
            await openGame();
            expect(
              pulses.where((p) => p.endsWith('mediumImpact')),
              afterExit.where((p) => p.endsWith('mediumImpact')),
            );
          }
          await _turn(tester, board, step, turn);
        }
        final store = SharedLevelStore(state);
        expect(await store.readInt('$id.level'), 2);
        expect(await store.readStars(id), {1: 3});
        expect(await store.readInt('anagrams.level'), 8);
        expect(
          pulses.where((pulse) => pulse.endsWith('mediumImpact')),
          hasLength(soundOn ? 1 : 0),
        );
        expect(find.byKey(const Key('level-result-next')), findsWidgets);
        await capture?.call('$name-03-win');
        expect(tester.takeException(), isNull);
      });
    }
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/hanoi/board.dart';
import 'package:psygames_flutter/games/hanoi/model.dart';
import 'package:psygames_flutter/games/hanoi/screen.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _until(
  WidgetTester tester,
  bool Function() ready,
  String label, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final limit = Stopwatch()..start();
  while (!ready() && limit.elapsed < timeout) {
    await tester.pump(const Duration(milliseconds: 60));
  }
  expect(ready(), isTrue, reason: label);
}

Future<void> _see(WidgetTester tester, Finder finder, String label) =>
    _until(tester, () => finder.evaluate().isNotEmpty, label);

// Use the visible L1 arithmetic, not the game's internal answer or RNG.
int _answer(String display) {
  final parts = display.split('=').first.replaceAll('−', '-').trim().split(' ');
  var a = int.parse(parts.first);
  for (var i = 1; i < parts.length; i += 2) {
    final b = int.parse(parts[i + 1]);
    a = switch (parts[i]) {
      '+' => a + b,
      '-' => a - b,
      final op => throw StateError('Unexpected L1 operation: $op'),
    };
  }
  return a;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('phone: Hanoi replay earns stars without a new level', (t) async {
    const level = 'psygames_hanoi_level_nzt48';
    const best = 'psygames_hanoi_best_nzt48';
    const reward = 'psygames_hanoi_stars_nzt48';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_sound_enabled': 'false',
      'language': 'ru',
      level: '2',
      best: '2',
    });
    final state = await SharedState.open();
    await L.load('ru');
    await LevelRules.load();
    GamePreset.set({'menuReplayLevel': '1'});
    addTearDown(GamePreset.clear);
    await t.pumpWidget(MaterialApp(
      theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
      home: HanoiScreen(state: state),
    ));
    final board = find.byType(HanoiBoard, skipOffstage: false);
    await _see(t, _key('peg-0').hitTestable(), 'the replay field opens');
    final gotIt = find.text(L.t('ctaGotIt')).hitTestable();
    if (gotIt.evaluate().isNotEmpty) {
      await t.tap(gotIt);
      await t.pumpAndSettle();
    }
    for (final (from, to) in [
      (0, 2), (0, 1), (2, 1), (0, 2), (1, 0), (1, 2), (0, 2),
    ]) {
      await t.tap(_key('peg-$from').hitTestable());
      await t.pump();
      await t.tap(_key('peg-$to').hitTestable());
      await t.pump();
    }
    expect(t.widget<HanoiBoard>(board).state.solved, isTrue);
    expect(_key('level-result-stars'), findsNothing);
    expect(_key('level-result-sparks'), findsNothing);
    expect(state.get(reward), isNull);
    final confirm = find.widgetWithIcon(FilledButton, Icons.arrow_forward).hitTestable();
    await t.tap(confirm);
    final stars = _key('level-result-stars');
    await _see(t, stars, 'the saved replay is presented as a personal victory');
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    expect(_key('level-result-sparks'), findsOneWidget);
    expect(state.get(level), '2');
    expect(state.get(best), '2');
    expect(jsonDecode(state.get(reward)!), {'1': 3});
    await t.pump(const Duration(seconds: 2));
    expect(_key('level-advance-trail'), findsNothing);
    expect(_key('level-result-open-map'), findsNothing);
    expect(t.widget<HanoiBoard>(board).state.solved, isTrue);
    await t.tap(_key('level-result-next').hitTestable());
    await _until(
      t,
      () => stars.evaluate().isEmpty && !t.widget<HanoiBoard>(board).state.solved,
      'only the explicit Continue returns to level 2',
    );
    expect(t.widget<HanoiBoard>(board).state.toJson(), HanoiState.start(2).toJson());
    debugPrint('MOBILE_OUTCOME: Hanoi replay stars saved; no unlock, Continue returns to level 2');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'phone: saved win and Synapse, timed retry, non-counting puzzle review',
    (t) async {
      const sprintKey = 'psygames_math_sprint_level_nzt48';
      const sprintStars = 'psygames_math_sprint_stars_nzt48';
      const puzzleKey = 'psygames_puzzles_dominosa_level_nzt48';
      const puzzleStars = 'psygames_puzzles_dominosa_stars_nzt48';
      final server = await AssetServer.startOfflineTest();
      addTearDown(server.stop);
      final build = await server.fingerprint();
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_first_run_done': '1',
        'psygames_onboarding_picked_free': '1',
        'psygames_onboarding_picked_nzt48': '1',
        'psygames_embedded_build': build,
        'psygames_sound_enabled': 'false',
        'language': 'ru',
        sprintKey: '1',
        puzzleKey: '1',
        puzzleStars: '{"1":2}',
      });
      final state = await SharedState.open();
      await L.load('ru');
      await LevelRules.load();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: HybridApp(state: state, server: server),
        ),
      );
      await _until(t, () => HybridApp.open != null, 'native host installed');
      var hydrated = false;
      final boot = Stopwatch()..start();
      while (!hydrated && boot.elapsed < const Duration(seconds: 35)) {
        await t.pump(const Duration(milliseconds: 120));
        try {
          final ready = await HybridApp.runJs?.call(
            'Boolean(location.pathname==="/" && window.__psyReplace)',
          );
          hydrated = ready == true || ready == 'true';
        } on Exception {
          // The local WebView can be between documents on startup.
        }
      }
      expect(hydrated, isTrue, reason: 'bundled application loaded offline');

      HybridApp.open!('/games/math-sprint?duration=20');
      final preview = _key('sprint-preview-1');
      final start = _key('начать');
      await _see(t, preview, 'level 1 passive preview');
      expect(_key('setup-level-trail'), findsOneWidget);
      expect(_key('game-time-strip'), findsNothing);
      await t.tap(start.hitTestable());
      final keypad = _key('клавиатура');
      final firstDigit = _key('клавиша1').hitTestable();
      await _see(t, firstDigit, 'one Start opens real controls');
      final timer = find.byKey(
        const Key('game-time-strip'),
        skipOffstage: false,
      );
      void expectTimerPlacement() {
        final shell = find.ancestor(
          of: timer,
          matching: find.byType(GameShell),
        );
        final field = find.descendant(of: shell, matching: _key('game-field'));
        final hud = find.descendant(of: shell, matching: find.byType(GameHud));
        expect(t.getRect(timer).top, t.getRect(hud).bottom);
        expect(t.getRect(timer).bottom, t.getRect(field).top);
      }

      expect(t.widget<GameTimeStrip>(timer).progress.totalMs, 20000);
      expectTimerPlacement();
      debugPrint('MOBILE_OUTCOME: started, timer directly above the field');
      int elapsed() => t.widget<GameTimeStrip>(timer).progress.elapsedMs;
      await t.tap(_key('game-pause').hitTestable());
      final resume = _key('pause-resume');
      await _see(t, resume.hitTestable(), 'shared pause opened');
      final held = elapsed();
      await t.pump(const Duration(milliseconds: 450));
      expect(elapsed(), held, reason: 'opening pause holds the real clock');
      await t.tap(resume.hitTestable());
      await _see(t, firstDigit, 'back to the same attempt');
      debugPrint('MOBILE_OUTCOME: pause holds the clock; attempt resumed');

      final emptyAnswer = find.descendant(
        of: _key('набрано'),
        matching: find.text('—'),
      );
      final minusKey = _key('клавиша−').hitTestable();
      for (var correct = 1; correct <= sprintCorrectToPass; correct++) {
        await _until(
          t,
          () => emptyAnswer.evaluate().isNotEmpty,
          'input clears and advances after response ${correct - 1}',
          timeout: const Duration(seconds: 3),
        );
        final expression = t.widget<Text>(_key('задача')).data!;
        final answer = _answer(expression);
        if (answer < 0) {
          await t.tap(minusKey);
          await t.pump();
        }
        for (final digit in answer.abs().toString().split('')) {
          await t.tap(_key('клавиша$digit').hitTestable());
          await t.pump();
        }
        await _until(
          t,
          () => t
              .widget<GameShell>(find.byType(GameShell))
              .hud
              .any((item) => item.value == '$correct/$sprintCorrectToPass'),
          'correct response $correct to "$expression" ($answer) advances without a Check button',
          timeout: const Duration(seconds: 3),
        );
      }
      debugPrint('MOBILE_OUTCOME: entered twelve correct visible answers');
      final result = _key('level-result');
      final stars = _key('level-result-stars');
      await _see(
        t,
        stars,
        'earned stars first appear in the shared victory result',
      );
      expect(result, findsOneWidget);
      expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
      expect(state.get(sprintKey), '2');
      expect(jsonDecode(state.get(sprintStars)!), {'1': 3});
      final map = _key('level-advance-trail');
      await _see(
        t,
        map,
        'confirmed win automatically shows the shared journey',
      );
      final walked = Stopwatch()..start();
      expect(_key('level-map-synapse'), findsOneWidget);
      await _until(
        t,
        () => map.evaluate().isEmpty && keypad.evaluate().isNotEmpty,
        'journey ends before level 2 begins',
      );
      expect(walked.elapsedMilliseconds, greaterThan(1400));
      debugPrint(
        'MOBILE_OUTCOME: Math Sprint saved 1→2, three stars, Synapse journey ${walked.elapsedMilliseconds} ms',
      );

      // Let level 2 run out without errors or enough correct answers.
      await _see(
        t,
        result,
        'missed timed goal displays the shared retry result',
      );
      expect(
        find.text(
          L.f('sprintResultFail', {
            'correct': '0',
            'need': '$sprintCorrectToPass',
          }),
        ),
        findsOneWidget,
      );
      expect(stars, findsNothing);
      expect(map, findsNothing);
      expect(_key('level-result-retry-synapse'), findsOneWidget);
      expect(state.get(sprintKey), '2');
      expect(jsonDecode(state.get(sprintStars)!), {'1': 3});
      debugPrint(
        'MOBILE_OUTCOME: timeout with zero errors explained; no stars or unlock',
      );
      await t.tap(_key('level-result-leave').hitTestable());
      await _until(t, () => GamePreset.params.isEmpty, 'route closed cleanly');

      HybridApp.open!('/games/math-sprint?wu=1&duration=45');
      await _see(t, firstDigit, 'workout route starts the exercise directly');
      expect(start, findsNothing);
      expect(t.widget<GameTimeStrip>(timer).progress.totalMs, 45000);
      expectTimerPlacement();
      debugPrint(
        'MOBILE_OUTCOME: workout uses the same placement and its own duration',
      );
      Navigator.of(t.element(firstDigit)).pop();
      await _until(t, () => GamePreset.params.isEmpty, 'workout route closed');

      HybridApp.open!('/games/puzzles?mode=Dominosa');
      final board = _key('board');
      await _see(t, board, 'the mobile Tatham engine draws Dominosa');
      expect(
        t.widget<PuzzlesScreen>(find.byType(PuzzlesScreen)).mode,
        'Dominosa',
      );
      final solution = _key('puzzle-show-solution').hitTestable();
      await _see(t, solution, 'Show solution is reachable');
      await t.tap(solution);
      final retry = _key('puzzle-solution-retry');
      await _see(t, retry, 'worked board has its own retry, not a victory');
      expect(PuzzlesScreen.debugEngine!.status, 1);
      expect(result, findsNothing);
      expect(map, findsNothing);
      expect(state.get(puzzleKey), '1');
      expect(state.get(puzzleStars), '{"1":2}');
      await t.tap(retry.hitTestable());
      await _until(
        t,
        () => retry.evaluate().isEmpty && board.evaluate().isNotEmpty,
        'manual retry opens the same puzzle level',
      );
      expect(PuzzlesScreen.debugEngine!.status, 0);
      expect(state.get(puzzleKey), '1');
      expect(state.get(puzzleStars), '{"1":2}');
      debugPrint(
        'MOBILE_OUTCOME: Dominosa solution remains non-counting, retry stays on level 1',
      );
      Navigator.of(t.element(board)).pop();
      await t.pump(const Duration(milliseconds: 370));
      await _until(t, () => GamePreset.params.isEmpty, 'puzzle closed cleanly');
      await t.pumpWidget(const SizedBox());
    },
  );
}

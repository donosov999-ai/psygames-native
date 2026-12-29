import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_screen_mode.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_pilot_native_test.dart' show key, until;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('the real counting journey pauses, wins and saves stars', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await L.load('ru');
    final state = await SharedState.open();
    const hub = RunnerHub.counting;
    final entry = runnersOf(hub).first;
    final previousRoute = GameRules.currentRoute;
    GameRules.currentRoute = runnerListRoute(hub);
    addTearDown(() {
      GameRules.currentRoute = previousRoute;
      GameScreenMode.debugReset();
      state.dispose();
    });
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appShellTheme(
          state,
          brightness: Brightness.light,
          templateOverride: UiTemplate.aurora,
        ),
        home: RunnerJourneyScreen(state: state, hub: hub),
      ),
    );
    Future<void> shot(String name, {bool moving = false}) async {
      if (!moving) {
        // The drawer and the shared map are already hit-testable during their
        // entrance, but evidence should show the completed transition.
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
      }
      await binding.takeScreenshot(name);
    }

    final pause = key('field-only-pause').hitTestable();
    final resume = key('pause-resume').hitTestable();
    final start = key('runner-pilot-start').hitTestable();
    await until(t, key('nr-road-3d'));
    await until(t, start);
    final screenId = GameScreenMode.idOf(runnerListRoute(hub))!;
    GameScreenMode.set(screenId, fullscreen: false);
    await t.pump(const Duration(milliseconds: 250));
    await until(t, key('nr-road-3d'));
    await shot('runner-header');
    GameScreenMode.set(screenId, fullscreen: true);
    await t.pump(const Duration(milliseconds: 250));
    await until(t, start);
    await t.tap(start);
    await until(t, key('runner-pilot-lane-0').hitTestable());
    await shot('runner-play', moving: true);
    await t.tap(pause);
    await until(t, resume);
    expect(isGameHeld(), isTrue);
    await shot('runner-pause');
    await t.tap(resume);
    await until(t, key('runner-pilot-lane-0').hitTestable());
    expect(runnerStarsOf(state, entry), 0);
    for (var gate = 0; gate < 16; gate++) {
      final prompt = key('runner-pilot-prompt');
      await until(t, prompt.hitTestable());
      final expression = t.widget<Text>(prompt).data!;
      final terms = RegExp(r'^([0-9]+) ([+−-]) ([0-9]+) = [?]$')
          .firstMatch(expression)!;
      final a = int.parse(terms[1]!);
      final b = int.parse(terms[3]!);
      final answer = terms[2] == '+' ? a + b : a - b;
      final choice = find
          .ancestor(
            of: find.text('$answer'),
            matching: find.byType(OutlinedButton),
          )
          .hitTestable();
      await t.tap(choice);
      if (gate < 15) {
        for (var frame = 0; frame < 140; frame++) {
          await t.pump(const Duration(milliseconds: 75));
          if (prompt.evaluate().isNotEmpty &&
              t.widget<Text>(prompt).data != expression) {
            break;
          }
        }
        expect(t.widget<Text>(prompt).data, isNot(expression));
      }
    }
    await until(t, find.text(L.t('runnerPilotPassed')));
    await t.pump(const Duration(milliseconds: 350));
    expect(runnerStarsOf(state, entry), 3);
    await shot('runner-win');
    await t.tap(pause);
    final map = find.text(L.t('levelMap')).hitTestable();
    await until(t, map);
    await t.tap(map.last);
    await until(t, key('level-map'));
    expect(key('level-stars-1'), findsOneWidget);
    await shot('runner-levels');
    final next = key('level-node-2').hitTestable();
    await until(t, next);
    await t.tap(next);
    await until(t, find.text(L.t(runnersOf(hub)[1].titleKey)).hitTestable());
    expect(runnerLevelOf(state, hub), 2);
    expect(runnerStarsOf(state, entry), 3);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

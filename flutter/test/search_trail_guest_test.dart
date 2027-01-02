import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Step;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/games/search_trail/guest.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/catalog_options.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_scope.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:psygames_flutter/shell/trail_step_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

import 'package:psygames_flutter/games/visual_search/model.dart'
    show vsLevelParams;
import 'package:psygames_flutter/games/visual_search/screen.dart' show VsGlyph;
import 'package:psygames_flutter/games/find_differences/model.dart' as diff;

List<VsGlyph> glyphs(WidgetTester tester) => tester
    .widgetList<VsGlyph>(
      find.descendant(
        of: find.byKey(const Key('board')),
        matching: find.byType(VsGlyph),
      ),
    )
    .toList();

Future<void> pick(WidgetTester tester, {required bool correct}) async {
  final target = tester.widget<VsGlyph>(find.byKey(const Key('sample')).last);
  final semantics = tester.ensureSemantics();
  try {
    final choices = [
      for (final (i, glyph) in glyphs(tester).indexed)
        if ((glyph.shape == target.shape) == correct &&
            !tester
                .getSemantics(find.byKey(Key('item$i')))
                .label
                .contains('found'))
          find.byKey(Key('item$i')).hitTestable(),
    ];
    await tester.tap(choices.firstWhere((f) => f.evaluate().isNotEmpty));
  } finally {
    semantics.dispose();
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 620));
}

Future<void> solve(
  WidgetTester tester,
  Step step, {
  bool authored = false,
}) async {
  if (step.route == '/games/visual-search') {
    for (var round = 1; round <= step.rounds!; round++) {
      final targets = vsLevelParams(step.gameLevel, round).targetCount;
      for (var i = 0; i < targets; i++) {
        await pick(tester, correct: true);
      }
    }
    return;
  }
  final surface = tester.getRect(find.byKey(const Key('сцена-право')));
  final params = diff.levelParams(step.gameLevel);
  final logical = authored ? const Size(320, 240) : surface.size;
  final rng = diff.createRng(authored ? '${step.taskId}/scene/1' : step.taskId);
  final original = diff.generateScene(
    logical.width,
    logical.height,
    params.objectCount,
    params.spriteAlphabet,
    rng,
  );
  final alternate = diff.withDifference(
    original,
    params.diffCount,
    params.spriteAlphabet,
    rng,
    subtlety: params.subtlety,
  );
  for (final index in alternate.diffIdx) {
    final dot = alternate.shapes[index];
    await tester.tapAt(
      surface.topLeft +
          Offset(
            dot.x * surface.width / logical.width,
            dot.y * surface.height / logical.height,
          ),
    );
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 805));
}

Future<void> lose(WidgetTester tester, Step step) async {
  await pick(tester, correct: false);
  await pick(tester, correct: false);
  await pick(tester, correct: true);
}

Object firstFrame(WidgetTester tester) =>
    glyphs(tester).map((g) => g.shape).toList();

void main() {
  testWidgets('a Search guest opens the exact selected Schulte task under adaptation', (t) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48'});
    await L.load('ru');
    final state = await SharedState.open();
    final steps = readTrail(File(trailAsset).readAsStringSync());
    final selected = steps.firstWhere((step) =>
        step.route == SchulteTrailTable.route && step.gameLevel == 5);
    final controller = AdaptiveTrailController(
      state: state,
      profile: 'nzt48',
      hub: 'search-test',
      taskIds: [selected.taskId],
      earnedSteps: AdaptiveTrailController.starsOnly,
      gameOf: (_) => selected.route,
    );
    final host = LevelLadder(gameId: 'search-test', store: MemoryLevelStore());
    await host.load();
    final navigator = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: AdaptiveTrailScope(
        controller: controller,
        child: Builder(builder: (context) => FilledButton(
          onPressed: () => playStep(context, state, host, selected),
          child: const Text('Play selected task'),
        )),
      ),
    ));
    await t.tap(find.text('Play selected task'));
    await t.pumpAndSettle();
    final guest = t.widget<SchulteScreen>(find.byType(SchulteScreen));
    expect(guest.trailTable?.id, selected.taskId);
    expect(guest.trailTable?.level, selected.gameLevel);
    expect(GamePreset.str('trailTask'), selected.taskId);
    expect(GamePreset.num('lvl', 0), selected.gameLevel);
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    GamePreset.clear();
  });

  testWidgets(
    'Schulte from Search restores taps, retries and advances with Synapse',
    (t) async {
      const kind = HubTrailKind.search;
      const profile = 'nzt48';
      final table = SchulteTrailTable.all.first;
      final seeded = table.deal();
      final published = readTrail(File(trailAsset).readAsStringSync());
      final imported = <String, int>{
        for (final step in published.takeWhile(
          (step) => step.taskId != table.id,
        ))
          step.taskId: 3,
      };
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_schulte_table_level_nzt48': '8',
        'psygames_schulte_table_stars_nzt48': '{"7":3}',
        AuthoredTrailProgress.key(profile, kind.host): jsonEncode(imported),
      });
      final state = await SharedState.open();
      // This probe follows both Schulte intro boards. The settings flow
      // separately proves that a fresh profile rotates after one board.
      await TrailProfileScheduleStore(state, hub: kind.host).save(
        profile,
        TrailProfileScheduleState(
          levelsPerGame: 2,
          protectedPrefix: [...imported.keys, table.id],
        ),
      );
      await L.load('ru');
      useFakeGameClock(t);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = true;
      addTearDown(() {
        GamePreset.clear();
        LevelResult.effects = effects;
      });
      final navKey = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const Scaffold()),
      );
      final nav = navKey.currentState!;
      Future<void> ready(Finder finder) async {
        await t.runAsync(() async {
          for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await t.pump(const Duration(milliseconds: 25));
          }
        });
        expect(finder, findsOneWidget);
      }

      Finder cell(int index) => find.byKey(Key('клетка$index'));
      Finder label(int index) =>
          find.descendant(of: cell(index), matching: find.byType(Text));
      Future<void> play(int target) async {
        await t.tap(cell(seeded.items.indexOf(target)));
        await t.pump();
      }

      final navChoice = nav.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/search-hub']!(state),
        ),
      );
      final card = find.byKey(ValueKey('hub-card-${kind.route}'));
      await ready(card);
      await t.pumpAndSettle();
      await t.tap(card);
      await t.pumpAndSettle();
      final chosen = (await navChoice)!.route;
      expect(chosen, kind.route);
      nav.push<void>(
        MaterialPageRoute(builder: (_) => HybridApp.native[chosen]!(state)),
      );
      final start = find.byKey(const Key('authored-trail-start'));
      final preview = find.byKey(
        ValueKey('hub-trail-preview-task-${table.id}'),
      );
      await ready(preview);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('schulte-preview-cell-8')), findsOneWidget);
      expect(cell(0), findsNothing);

      Future<void> begin() async {
        await t.tap(start);
        await t.pump();
        await ready(cell(0));
        await t.pump(const Duration(milliseconds: 450));
        expect(GamePreset.str('trailTask'), table.id);
        expect(t.widget<Text>(label(0)).data, '${seeded.items[0]}');
      }

      final saved = TrailCheckpoint.forTask(
        state,
        profile: profile,
        host: kind.host,
        id: table.id,
      );
      await begin();
      await t.pump(const Duration(milliseconds: 900));
      await play(1);
      final elapsed = saved.read()!['elapsedMs'] as int;
      expect(elapsed, greaterThan(0));
      nav.pop();
      await t.pumpAndSettle();
      await ready(preview);
      await begin();
      expect(saved.read()!['moves'], [seeded.items.indexOf(1)]);
      expect(saved.read()!['elapsedMs'], greaterThanOrEqualTo(elapsed));
      final goal = find.byKey(const Key('цель'));
      expect(t.widget<Text>(goal).data, contains('2'));

      for (var miss = 0; miss < 3; miss++) {
        await play(1);
      }
      for (var target = 2; target <= 9; target++) {
        await play(target);
      }
      final result = find.byType(LevelResult);
      await ready(result);
      for (
        var i = 0;
        i < 15 && t.widget<LevelResult>(result).report?.goalMet == null;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(t.widget<LevelResult>(result).report?.goalMet, isFalse);
      expect(AuthoredTrailProgress.read(state, profile, kind.host), imported);
      expect(saved.read(), isNull);
      final retry = find.byKey(const Key('level-result-next')).hitTestable();
      await ready(retry);
      final failedRun = GamePreset.str('ladderRun');
      await t.tap(retry);
      for (var frame = 0; frame < 40; frame++) {
        await t.pump(const Duration(milliseconds: 40));
        if (GamePreset.str('ladderRun') != failedRun &&
            result.evaluate().isEmpty &&
            cell(0).evaluate().length == 1) {
          break;
        }
      }
      expect(result, findsNothing);
      expect(GamePreset.str('ladderRun'), isNot(failedRun));
      await ready(cell(0));
      expect(GamePreset.str('trailTask'), table.id);
      expect(t.widget<Text>(label(0)).data, '${seeded.items[0]}');
      expect(t.widget<Text>(goal).data, contains('1'));

      for (var target = 1; target <= 9; target++) {
        await play(target);
      }
      await ready(result);
      for (
        var i = 0;
        i < 15 && t.widget<LevelResult>(result).report?.goalMet == null;
        i++
      ) {
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(t.widget<LevelResult>(result).report?.goalMet, isTrue);
      await t.pump(LevelTransition.closeDelay);
      final cat = find.byKey(const Key('level-map-synapse'));
      await ready(cat);
      final before = t.getCenter(cat);
      await t.pump(VictoryTrailTiming.departure);
      await t.pump(const Duration(milliseconds: 300));
      expect(t.getCenter(cat), isNot(before));
      for (var frame = 0; frame < 50 && cat.evaluate().isNotEmpty; frame++) {
        await t.pump(const Duration(milliseconds: 80));
      }
      await ready(cell(15));
      expect(GamePreset.str('trailTask'), SchulteTrailTable.all[1].id);
      expect(
        AuthoredTrailProgress.read(state, profile, kind.host)[table.id],
        3,
      );
      expect(state.get('psygames_schulte_table_level_nzt48'), '8');
      expect(state.get('psygames_schulte_table_stars_nzt48'), '{"7":3}');
    },
  );

  for (final returning in [false, true]) {
    testWidgets(
      'Pinned Search retries, auto-plays three wins and reopens (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.search;
        const hub = '/games/search-hub';
        const start = Key('authored-trail-start');
        const map = Key('level-advance-trail');
        const cat = Key('level-map-synapse');
        await L.load('ru');
        useFakeGameClock(t);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final effects = LevelResult.effects;
        LevelResult.effects = true;
        GamePreset.set({CatalogOptions.orderParam: 'recent'});
        addTearDown(() {
          LevelResult.effects = effects;
          GamePreset.clear();
        });
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          if (returning) 'psygames_visual_search_level_nzt48': '12',
          if (returning) 'psygames_visual_search_stars_nzt48': '{"11":3}',
          if (returning) 'psygames_find_differences_level_nzt48': '7',
        });
        var state = await SharedState.open();
        final steps = readTrail(File(trailAsset).readAsStringSync());
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          'nzt48',
          TrailProfileScheduleState(
            protectedPrefix: steps.take(4).map((s) => s.taskId),
          ),
        );
        final nav = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: nav, home: const Scaffold()),
        );

        Future<void> ready(Finder finder) async {
          await t.runAsync(() async {
            for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 12));
              await t.pump(const Duration(milliseconds: 35));
            }
          });
          expect(finder, findsOneWidget);
        }

        Future<void> openPinnedCard() async {
          final chosen = nav.currentState!.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
          );
          final key = ValueKey('hub-card-${kind.route}');
          await ready(find.byKey(key));
          await t.pumpAndSettle();
          final cards = find.byWidgetPredicate(
            (widget) => (widget.key?.toString() ?? '').contains('hub-card-'),
          );
          expect(cards.evaluate().first.widget.key, key);
          await t.tap(find.byKey(key));
          await t.pumpAndSettle();
          final route = (await chosen)!.route;
          expect(route, kind.route);
          nav.currentState!.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await ready(find.byKey(start));
          await t.pumpAndSettle();
        }

        await openPinnedCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(find.byKey(start));
        final board = find.byKey(const Key('board'));
        await ready(board);
        await t.pumpAndSettle();
        final initialFrame = firstFrame(t);
        final initialTarget = t
            .widget<VsGlyph>(find.byKey(const Key('sample')).last)
            .shape;
        final losingRun = GamePreset.str('ladderRun');
        await lose(t, steps.first);
        final lost = find.byType(LevelResult);
        expect(lost, findsOneWidget);
        expect(t.widget<LevelResult>(lost).passed, false);
        expect(find.byKey(map), findsNothing);
        expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), isEmpty);
        await t.tap(find.byKey(const Key('level-result-next')));
        await t.pump();
        await ready(board);
        await t.pumpAndSettle();
        expect(GamePreset.str('ladderRun'), isNot(losingRun));
        expect(GamePreset.str('trailTask'), steps.first.taskId);
        expect(firstFrame(t), initialFrame);
        expect(
          t.widget<VsGlyph>(find.byKey(const Key('sample')).last).shape,
          initialTarget,
        );
        for (var i = 0; i < 3; i++) {
          await ready(find.byKey(Key(i < 2 ? 'board' : 'сцена-право')));
          // The scene can be built during the incoming route animation, before
          // its screen-space coordinates are ready for real pointer taps.
          await t.pumpAndSettle();
          expect(GamePreset.str('trailTask'), steps[i].taskId);
          expect(GamePreset.num('ladderLevel', 0), i + 1);
          await solve(t, steps[i], authored: true);
          final result = find.byType(LevelResult);
          for (var wait = 0; wait < 30 && result.evaluate().isEmpty; wait++) {
            await t.pump(const Duration(milliseconds: 25));
          }
          expect(result, findsOneWidget, reason: 'result after step ${i + 1}');
          final outcome = t.widget<LevelResult>(result);
          expect(outcome.report?.goalMet ?? outcome.passed, true);
          // Mount the result journey in the same fake clock zone as its timers.
          await t.pump(LevelTransition.closeDelay);
          for (
            var wait = 0;
            wait < 20 && find.byKey(map).evaluate().isEmpty;
            wait++
          ) {
            await t.pump(const Duration(milliseconds: 25));
          }
          expect(find.byKey(map), findsOneWidget);
          final initial = t.getCenter(find.byKey(cat));
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(find.byKey(cat)), isNot(initial));
          for (
            var frame = 0;
            frame < 50 && find.byKey(map).evaluate().isNotEmpty;
            frame++
          ) {
            await t.pump(const Duration(milliseconds: 80));
          }
          expect(find.byKey(map), findsNothing);
        }
        await ready(find.byKey(const Key('сцена-право')));
        expect(GamePreset.str('trailTask'), steps[3].taskId);
        expect(
          AuthoredTrailProgress.read(state, 'nzt48', kind.host).keys,
          steps.take(3).map((s) => s.taskId),
        );
        expect(
          state.get('psygames_visual_search_level_nzt48'),
          returning ? '12' : null,
        );
        expect(
          state.get('psygames_visual_search_stars_nzt48'),
          returning ? '{"11":3}' : null,
        );
        expect(
          state.get('psygames_find_differences_level_nzt48'),
          returning ? '7' : null,
        );
        nav.currentState!.pop();
        await t.pumpAndSettle();
        nav.currentState!.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openPinnedCard();
        expect(
          AuthoredTrailProgress.read(state, 'nzt48', kind.host).keys,
          steps.take(3).map((s) => s.taskId),
        );
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        final preview = t.widget<TrailStepPreviewCard>(
          find.byType(TrailStepPreviewCard),
        );
        expect(preview.preview.taskId, steps[3].taskId);
        expect(
          Uri.parse(preview.preview.route).path,
          '/games/find-differences',
        );
      },
    );
  }

  testWidgets(
    'three authored guest wins, defeat, exit and deterministic reopen',
    (tester) async {
      await L.load('ru');
      final steps = readTrail(File(trailAsset).readAsStringSync());
      useFakeGameClock(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() {
        LevelResult.effects = effects;
        GamePreset.clear();
      });
      const guest = 'visual_search';
      SharedPreferences.setMockInitialValues({
        'psygames_${guest}_level_nzt48': '12',
        'psygames_${guest}_stars_nzt48': '{"11":3}',
      });
      final state = await SharedState.open();
      final navigator = GlobalKey<NavigatorState>();
      final host = LevelLadder(
        gameId: 'test_search_trail',
        store: SharedLevelStore(state),
        failStreakThreshold: 999,
      );
      LevelLadder.newScreen();
      await host.load();
      TransitOutcome? result;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                key: const Key('open-test-step'),
                onPressed: () async {
                  do {
                    result = await playStep(
                      context,
                      state,
                      host,
                      steps[host.level - 1],
                    );
                  } while (context.mounted &&
                      result == TransitOutcome.passed &&
                      host.level <= 3);
                },
                child: const Text('Play'),
              ),
            ),
          ),
        ),
      );
      Future<void> launch() async {
        result = null;
        await tester.tap(find.byKey(const Key('open-test-step')));
        await tester.pumpAndSettle();
      }

      Future<void> finish() async {
        await tester.pump();
        await tester.pump(
          LevelTransition.closeDelay + const Duration(milliseconds: 100),
        );
        await tester.pumpAndSettle();
      }

      expect(host.level, 1);
      await launch();
      final frame = firstFrame(tester);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(result, TransitOutcome.left);
      expect(host.level, 1);

      await launch();
      expect(firstFrame(tester), frame);
      await lose(tester, steps.first);
      await finish();
      expect(result, TransitOutcome.failed);
      expect(host.level, 1);

      await launch();
      for (var step = 0; step < 3; step++) {
        expect(host.level, step + 1);
        await solve(tester, steps[step]);
        await finish();
        expect(result, TransitOutcome.passed);
        expect(host.level, step + 2);
      }
      expect((await host.stars()).keys, containsAll([1, 2, 3]));
      expect(state.get('psygames_${guest}_level_nzt48'), '12');
      expect(state.get('psygames_${guest}_stars_nzt48'), '{"11":3}');
    },
  );
}

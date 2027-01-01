import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/counting_hub/screen.dart';
import 'package:psygames_flutter/games/math_sprint/screen.dart';
import 'package:psygames_flutter/games/number_run/readout.dart';
import 'package:psygames_flutter/games/number_run/screen.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart'
    show HubCardTap, HubPlace, HubModeResume;
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/sudoku_hub.dart';

void main() {
  setUpAll(() => L.load('ru'));

  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_puzzles_mosaic_level_nzt48': '3',
      'psygames_puzzles_pattern_level_nzt48': '5',
      'psygames_puzzles_palisade_stars_nzt48': '{"1":3}',
      'psygames_math_sprint_level_nzt48': '4',
      'psygames_math_sprint_stars_nzt48': '{"1":3}',
    });
    state = await SharedState.open();
  });

  Future<Future<HubCardTap?> Function({String? resumeMode})> mount(
    WidgetTester t, {
    String? hubRoute,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    return ({String? resumeMode}) => nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(
        builder: (_) {
          final hub = hubRoute == null
              ? CountingHubScreen(state: state)
              : HybridApp.native[hubRoute]!(state);
          return resumeMode == null
              ? hub
              : HubModeResume(route: resumeMode, child: hub);
        },
      ),
    );
  }

  Future<void> load(WidgetTester t) async {
    await t.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 12));
        await t.pump(const Duration(milliseconds: 32));
        if (find.byKey(const Key('hub-search')).evaluate().isNotEmpty) break;
      }
    });
    await t.pumpAndSettle();
  }

  testWidgets('the three World modes open from the existing Mines family', (
    t,
  ) async {
    final launch = await mount(t);
    final before = state.snapshot();
    for (final route in [
      '/games/mine-field',
      '/games/linesweeper',
      '/games/linesweeper-pair',
    ]) {
      final chosen = launch();
      await load(t);
      final family = find.byKey(
        const Key('hub-card-/games/puzzles?mode=Mines'),
      );
      await t.ensureVisible(family);
      await t.pumpAndSettle();
      await t.tap(family.hitTestable());
      await t.pumpAndSettle();
      final settings = find.byKey(Key('hub-mode-settings-$route'));
      await t.ensureVisible(settings);
      await t.pumpAndSettle();
      expect(settings.hitTestable(), findsOneWidget);
      await t.tap(settings.hitTestable());
      await t.pumpAndSettle();
      final setup = await chosen;
      expect(setup?.route, route);
      expect(setup?.launchParams, isEmpty);
      expect(HybridApp.native[route], isNotNull);
    }
    expect(state.snapshot(), before);
  });

  testWidgets(
    'Counting trail has its own card; all twenty-four grouped modes launch',
    (t) async {
      final launch = await mount(t);
      final before = state.snapshot();
      expect(countingModeGroups, hasLength(4));
      expect(countingModeGroups.expand((g) => g.routes).toSet(), hasLength(24));
      for (final group in countingModeGroups) {
        for (final route in group.routes) {
          // Каждый круг — новый вход: после игры раздел встаёт на прежнее место, а там шапка уже выше экрана.
          HubPlace.forget();
          var chosen = launch();
          await load(t);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is InkWell &&
                  w.key is ValueKey<String> &&
                  (w.key as ValueKey<String>).value.startsWith('hub-card-'),
            ),
            findsNWidgets(
              const bool.fromEnvironment(
                    'PSYGAMES_HUB_TRAILS_PREVIEW',
                    defaultValue: true,
                  )
                  ? 12
                  : 11,
            ),
          );
          for (final other in [
            '/games/counter',
            '/games/number-run',
            '/games/mobile-balance',
            '/games/matchstick-math',
            '/games/number-triplets',
            '/games/math-slider',
            '/games/pattern',
            '/games/puzzles?mode=Mines',
            '/games/puzzles?mode=Guess',
          ]) {
            expect(find.byKey(Key('hub-card-$other')), findsOneWidget);
          }
          for (final nested in [
            '/games/quick-count',
            '/games/math-sprint',
            '/games/long-division',
            '/games/dice-poker',
            '/games/poker-divider',
            '/games/invisible-mathrax',
            '/games/balanced-parity',
            '/games/number-pyramid',
            '/games/suguru-dice',
            '/games/matchstick-math?mode=roman',
            '/games/puzzles?mode=Mosaic',
            '/games/puzzles?mode=Rectangles',
            '/games/puzzles?mode=Range',
            '/games/puzzles?mode=Light%20Up',
            '/games/puzzles?mode=Tents',
            '/games/puzzles?mode=Magnets',
            '/games/puzzles?mode=Pattern',
            '/games/puzzles?mode=Palisade',
          ]) {
            expect(find.byKey(Key('hub-card-$nested')), findsNothing);
          }
          for (final title in ['Estimate', 'Placement']) {
            expect(
              find.byKey(Key('hub-section-countingBlock$title')),
              findsNothing,
            );
          }
          final groupCard = find.byKey(Key('hub-card-${group.routes.first}'));
          await t.ensureVisible(groupCard);
          await t.pumpAndSettle();
          await t.tap(groupCard);
          await t.pumpAndSettle();
          final mode = find.byKey(Key('hub-mode-$route'));
          expect(mode, findsOneWidget, reason: route);
          if (route == numberRunFreeRoute) {
            expect(t.widget<ListTile>(mode).subtitle, isNull);
          }
          final settings = find.byKey(Key('hub-mode-settings-$route'));
          await t.ensureVisible(settings);
          await t.pumpAndSettle();
          expect(settings.hitTestable(), findsOneWidget, reason: route);
          await t.tap(settings.hitTestable());
          await t.pumpAndSettle();
          if (group.nativeHomes) {
            final setup = await chosen;
            expect(setup?.route, route);
            expect(setup?.launchParams, isEmpty);
            expect(setup?.resumeMode, group.routes.first);
            chosen = launch();
            await load(t);
            await t.ensureVisible(groupCard);
            await t.tap(groupCard);
            await t.pumpAndSettle();
          } else {
            expect(
              find.byKey(const Key('hub-mode-home-preview')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('hub-mode-home-start')),
              findsOneWidget,
            );
            await t.pageBack();
            await t.pumpAndSettle();
          }
          await t.ensureVisible(mode);
          await t.pumpAndSettle();
          expect(mode.hitTestable(), findsOneWidget, reason: route);
          await t.tap(mode.hitTestable());
          await t.pumpAndSettle();
          await t.tap(find.byKey(const Key('hub-mode-play')));
          await t.pumpAndSettle();
          final value = await chosen;
          expect(value?.route, route);
          expect(value?.groupedMode, isTrue);
          expect(value?.launchParams['auto'], '1');
        }
      }
      expect(
        state.snapshot(),
        before,
        reason: 'the grouping must not rewrite levels or stars',
      );
    },
  );

  testWidgets(
    'settings opens its own row; Back preserves the checked mode; Start uses duration and replay',
    (t) async {
      addTearDown(GamePreset.clear);
      final launch = await mount(t);
      const slide = '/games/math-slider';
      const sprint = '/games/math-sprint';
      final family = find.byKey(const Key('hub-card-$slide'));
      final options = find.byKey(const Key('hub-mode-$slide'));
      final gear = find.byKey(const Key('hub-mode-settings-$sprint'));
      final start = find.byKey(const Key('начать'));
      final preview = find.byType(GameSetupPreview);
      final trail = find.byType(LevelSetupTrail);
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      Future<void> openSprint({String? resumeMode}) async {
        HubCardTap? chosen;
        unawaited(
          launch(resumeMode: resumeMode).then((value) => chosen = value),
        );
        await load(t);
        if (resumeMode == null) {
          await t.ensureVisible(family);
          await t.tap(family);
          await t.pumpAndSettle();
        }
        expect(t.widget<ListTile>(options).selected, isTrue);
        expect(gear.hitTestable(), findsOneWidget);
        await t.tap(gear.hitTestable());
        await t.pumpAndSettle();
        await t.runAsync(() async {
          for (var i = 0; i < 20 && chosen == null; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await t.pump(const Duration(milliseconds: 20));
          }
        });
        expect(
          chosen,
          isNotNull,
          reason: 'gear returns the selected native setup',
        );
        final result = chosen!;
        expect(result.route, sprint);
        expect(result.launchParams, isEmpty);
        expect(result.resumeMode, slide);
        LevelLadder.newScreen();
        GamePreset.set({'hubModePicked': '1'});
        nav.push<void>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native[result.route]!(state),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(MathSprintScreen), findsOneWidget);
        expect(t.widget<GameSetupPreview>(preview).art, isNull);
        expect(find.byKey(const Key('sprint-preview-4')), findsOneWidget);
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('задача')),
          ),
          findsOneWidget,
          reason: 'the pregame example is visible only in the passive preview',
        );
        expect(find.byKey(const Key('клавиатура')), findsNothing);
      }

      await openSprint();
      final duration = find.byKey(const Key('hub-mode-duration-30'));
      expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
      expect(t.getBottomLeft(trail).dy, lessThan(t.getTopLeft(duration).dy));
      expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).stars, {
        1: 3,
      });
      await t.ensureVisible(duration);
      await t.tap(duration);
      nav.pop();
      await t.pumpAndSettle();
      expect(state.get('psygames_math_sprint_duration_nzt48'), isNull);
      await openSprint(resumeMode: slide);
      await t.ensureVisible(find.byKey(const Key('hub-mode-duration-90')));
      await t.tap(find.byKey(const Key('hub-mode-duration-90')));
      expect(state.get('psygames_math_sprint_duration_nzt48'), isNull);
      await t.tap(
        find.descendant(
          of: find.byKey(const Key('setup-level-trail')),
          matching: find.text('2'),
        ),
      );
      await t.pump();
      expect(find.byKey(const Key('sprint-preview-2')), findsOneWidget);
      await t.tap(start);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('задача')), findsOneWidget);
      expect(find.byKey(const Key('клавиатура')), findsOneWidget);
      expect(find.text('90 ${L.t('secShort')}'), findsOneWidget);
      expect(LevelLadder.current!.level, 2);
      expect(state.get('psygames_math_sprint_level_nzt48'), '4');
      expect(state.get('psygames_math_sprint_stars_nzt48'), '{"1":3}');
      expect(state.get('psygames_math_sprint_duration_nzt48'), '90');
      nav.pop();
      await t.pumpAndSettle();
      GamePreset.clear();

      HubCardTap? quick;
      unawaited(launch().then((value) => quick = value));
      await load(t);
      await t.ensureVisible(family);
      await t.tap(family);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('hub-mode-$sprint')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('hub-mode-play')));
      await t.pumpAndSettle();
      expect(quick?.launchParams, {'auto': '1', 'duration': '90'});
    },
  );

  testWidgets('hub choice starts Number Run with the selected course', (
    t,
  ) async {
    addTearDown(GamePreset.clear);
    for (final (route, isFree) in [
      ('/games/number-run', false),
      (numberRunFreeRoute, true),
    ]) {
      GamePreset.set({
        ...HybridApp.queryOf(route),
        'hubModePicked': '1',
        'auto': '1',
      });
      final screen = HybridApp.native[HybridApp.routeOf(route)]!(state);
      expect(screen, isA<NumberRunScreen>());
      await t.pumpWidget(MaterialApp(home: screen));
      await t.pump(const Duration(milliseconds: 30));
      expect(find.byKey(const Key('nr-start')), findsNothing);
      final readout = t.widget<NumberRunReadoutPanel>(
        find.byKey(const Key('nr-sign')),
      );
      expect(readout.value.level, startsWith(L.t(isFree ? 'round' : 'level')));
      await t.pumpWidget(const SizedBox());
      await t.pump();
    }
  });

  testWidgets('Number Run gear opens that mode without dealing the road', (
    t,
  ) async {
    addTearDown(GamePreset.clear);
    for (final (route, ranked) in [
      ('/games/number-run', true),
      (numberRunFreeRoute, false),
    ]) {
      GamePreset.set({...HybridApp.queryOf(route), 'hubModePicked': '1'});
      final screen = HybridApp.native[HybridApp.routeOf(route)]!(state);
      final before = state.snapshot();
      await t.pumpWidget(MaterialApp(home: screen));
      await t.pumpAndSettle();
      expect(find.byType(GameSetupPreview), findsOneWidget);
      expect(
        find.byType(LevelSetupTrail),
        ranked ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(const Key('nr-mode')), findsNothing);
      expect(find.byKey(const Key('nr-start')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('nr-road')), findsNothing);
      expect(state.snapshot(), before);
      await t.tap(find.byKey(const Key('nr-start')));
      await t.pump(const Duration(milliseconds: 30));
      expect(find.byKey(const Key('nr-road')), findsOneWidget);
      final sign = t.widget<NumberRunReadoutPanel>(
        find.byKey(const Key('nr-sign')),
      );
      expect(sign.value.level, startsWith(L.t(ranked ? 'level' : 'round')));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'standalone counting cards hand off to their own non-started game homes',
    (t) async {
      final launch = await mount(t);
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      for (final (route, startKey) in [('/games/pattern', 'game-start')]) {
        HubCardTap? choice;
        unawaited(launch().then((value) => choice = value));
        await load(t);
        final card = find.byKey(Key('hub-card-$route'));
        await t.ensureVisible(card);
        await t.pumpAndSettle();
        expect(card.hitTestable(), findsOneWidget);
        await t.tap(card.hitTestable());
        await t.pumpAndSettle();
        // У игры есть второй режим, поэтому карточка сначала спрашивает, во что играть.
        expect(find.byKey(Key('hub-mode-$route')), findsOneWidget);
        await t.tap(find.byKey(Key('hub-mode-settings-$route')).hitTestable());
        await t.pumpAndSettle();
        await t.runAsync(() async {
          for (var i = 0; i < 20 && choice == null; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await t.pump(const Duration(milliseconds: 16));
          }
        });
        expect(choice?.route, route);
        expect(choice?.launchParams, isEmpty);
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => HybridApp.native[HybridApp.routeOf(route)]!(state),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(GameSetupPreview), findsOneWidget);
        expect(find.byType(LevelSetupTrail), findsOneWidget);
        expect(find.byKey(Key(startKey)).hitTestable(), findsOneWidget);
        expect(find.byKey(const Key('ряд')), findsNothing);
        expect(find.byKey(const Key('точка0')), findsNothing);
        nav.pop();
        await t.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'workout and quick starts bypass both standalone counting homes',
    (t) async {
      addTearDown(GamePreset.clear);
      for (final params in [
        {'wu': '1', 'trials': '5'},
        {'auto': '1'},
      ]) {
        for (final (route, board) in [
          ('/games/pattern', 'ряд'),
          ('/games/quick-count', 'точка0'),
        ]) {
          GamePreset.set(params);
          await t.pumpWidget(
            MaterialApp(
              home: HybridApp.native[HybridApp.routeOf(route)]!(state),
            ),
          );
          await t.pump();
          await t.pump();
          expect(find.byType(GameSetupPreview), findsNothing);
          expect(find.byKey(Key(board)), findsOneWidget);
          await t.pumpWidget(const SizedBox());
        }
      }
    },
  );

  testWidgets(
    'Sudoku launches the eight old game routes and retains progress with a legacy playlist',
    (t) async {
      const sudoku = '/games/sudoku-hub';
      final modes = [
        'Tents',
        'Rectangles',
        'Palisade',
        'Mosaic',
        'Pattern',
        'Range',
        'Light Up',
        'Magnets',
      ];
      final routes = modes
          .map((mode) => '/games/puzzles?mode=${Uri.encodeComponent(mode)}')
          .toList();
      await state.set(
        'psygames_playlists_override',
        jsonEncode({
          'хабы': {
            '/games/counting-hub': routes,
            sudoku: ['/games/sudoku'],
          },
        }),
      );

      final openCounting = await mount(t);
      unawaited(openCounting());
      await load(t);
      for (final route in routes) {
        expect(find.byKey(Key('hub-card-$route')), findsNothing);
      }
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pumpAndSettle();

      final openSudoku = await mount(t, hubRoute: sudoku);
      for (final (i, route) in routes.indexed) {
        final picked = openSudoku();
        await load(t);
        final card = find.byKey(Key('hub-card-${sudokuHubCard(route)}'));
        expect(card, findsOneWidget, reason: route);
        await t.ensureVisible(card);
        await t.pumpAndSettle();
        await t.tap(card);
        await t.pumpAndSettle();
        final own = find.byKey(Key('hub-mode-$route'));
        await showHubMode(t, route);
        await t.ensureVisible(own);
        await t.pumpAndSettle();
        await t.tap(own);
        await t.pumpAndSettle();
        if (modes[i] == 'Mosaic') {
          expect(
            find.descendant(of: own, matching: find.text('ур. 3')),
            findsOneWidget,
          );
        }
        if (modes[i] == 'Pattern') {
          // Group tiles show the number of modes. The selected mode, not the
          // group tile, displays its level on the current unified map.
          final map = (await t.runAsync(() => loadPuzzleOneMap('Pattern')))!;
          final displayedLevel = map.isEmpty
              ? 5
              : PuzzleMapStore(
                  state,
                  PuzzleModes.all['Pattern']!,
                  map,
                ).positionOf(size: false, level: 5);
          final mode = find.byKey(Key('hub-mode-$route'));
          expect(
            find.descendant(
              of: mode,
              matching: find.text('ур. $displayedLevel'),
            ),
            findsOneWidget,
          );
        }
        final groupedStart = find.byKey(const Key('hub-mode-play'));
        await t.tap(
          groupedStart.evaluate().isNotEmpty
              ? groupedStart
              : find.byKey(const Key('hub-mode-home-start')),
        );
        await t.pumpAndSettle();
        expect((await picked)?.route, route);
        final direct =
            HybridApp.native[HybridApp.routeOf(route)]!(state) as PuzzlesScreen;
        expect(direct.mode, modes[i]);
      }
      expect(state.get('psygames_puzzles_mosaic_level_nzt48'), '3');
      expect(state.get('psygames_puzzles_pattern_level_nzt48'), '5');
      expect(state.get('psygames_puzzles_palisade_stars_nzt48'), '{"1":3}');
    },
  );
}

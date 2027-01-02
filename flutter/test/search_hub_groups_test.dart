import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/monster_traits/missing_screen.dart';
import 'package:psygames_flutter/games/monster_traits/screen.dart';
import 'package:psygames_flutter/games/proofreading/screen.dart';
import 'package:psygames_flutter/games/schulte/series_screen.dart';
import 'package:psygames_flutter/games/search_hub/families.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

void main() {
  tearDown(GamePreset.clear);
  const hub = '/games/search-hub';
  final modes = searchModeGroups
      .singleWhere((group) => group.routes.first == '/games/monster-traits')
      .routes;
  late Set<String> originalRoutes;
  setUpAll(() async {
    await L.load('ru');
    final data = await rootBundle.load('assets/hubs.json');
    final json = jsonDecode(
      utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      ),
    ) as Map;
    originalRoutes = {
      for (final c in json['hubs'][hub] as List) c['route'] as String,
      for (final profile in (json['layouts'] as Map).values)
        ...(profile[hub] as List? ?? const []).cast<String>(),
    };
    // «Трекер» 02.01.2027 переехал в «Объём памяти».
    expect(originalRoutes, hasLength(16));
    expect(originalRoutes, contains('/games/logical-fleet'));
  });

  Future<SharedState> makeState(String profile) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'psygames_monster_traits_level_$profile': '3',
      'psygames_monster_traits_missing_level_$profile': '7',
    });
    return SharedState.open();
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

  testWidgets(
    'шесть карточек держат все прежние входы раздела, монстры — внутри «Найди на поле»',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );
      for (final profile in ['nzt48', 'kids']) {
        final state = await makeState(profile);
        final before = state.snapshot();
        for (final route in modes) {
          // Каждый круг — новый вход в раздел, а не возврат из игры на прежнее место.
          HubPlace.forget();
          final result = nav.currentState!.push<HubCardTap>(
            MaterialPageRoute(builder: (_) => SearchHubScreen(state: state)),
          );
          await load(t);
          final cardRoutes = [
            for (final w in t.allWidgets)
              if (w is InkWell &&
                  w.key is ValueKey<String> &&
                  (w.key as ValueKey<String>).value.startsWith('hub-card-'))
                (w.key as ValueKey<String>).value.substring('hub-card-'.length),
          ];
          expect(
            cardRoutes,
            unorderedEquals({
              for (final family in searchFamilies) family.routes.first,
              if (const bool.fromEnvironment(
                'PSYGAMES_HUB_TRAILS_PREVIEW',
                defaultValue: true,
              ))
                '/games/search-trail',
              '/games/search-hub-3d',
            }),
            reason: profile,
          );
          final search = find.byKey(const Key('hub-search'));
          if (route == modes.last) {
            await t.enterText(search, L.t('monsterMissing'));
            await t.pumpAndSettle();
          }
          expect(
            searchFamilies.expand((family) => family.routes),
            containsAll(originalRoutes),
          );
          final group = hubCard(modes.first);
          await t.ensureVisible(group);
          await t.pumpAndSettle();
          await t.tap(group);
          await t.pumpAndSettle();
          if (route == modes.first) {
            final option = find.byKey(Key('hub-mode-$route'));
            await t.ensureVisible(option);
            await t.pumpAndSettle();
            await t.tap(option);
            await t.pumpAndSettle();
          }
          for (final (i, mode) in modes.indexed) {
            final option = find.byKey(Key('hub-mode-$mode'));
            expect(
              t.widget<ListTile>(option).selected,
              route == mode,
              reason: '$profile $mode',
            );
            expect(
              find.descendant(
                of: option,
                matching: find.text(i == 0 ? 'ур. 3' : 'ур. 7'),
              ),
              findsOneWidget,
            );
          }
          final settings = profile == 'nzt48';
          final go = find.byKey(
            settings
                ? Key('hub-mode-settings-$route')
                : const Key('hub-mode-play'),
          );
          await t.ensureVisible(go);
          await t.pumpAndSettle();
          await t.tap(go);
          await t.pumpAndSettle();
          final launched = (await result)!;
          expect(launched.route, route);
          expect(launched.groupedMode, isTrue);
          expect(launched.resumeMode, route);
          expect(launched.launchParams, settings ? isEmpty : {'auto': '1'});
          GamePreset.set(launched.launchParams);
          nav.currentState!.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await t.pump();
          await t.pump(const Duration(milliseconds: 350));
          final play = find.byKey(const Key('game-start')).hitTestable();
          final check = find.byKey(
            Key(route == modes.first ? 'mt-hud-marked' : 'mm-hand'),
          );
          if (settings) {
            final level = route == modes.first ? 3 : 7;
            final trail = t.widget<LevelSetupTrail>(
              find.byType(LevelSetupTrail),
            );
            expect(trail.current, level);
            expect(
              find.byKey(
                Key('${route == modes.first ? 'mt' : 'mm'}-preview-$level'),
              ),
              findsOneWidget,
            );
            expect(check, findsNothing);
            await t.tap(play);
            await t.pump();
          } else {
            expect(play, findsNothing);
          }
          expect(check, findsOneWidget);
          nav.currentState!.pop();
          await t.pumpAndSettle();
          GamePreset.clear();
        }
        expect(
          state.snapshot(),
          before,
          reason: 'levels, stars and saves are not rewritten by the hub',
        );
      }
    },
  );

  testWidgets('fleet signal modes open through the existing family card', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final state = await makeState('nzt48');
    final before = state.snapshot();
    for (final mode in [
      'lighthouse',
      'minesweeper',
      'garland',
      'shapes',
      'retrograde',
      'quad',
      'fish-ships',
    ]) {
      final launch = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(builder: (_) => SearchHubScreen(state: state)),
      );
      await load(t);
      final group = hubCard('/games/logical-fleet');
      await t.enterText(
        find.byKey(const Key('hub-search')),
        L.t('logicalFleet'),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(group);
      await t.pumpAndSettle();
      await t.tap(group.hitTestable());
      await t.pumpAndSettle();
      final route = mode == 'fish-ships'
          ? '/games/fish-ships'
          : '/games/logical-fleet?mode=$mode';
      final settings = find.byKey(Key('hub-mode-settings-$route'));
      await t.ensureVisible(settings);
      await t.pumpAndSettle();
      expect(settings.hitTestable(), findsOneWidget);
      await t.tap(settings.hitTestable());
      await t.pumpAndSettle();
      final chosen = await launch;
      expect(chosen?.route, route);
      expect(chosen?.launchParams, isEmpty);
    }
    expect(state.snapshot(), before);
  });

  testWidgets('the four new modes launch from the visual search family', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final state = await makeState('nzt48');
    for (final route in [
      '/games/rectangle-count',
      '/games/open-pairs',
      '/games/pointing-crowd',
      '/games/pyramid-climbers',
    ]) {
      final launch = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(builder: (_) => SearchHubScreen(state: state)),
      );
      await load(t);
      await t.enterText(
        find.byKey(const Key('hub-search')),
        L.t('visualSearch'),
      );
      await t.pumpAndSettle();
      await t.tap(hubCard('/games/visual-search').hitTestable());
      await t.pumpAndSettle();
      final settings = find.byKey(Key('hub-mode-settings-$route'));
      await t.ensureVisible(settings);
      await t.pumpAndSettle();
      await t.tap(settings);
      await t.pumpAndSettle();
      expect((await launch)?.route, route);
    }
  });

  testWidgets('World domino modes join the existing Dominosa family', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    final state = await makeState('nzt48');
    final launch = nav.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => SearchHubScreen(state: state)),
    );
    await load(t);
    const base = '/games/puzzles?mode=Dominosa';
    final card = find.byKey(const Key('hub-card-$base'));
    await t.ensureVisible(card);
    await t.pumpAndSettle();
    await t.tap(card.hitTestable());
    await t.pumpAndSettle();
    for (final mode in [
      base,
      '$base&variant=domino-sums',
      '/games/domino-hitori',
      '/games/domino-square',
      '/games/domino-construction',
    ]) {
      expect(find.byKey(Key('hub-mode-$mode')), findsOneWidget);
    }
    final settings = find.byKey(
      const Key('hub-mode-settings-/games/domino-construction'),
    );
    await t.ensureVisible(settings);
    await t.pumpAndSettle();
    expect(settings.hitTestable(), findsOneWidget);
    await t.tap(settings.hitTestable());
    await t.pumpAndSettle();
    expect((await launch)?.route, '/games/domino-construction');
  });

  test(
    'original native routes and workout parameters do not depend on the picker',
    () async {
      final state = await makeState('nzt48');
      for (final route in originalRoutes) {
        final base = Uri.parse(route);
        final url = base
            .replace(
              queryParameters: {
                ...base.queryParameters,
                'wu': '1',
                'trials': '2',
              },
            )
            .toString();
        final dispatch = HybridApp.routeOf(url);
        expect(dispatch, HybridApp.routeOf(route), reason: route);
        expect(HybridApp.native[dispatch], isNotNull, reason: route);
        final params = HybridApp.queryOf(url);
        expect(params, containsPair('trials', '2'));
        expect(params, isNot(contains('hubModePicked')));
        if (base.queryParameters.containsKey('mode')) {
          expect(params['mode'], base.queryParameters['mode'], reason: route);
        }
      }
      expect(
        HybridApp.native[HybridApp.routeOf('${modes.first}?wu=1')]!(state),
        isA<MonsterTraitsScreen>(),
      );
      expect(
        HybridApp.native[HybridApp.routeOf('${modes.last}&wu=1')]!(state),
        isA<MonsterMissingScreen>(),
      );
      expect(
        HybridApp.native[HybridApp.routeOf('/games/schulte?series=1&wu=1')]!(
          state,
        ),
        isA<SchulteSeriesScreen>(),
      );
      const proof = '/games/proofreading?taskMode=fillwords&series=1&wu=1';
      expect(
        HybridApp.native[HybridApp.routeOf(proof)]!(state),
        isA<ProofreadingScreen>(),
      );
      expect(HybridApp.queryOf(proof), containsPair('taskMode', 'fillwords'));
      expect(HybridApp.queryOf(proof), containsPair('series', '1'));
    },
  );

  testWidgets(
    'charge launch opens each original game without the gear or a start screen',
    (t) async {
      final state = await makeState('kids');
      final routes = [
        (modes.first, 'mt-card-0'),
        (modes.last, 'mm-hand'),
        ('/games/search-runner', 'runner-road'),
      ];
      for (final (base, fieldKey) in routes) {
        final uri = Uri.parse(base);
        final route = uri
            .replace(queryParameters: {...uri.queryParameters, 'wu': '1'})
            .toString();
        GamePreset.set(HybridApp.queryOf(route));
        final native = HybridApp.native[HybridApp.routeOf(route)]!;
        await t.pumpWidget(MaterialApp(home: native(state)));
        await t.pump();
        await t.pump();
        expect(
          find.byKey(const Key('game-start')),
          findsNothing,
          reason: route,
        );
        expect(
          find.byKey(const Key('runner-start')),
          findsNothing,
          reason: route,
        );
        expect(find.byKey(Key(fieldKey)), findsOneWidget, reason: route);
        await t.pumpWidget(const SizedBox());
      }
    },
  );
}

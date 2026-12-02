import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/monster_traits/missing_screen.dart';
import 'package:psygames_flutter/games/monster_traits/screen.dart';
import 'package:psygames_flutter/games/proofreading/screen.dart';
import 'package:psygames_flutter/games/schulte/series_screen.dart';
import 'package:psygames_flutter/games/search_hub/groups.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const hub = '/games/search-hub';
  final modes = searchModeGroups.single.routes;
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
    expect(originalRoutes, hasLength(16));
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
    'all 16 entries remain reachable: 14 solo cards and two Monster choices',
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
            unorderedEquals(originalRoutes.difference({modes.last})),
            reason: profile,
          );
          expect(cardRoutes, hasLength(15));
          final search = find.byKey(const Key('hub-search'));
          if (route == modes.last) {
            await t.enterText(search, L.t('monsterMissing'));
            await t.pumpAndSettle();
          }
          final group = find.byKey(Key('hub-card-${modes.first}'));
          await t.ensureVisible(group);
          await t.pumpAndSettle();
          await t.tap(group);
          await t.pumpAndSettle();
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
          await t.tap(find.byKey(Key('hub-mode-settings-$route')));
          await t.pumpAndSettle();
          expect(
            find.byKey(const Key('hub-mode-home-preview')),
            findsOneWidget,
          );
          final trail = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
          expect(trail.current, route == modes.first ? 3 : 7);
          if (profile == 'nzt48') {
            await t.tap(find.byKey(const Key('hub-mode-home-start')));
          } else {
            await t.pageBack();
            await t.pumpAndSettle();
            await t.tap(find.byKey(const Key('hub-mode-play')));
          }
          await t.pumpAndSettle();
          final launched = await result;
          expect(launched?.route, route);
          expect(launched?.groupedMode, isTrue);
          expect(launched?.launchParams, {'auto': '1'});
        }
        expect(
          state.snapshot(),
          before,
          reason: 'levels, stars and saves are not rewritten by the hub',
        );
      }
    },
  );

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
}

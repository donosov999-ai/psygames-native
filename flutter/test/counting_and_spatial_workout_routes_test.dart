import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/number_bonds/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/sum_mixed/route.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);

  // Workout launch spec: keep the canonical game route and its existing
  // selectors. Hub mode pickers must not participate in this lookup.
  Uri workoutUrl(String route, {String trials = '2'}) {
    final game = Uri.parse(route);
    return game.replace(
      queryParameters: {...game.queryParameters, 'wu': '1', 'trials': trials},
    );
  }

  test(
    'grouped game routes preserve mode selectors during a workout',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      for (final route in [
        for (final group in spatialModeGroups) ...group.routes,
        for (final group in countingModeGroups) ...group.routes,
        '/games/counter',
        '/games/number-bonds',
        sumMixedRoute,
        '/games/puzzles?mode=Tents',
        '/games/puzzles?mode=Light%20Up',
        '/games/math-sprint',
        '/games/quick-count',
      ]) {
        final url = workoutUrl(route);
        final target = HybridApp.routeOf(url.toString());
        expect(target, isNotNull, reason: route);
        expect(target, HybridApp.routeOf(route));
        final params = HybridApp.queryOf(url.toString());
        expect(params['mode'], Uri.parse(route).queryParameters['mode']);
        expect(params['trials'], '2');
        expect(params, isNot(contains('hubModePicked')));
        final widget = HybridApp.native[target]!(state);
        if (Uri.parse(route).path == '/games/puzzles') {
          expect((widget as PuzzlesScreen).mode, params['mode']);
        }
      }
    },
  );

  testWidgets(
    'composition opens directly and uses workout trials without a hub card',
    (t) async {
      const levelKey = 'psygames_number_bonds_level_nzt48';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        levelKey: '1',
        'psygames_number_bonds_stars_nzt48': '{"1":2}',
      });
      final state = await SharedState.open();
      await state.set(
        HubScreen.visibleKey,
        jsonEncode({
          'profile': 'nzt48',
          'hubs': {
            '/games/counting-hub': ['/games/counter'],
          },
          'suites': {
            'suite_sum': ['/games/counter'],
          },
        }),
      );
      final url = workoutUrl('/games/number-bonds');
      final target = HybridApp.routeOf(url.toString());
      GamePreset.set(HybridApp.queryOf(url.toString()));
      await t.pumpWidget(MaterialApp(home: HybridApp.native[target]!(state)));
      await t.pump();
      expect(find.byType(BondsField), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.byKey(const Key('suite-mode-action')), findsNothing);
      expect(state.get(levelKey), '1');
      expect(state.get('psygames_number_bonds_stars_nzt48'), '{"1":2}');
      await t.pumpWidget(const SizedBox());
    },
  );
}

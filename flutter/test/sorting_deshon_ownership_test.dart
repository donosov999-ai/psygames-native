import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sorting_hub/course_groups.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _duplicate = '/games/pentomino?mode=pentominous-deshon';

void main() {
  test('WW-210 has no duplicate mode, route or trail step in Sorting', () {
    final pentomino = sortingCourseGroups.singleWhere(
      (group) => group.titleKey == 'pentomino',
    );
    final playlist = jsonDecode(
      File('assets/hub_playlists.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final games = playlist['games'] as Map<String, dynamic>;
    expect(pentomino.routes, isNot(contains(_duplicate)));
    expect(
      placementVariantCards.map((card) => card.route),
      isNot(contains(_duplicate)),
    );
    expect(HybridApp.native.keys, isNot(contains(_duplicate)));
    expect(HybridApp.routeOf('$_duplicate&auto=1'), isNot(_duplicate));
    expect(games.keys, isNot(contains(_duplicate)));

    const neighbors = [
      '/games/pentomino',
      '/games/pentomino?mode=pento-paint',
      '/games/pentomino?mode=pentominous-venus',
    ];
    for (final route in neighbors) {
      expect(pentomino.routes, contains(route));
      expect(HybridApp.native.keys, contains(route));
      expect(games.keys, contains(route));
    }
  });

  testWidgets('the Sorting mode picker does not offer the duplicate', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: SortingHubScreen(state: state)));
    final group = t
        .widget<HubScreen>(find.byType(HubScreen))
        .modeGroups
        .singleWhere((group) => group.titleKey == 'pentomino');
    expect(group.routes, isNot(contains(_duplicate)));
    expect(group.setupLevelLimits.keys, isNot(contains(_duplicate)));
    expect(group.extras.map((card) => card.route), isNot(contains(_duplicate)));
    expect(group.routes, contains('/games/pentomino?mode=pentominous-venus'));
    await t.pumpWidget(const SizedBox.shrink());
  });
}

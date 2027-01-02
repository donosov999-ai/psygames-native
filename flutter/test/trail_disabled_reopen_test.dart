import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final search = SchulteTrailTable.all;
  final cases = [
    (
      'authored',
      HubTrailKind.search.host,
      '/games/search-trail',
      '/games/schulte',
      ['visual-search/intro-one', search.first.id, search[1].id],
      false,
    ),
    (
      'spatial',
      spatialTrailSettingsHost,
      '/games/spatial-trail',
      '/games/mental-rotation',
      [
        'dots-connect/flutter-pilot:1',
        'mental-rotation/rotation-00',
        'mental-rotation/rotation-01',
      ],
      false,
    ),
    (
      'span',
      'span_grid_trail',
      '/games/span-trail',
      '/games/n-back',
      ['matrix/static/1', 'matrix/static/2', 'n-back/main/1'],
      true,
    ),
    (
      'attention',
      'attention_trail',
      '/games/attention-trail',
      '/games/stroop',
      [
        '/games/roll-and-bank|regular|1',
        '/games/roll-and-bank|regular|2',
        '/games/stroop|regular|1',
      ],
      true,
    ),
  ];

  for (final (kind, host, route, enabled, old, positional) in cases) {
    testWidgets(
      '$kind reopens a 2.75.19 schedule with a disabled skipped slot',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        await L.load('ru');
        var state = await SharedState.open();
        final profile = state.activeProfile;
        final initial = TrailProfileScheduleStore(state, hub: host);
        await initial.save(
          profile,
          TrailProfileScheduleState(
            selectedGames: [enabled],
            protectedPrefix: old,
          ),
        );
        if (positional) {
          final levels = SharedLevelStore(state, profile: profile);
          await levels.writeInt('$host.level', 3);
          await levels.writeInt('$host.best', 3);
          await levels.writeStars(host, {2: 3});
        } else if (kind == 'spatial') {
          await state.set(
            SpatialTrailProgress.key(profile),
            jsonEncode({
              'current': old[2],
              'stars': {old[1]: 3},
            }),
          );
        } else {
          await state.set(
            AuthoredTrailProgress.key(profile, host),
            jsonEncode({old[1]: 3}),
          );
        }

        // Open a new SharedState and the production host, not the controller in isolation.
        state = await SharedState.open();
        final view = kind == 'authored'
            ? HubTrailKind.search.screen(state)
            : HybridApp.native[route]!(state);
        await t.pumpWidget(MaterialApp(home: view));
        final setup = find.byType(HubTrailSetup);
        await t.runAsync(() async {
          for (var i = 0; i < 100 && setup.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await t.pump(const Duration(milliseconds: 30));
          }
        });
        await t.pumpAndSettle();
        final map = t.widget<HubTrailSetup>(setup);
        final saved = TrailProfileScheduleStore(
          state,
          hub: host,
        ).read(profile)!;
        // Прежние тропы считали такую ступень пройденной: она закрыта без звезды, и номер уровня
        // у человека не меняется. Общая тропа её не засчитывала — выключенная игра уходит.
        final numbered = kind != 'authored';
        expect(saved.protectedPrefix, numbered ? old : old.skip(1));
        expect(map.stars, {numbered ? 2 : 1: 3});
        expect(map.current, numbered ? 3 : 2);
        expect(map.previewAt!(map.current!)!.taskId, old[2]);
        expect(t.takeException(), isNull);
      },
    );
  }
}

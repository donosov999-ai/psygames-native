import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart'
    show attentionHubModeSuites;
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/span_hub/trail_credit.dart' show spanCreditHub;
import 'package:psygames_flutter/games/span_hub/trail_screen.dart' show spanTrailGroups;
import 'package:psygames_flutter/games/spatial_hub/groups.dart'
    show spatialModeGroups;
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart' show spatialTrailSettingsHost;
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/default_settings.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Зарядка собирается в веб-половине и не должна подставлять игру, которую
/// игрок выключил в тропе. Какой выключатель отвечает за адрес, знает только
/// Flutter: таблица `workoutTrailOwners.json` пишется отсюда и здесь же сверяется.
/// Обновить: `WRITE_WORKOUT_TRAIL_OWNERS=1 flutter test test/workout_trail_owners_test.dart`.
void main() {
  testWidgets('таблица выключателей тропы для зарядки свежая', (tester) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final owners = <String, List<String>>{};
      void add(String host, HubTrailRoster roster) {
        for (final route in roster.routes) {
          owners.putIfAbsent(route, () => [host, roster.gameOf(route)!]);
        }
      }

      const sudoku = '/games/sudoku';
      final sudokuRoster = await HubTrailRoster.forHub(
        state: state,
        hubRoute: '/games/sudoku-hub',
        trailRoute: '',
      );
      final aliases = TrailDefaultSettings.of(sudoku).modeOwners;
      for (final route in sudokuRoster.routes) {
        owners[route] = [sudoku, aliases[route] ?? route];
      }
      // Обычный адрес классики в тропе «Судоку» — отдельная карточка.
      owners[sudoku] = [sudoku, '/games/sudoku-classic'];
      // The tracker can play in Search as well, but it belongs to Memory.
      // Preserve the settings chosen on its primary trail for workouts.
      add(
        spanCreditHub,
        await HubTrailRoster.forHub(
          state: state,
          hubRoute: '/games/span',
          trailRoute: '',
          suiteIds: {'suite_positions'},
          displayGroups: spanTrailGroups(),
        ),
      );
      for (final kind in HubTrailKind.values) {
        final trail = kind.build(state);
        final composition = trail.composition;
        // «Тропа пазлов» — вторая в разделе: зарядка засчитывает свои игры прежним тропам.
        if (kind == HubTrailKind.unified ||
            kind == HubTrailKind.puzzles ||
            composition == null) {
          continue;
        }
        add(
          trail.host,
          await HubTrailRoster.forHub(
            state: state,
            hubRoute: composition.hubRoute,
            trailRoute: composition.trailRoute,
            additional: composition.additionalCards,
            only: composition.only,
            suiteIds: composition.suiteIds,
            modeGroups: composition.modeGroups,
            displayGroups: composition.displayGroups,
          ),
        );
      }
      for (final (hub, host, suites, groups) in [
        ('/games/spatial-hub', spatialTrailSettingsHost, <String>{}, spatialModeGroups),
        (
          '/games/attention-conflict',
          'attention_trail',
          attentionHubModeSuites,
          <HubModeGroup>[],
        ),
      ]) {
        add(
          host,
          await HubTrailRoster.forHub(
            state: state,
            hubRoute: hub,
            trailRoute: '',
            suiteIds: suites,
            modeGroups: groups,
          ),
        );
      }

      final keys = owners.keys.toList()..sort();
      final fresh =
          '${const JsonEncoder.withIndent(' ').convert({for (final key in keys) key: owners[key]})}\n';
      final file = File(
        '../frontend/src/constants/workoutTrailOwners.json',
      );
      if (Platform.environment['WRITE_WORKOUT_TRAIL_OWNERS'] == '1') {
        file.writeAsStringSync(fresh);
      }
      expect(file.readAsStringSync(), fresh);
    });
  });
}

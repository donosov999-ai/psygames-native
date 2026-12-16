import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/counting_hub/groups.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/words_steps.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _game(String address) {
  final uri = Uri.parse(address);
  if (uri.path == '/games/quick-count') return '/games/corsi';
  if (uri.path == '/games/sudoku' && !uri.queryParameters.containsKey('mode')) {
    return classicalSudokuCard.route;
  }
  final mode = uri.queryParameters['mode'];
  if (mode != null &&
      const {
        '/games/puzzles',
        '/games/sudoku',
        '/games/spatial-lab',
        '/games/monster-traits',
        '/games/counter',
      }.contains(uri.path)) {
    return '${uri.path}?mode=${Uri.encodeComponent(mode)}';
  }
  return uri.path;
}

Future<Set<String>> _authored(HubTrailKind kind) async =>
    (await kind.load()).map((task) => task.preview!.route).map(_game).toSet();

Set<String> _fromAsset(String file) {
  final data = jsonDecode(File(file).readAsStringSync());
  return ((data is List ? data : data['steps']) as List)
      .map((row) => _game(row['route'] as String))
      .toSet();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'report exact hub membership gaps; enforce coverage on enabled editors',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      await L.load('ru');
      final wordCourse = (await LanguageTrailCourse.load()).stages
          .map((stage) => '/games/${stage.mode.id}')
          .toSet();
      final words = {...wordCourse,
        for (final step in await additionalWordGames()) _game(step.preview!.route),
      };
      final hearing = await _authored(HubTrailKind.hearing);
      final manifests = <String, (String, Set<String>)>{
        '/games/sudoku-hub': (
          sudokuTrailCard.route,
          (await loadSudokuTrailPlan()).steps
              .map(
                (step) => step.route == SudokuTrailPlan.sudoku
                    ? classicalSudokuCard.route
                    : _game(step.route),
              )
              .toSet(),
        ),
        '/games/spatial-hub': (
          spatialTrailCard.route,
          _fromAsset('assets/levels/spatial-trail.json'),
        ),
        '/games/span': (
          spanTrailCard.route,
          _fromAsset('assets/levels/span-trail.json'),
        ),
        '/games/attention-conflict': (
          attentionTrailCard.route,
          AttentionPlan.decode(File(AttentionPlan.asset).readAsStringSync())
              .steps
              .map((step) => _game(step.route))
              .toSet(),
        ),
        '/games/counting-hub': (
          HubTrailKind.counting.route,
          await _authored(HubTrailKind.counting),
        ),
        '/games/search-hub': (
          HubTrailKind.search.route,
          await _authored(HubTrailKind.search),
        ),
        '/games/sorting-hub': (
          HubTrailKind.sorting.route,
          await _authored(HubTrailKind.sorting),
        ),
        '/games/chess-hub': (
          HubTrailKind.chess.route,
          await _authored(HubTrailKind.chess),
        ),
        '/games/mnemonics-hub': (
          HubTrailKind.mnemonics.route,
          await _authored(HubTrailKind.mnemonics),
        ),
        '/games/hearing-hub': (HubTrailKind.hearing.route, hearing),
        '/games/words-hub': (wordsTrailCard.route, words),
        '/games/languages-hub': (
          HubTrailKind.languages.route,
          await _authored(HubTrailKind.languages),
        ),
        '/games/relaxation-hub': (
          HubTrailKind.relaxation.route,
          await _authored(HubTrailKind.relaxation),
        ),
      };
      final catalogs = await HubCardRoster.loadCatalog();
      expect(manifests.keys.toSet(), (catalogs['hubs'] as Map).keys.toSet());
      for (final MapEntry(key: hub, value: (trail, published))
          in manifests.entries) {
        final roster = await HubTrailRoster.forHub(
          state: state,
          hubRoute: hub,
          trailRoute: trail,
          additional: hub == '/games/sudoku-hub'
              ? const [classicalSudokuCard]
              : const [],
          suiteIds: switch (hub) {
            '/games/attention-conflict' => attentionHubModeSuites,
            '/games/span' => const {'suite_positions'},
            _ => const {},
          },
          modeGroups: switch (hub) {
            '/games/spatial-hub' => spatialModeGroups,
            '/games/counting-hub' => countingModeGroups,
            _ => const [],
          },
        );
        final routes = roster.routes.map(_game).toSet();
        final missing = routes.difference(published).toList()..sort();
        if (const {
          '/games/sudoku-hub',
          '/games/search-hub',
          '/games/attention-conflict',
          '/games/relaxation-hub',
          '/games/spatial-hub',
          '/games/counting-hub',
          '/games/chess-hub',
          '/games/mnemonics-hub',
          '/games/sorting-hub',
          '/games/hearing-hub',
          '/games/span',
          '/games/words-hub',
          '/games/languages-hub',
        }.contains(hub)) {
          expect(missing, isEmpty, reason: hub);
        }
        // Optional readback for integration planning, without treating an
        // authored catalogue row as proof of a guest screen or a real result.
        if (const bool.fromEnvironment('PSYGAMES_PRINT_TRAIL_COVERAGE')) {
          // ignore: avoid_print
          print(
            jsonEncode({
              'hub': hub,
              'covered': routes.intersection(published).length,
              'total': routes.length,
              'missing': missing,
            }),
          );
        }
      }
    },
  );
}

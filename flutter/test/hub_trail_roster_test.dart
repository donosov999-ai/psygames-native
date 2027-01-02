import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart' as search_plan;
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:psygames_flutter/shell/trail/hub_playlist.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('native hubs exclude only runners and non-game entries', () async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    final catalog = await HubCardRoster.loadCatalog();
    final hubs = (catalog['hubs'] as Map).keys.cast<String>();
    expect(hubs, hasLength(13));
    final excluded = <String>{};
    for (final hub in hubs) {
      final displayed = HubCardRoster(state, hub).resolve(catalog).cards;
      final roster = HubTrailRoster(displayed, trailRoute: '/unused');
      final displayRoutes = displayed.map((card) => card.route).toSet();
      final missing = displayRoutes.difference(roster.routes);
      excluded.addAll(missing);
      expect(roster.defaultGames, roster.routes, reason: hub);
      expect(roster.routes, isNotEmpty, reason: hub);
    }
    expect(excluded, {
      '/games/number-run',
      '/games/search-runner',
      // Чемпионские «Судоку» живут отдельной карточкой и в тропу сами не входят.
      '/games/sudoku-linked',
      '/games/sudoku-hex-flower',
      '/games/sudoku-parity-polyomino',
      '/warmup-night',
    });
  });

  test(
    'combined Languages selects real child games, not the two hub tiles',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final roster = await HubTrailRoster.forHub(
        state: state,
        hubRoute: '/games/languages-hub',
        trailRoute: '/games/languages-trail',
      );
      expect(
        roster.routes,
        containsAll(['/games/vocab-srs', '/games/phoneme-pairs']),
      );
      expect(roster.routes, isNot(contains('/games/words-hub')));
      expect(roster.routes, isNot(contains('/games/hearing-hub')));
    },
  );

  test(
    'Attention resolves every catalogued guest through the same native suites',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final roster = await HubTrailRoster.forHub(
        state: state,
        hubRoute: '/games/attention-conflict',
        trailRoute: '/games/attention-trail',
        suiteIds: const {
          'suite_stroop',
          'suite_arrows',
          'suite_stream',
          'suite_inhibition',
          'suite_decisions',
        },
      );
      expect(
        roster.routes,
        attentionSources.map((source) => Uri.parse(source.route).path).toSet(),
      );
      expect(roster.gameOf('/games/iowa'), roster.gameOf('/games/prl'));
      expect(roster.defaultGames, contains('/games/roll-and-bank'));
    },
  );

  test(
    'Search includes Schulte and covers every real game except the runner',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final catalog = await HubCardRoster.loadCatalog();
      final search = HubCardRoster(
        state,
        '/games/search-hub',
        // «Трекер» 02.01.2027 переехал в «Объём памяти», но в «Тропе поиска» остался.
      ).resolve(catalog, additional: const [objectTrackerCard]).cards;
      const monsters = (id: 'monster-traits', label: 'Монстры');
      final roster = HubTrailRoster(
        search,
        trailRoute: '/games/search-trail',
        displayGroups: const {
          '/games/monster-traits': monsters,
          '/games/monster-traits?mode=missing': monsters,
        },
      );
      expect(roster.routes, hasLength(16));
      expect(roster.games, hasLength(15));
      expect(roster.defaultGames, contains('/games/schulte'));
      expect(roster.defaultGames, isNot(contains('/games/search-runner')));
      expect(roster.gameOf('/games/monster-traits?mode=missing'), monsters.id);
      final resolve = LevelTransition.resolve;
      addTearDown(() => LevelTransition.resolve = resolve);
      LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
      final generated = await HubPlaylist.stepsFor(roster, [
        for (final route in search_plan.sources.keys)
          (game: route, route: route, level: null),
      ]);
      final all = {
        ...search_plan.sources.keys,
        for (final step in generated) step.route,
      };
      final uncovered = roster.uncoveredBy(all);
      expect(uncovered, isEmpty);
      expect(roster.routes, all);
    },
  );

  test(
    'the trail cannot contain itself; genuine adjacent modes are retained',
    () {
      HubCard card(String route) => HubCard(
        route: route,
        icon: 'grid',
        nameKey: '',
        descKey: '',
        type: null,
      );
      final roster = HubTrailRoster([
        card('/games/sudoku'),
        card('/games/sudoku?mode=towers'),
        card('/games/sudoku-classic'),
        card('/games/number-run?mode=timed'),
      ], trailRoute: '/games/sudoku');
      expect(roster.defaultGames, {
        '/games/sudoku?mode=towers',
        '/games/sudoku-classic',
      });
    },
  );
  test(
    'Sudoku uses the actual injected classic card, not its pinned trail',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final catalog = await HubCardRoster.loadCatalog();
      final cards = HubCardRoster(state, '/games/sudoku-hub')
          .resolve(
            catalog,
            pinned: sudokuTrailCard,
            additional: const [classicalSudokuCard],
          )
          .cards;
      expect(cards.first.route, sudokuTrailCard.route);
      expect(cards.first.coverAsset, isNotNull);
      expect(
        cards.where((card) => card.route == sudokuTrailCard.route),
        hasLength(1),
      );
      final roster = HubTrailRoster(cards, trailRoute: sudokuTrailCard.route);
      expect(roster.defaultGames, contains(classicalSudokuCard.route));
      expect(roster.defaultGames, isNot(contains(sudokuTrailCard.route)));
    },
  );
}

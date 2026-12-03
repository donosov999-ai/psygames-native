import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/shell/catalog_screen.dart';
import 'package:psygames_flutter/shell/hub_art.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/standalone_game_homes.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_puzzles_same_game_level_nzt48': '3',
      'psygames_puzzles_same game_level_nzt48': '4',
      'psygames_water_sort_level_nzt48': '2',
    });
  });

  test(
    'every standalone home has its own native route and bundled art',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final art = await HubArt.load();
      // These render the native setup in the game screen, not a HubModeHome
      // that would auto-launch a second copy of the same setup.
      expect(StandaloneGameHomes.all, isNot(contains('/games/pattern')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/quick-count')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/find-differences')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/object-tracker')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/sdmt')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/set-game')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/hidden-character')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/kids-find')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/search-runner')));
      expect(StandaloneGameHomes.all, isNot(contains('/games/one-line')));
      expect(StandaloneGameHomes.all, hasLength(40));
      for (final route in StandaloneGameHomes.all) {
        final url = Uri.parse(route);
        final withLaunch = url
            .replace(
              queryParameters: {
                ...url.queryParameters,
                'auto': '1',
                'menuReplayLevel': '1',
              },
            )
            .toString();
        expect(
          HybridApp.routeOf(withLaunch),
          HybridApp.routeOf(route),
          reason: route,
        );
        expect(
          HybridApp.native[HybridApp.routeOf(route)],
          isNotNull,
          reason: route,
        );
        for (final brightness in Brightness.values) {
          final path = HubArt.resolve(art, route, brightness);
          expect(path, isNotNull, reason: '$route $brightness');
          expect((await rootBundle.load(path!)).lengthInBytes, greaterThan(0));
        }
      }
    },
  );

  test(
    'all 42 puzzle modes remain reachable and use the exact setup identity',
    () async {
      await PuzzleModes.load();
      final art = await HubArt.load();
      final routes = HybridApp.native.keys
          .where(StandaloneGameHomes.isTathamCard)
          .toSet();
      expect(routes, hasLength(43), reason: '42 named routes and the existing Unruly alias');
      expect(
        routes.map(StandaloneGameHomes.puzzleMode).toSet(),
        PuzzleModes.all.keys.toSet(),
      );
      for (final route in routes) {
        final mode = PuzzleModes.all[StandaloneGameHomes.puzzleMode(route)]!;
        expect(StandaloneGameHomes.levelKey(route), mode.levelKey);
        for (final brightness in Brightness.values) {
          expect(
            HubArt.resolve(
              art,
              route == StandaloneGameHomes.puzzleAlias
                  ? '/games/puzzles?mode=Unruly'
                  : route,
              brightness,
            ),
            isNotNull,
            reason: route,
          );
        }
        final uri = Uri.parse(route);
        expect(StandaloneGameHomes.isTathamCard(uri.replace(queryParameters: {
          ...uri.queryParameters, 'wu': '1',
        }).toString()), isFalse);
      }
      expect(
        StandaloneGameHomes.isTathamCard('/games/puzzles?mode=Unknown'),
        isFalse,
      );
    },
  );

  testWidgets(
    'catalog search opens the mode home before handing off that same mode',
    (t) async {
      final state = await SharedState.open();
      final opened = <String>[];
      const route = '/games/puzzles?mode=Same%20Game';
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            home: CatalogScreen(
              state: state,
              initialQuery: route,
              standaloneGameHomes: true,
              onOpen: opened.add,
            ),
          ),
        );
        final card = find.text(L.t('puzzlesSameGame'));
        for (var i = 0; i < 50 && card.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 32));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        await t.tap(card);
        await t.pumpAndSettle();
        for (var i = 0; i < 50 && find.byKey(const Key('puzzle-setup-board')).evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 32));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      final setup = t.widget<HubModeHome>(find.byType(HubModeHome));
      expect(setup.mode.levelKey, 'puzzles_same_game');
      expect(opened, isEmpty);
      final trail = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(trail.current, 4);
      final preset = find.byKey(const Key('hub-mode-selected-puzzle-board'));
      final oldName = t.widget<Text>(preset).data;
      final preview = find.byKey(const Key('puzzle-setup-board'));
      expect(preview, findsOneWidget);
      expect(preview.hitTestable(), findsNothing);
      PuzzlePainter painter() => t.widget<CustomPaint>(preview).painter! as PuzzlePainter;
      final before = painter().engineSize;
      final stateBefore = state.snapshot();
      trail.onPick(2);
      await t.pump();
      expect(t.widget<Text>(preset).data, isNot(oldName));
      expect(painter().engineSize, isNot(before));
      expect(state.snapshot(), stateBefore);
      expect(opened, isEmpty);
      await t.runAsync(() async {
        await t.tap(find.byKey(const Key('hub-mode-home-start')));
        for (var i = 0; i < 30 && opened.isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 25));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      expect(HybridApp.routeOf(opened.single), HybridApp.routeOf(route));
      expect(HybridApp.queryOf(opened.single), {
        'mode': 'Same Game',
        'auto': '1',
        'menuReplayLevel': '2',
      });
      expect(state.get('psygames_puzzles_same_game_level_nzt48'), '3');
      expect(state.get('psygames_puzzles_same game_level_nzt48'), '4');
    },
  );

  testWidgets('setup changes the selected level rule without marking it seen', (
    t,
  ) async {
    final state = await SharedState.open();
    LevelRules.debugSetTable({
      'water_sort': [
        [2, 2, 'movelimit'],
      ],
    });
    addTearDown(() => LevelRules.debugSetTable(null));
    final before = state.snapshot();
    await t.pumpWidget(
      MaterialApp(
        home: HubModeHome(
          state: state,
          mode: const (
            route: '/games/water-sort',
            name: 'Пробирки',
            description: '',
            art: null,
            icon: Icons.science,
            level: 2,
            levelKey: 'water_sort',
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final rule = find.byKey(const Key('hub-mode-selected-level-rule'));
    final trail = find.byType(LevelSetupTrail);
    expect(rule, findsOneWidget);
    expect(
      t.getTopLeft(rule).dy,
      greaterThanOrEqualTo(t.getBottomLeft(trail).dy),
    );
    t.widget<LevelSetupTrail>(trail).onPick(1);
    await t.pumpAndSettle();
    expect(rule, findsNothing);
    expect(state.snapshot(), before);
  });

  testWidgets('a Tatham control setting is written only on Start, for that mode', (t) async {
    final state = await SharedState.open();
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const Scaffold()));
    Future<void> open() async {
      nav.currentState!.push(
        MaterialPageRoute(builder: (_) => HubModeHome(
          state: state,
          mode: const (
            route: '/games/puzzles?mode=Sokoban',
            name: 'Сокобан',
            description: '',
            art: null,
            icon: Icons.extension,
            level: 1,
            levelKey: 'puzzles_sokoban',
          ),
        )),
      );
      await t.pumpAndSettle();
    }

    const saved = 'psygames_direction_controls_puzzles_sokoban';
    const other = 'psygames_direction_controls_puzzles_inertia';
    final toggle = find.byKey(const Key('hub-mode-puzzle-directions'));
    await open();
    expect(t.widget<CheckboxListTile>(toggle).value, isTrue);
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pump();
    expect(state.get(saved), isNull);
    await t.pageBack();
    await t.pumpAndSettle();
    await open();
    expect(t.widget<CheckboxListTile>(toggle).value, isTrue);
    await t.ensureVisible(toggle);
    await t.tap(toggle);
    await t.pump();
    await t.tap(find.byKey(const Key('hub-mode-home-start')));
    await t.pumpAndSettle();
    expect(state.get(saved), '0');
    expect(state.get(other), isNull);
  });
}

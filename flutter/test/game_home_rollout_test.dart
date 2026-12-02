import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
      'psygames_puzzles_same_game_level_nzt48': '4',
      'psygames_water_sort_level_nzt48': '2',
    });
  });

  test('every standalone home has its own native route and bundled art', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final art = await HubArt.load();
    expect(StandaloneGameHomes.all, hasLength(50));
    for (final route in StandaloneGameHomes.all) {
      final url = Uri.parse(route);
      final withLaunch = url.replace(queryParameters: {
        ...url.queryParameters,
        'auto': '1',
        'menuReplayLevel': '1',
      }).toString();
      expect(HybridApp.routeOf(withLaunch), HybridApp.routeOf(route), reason: route);
      expect(HybridApp.native[HybridApp.routeOf(route)], isNotNull, reason: route);
      for (final brightness in Brightness.values) {
        final path = HubArt.resolve(art, route, brightness);
        expect(path, isNotNull, reason: '$route $brightness');
        expect((await rootBundle.load(path!)).lengthInBytes, greaterThan(0));
      }
    }
  });

  testWidgets('catalog search opens the mode home before handing off that same mode', (t) async {
    final state = await SharedState.open();
    final opened = <String>[];
    const route = '/games/puzzles?mode=Same%20Game';
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(
        home: CatalogScreen(
          state: state,
          initialQuery: route,
          standaloneGameHomes: true,
          onOpen: opened.add,
        ),
      ));
      final card = find.text(L.t('puzzlesSameGame'));
      for (var i = 0; i < 50 && card.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 32));
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await t.tap(card);
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 50));
    });
    final setup = t.widget<HubModeHome>(find.byType(HubModeHome));
    expect(setup.mode.levelKey, 'puzzles_same_game');
    expect(opened, isEmpty);
    final trail = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    expect(trail.current, 4);
    trail.onPick(2);
    await t.pump();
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
    expect(state.get('psygames_puzzles_same_game_level_nzt48'), '4');
  });

  testWidgets('setup changes the selected level rule without marking it seen', (t) async {
    final state = await SharedState.open();
    LevelRules.debugSetTable({
      'water_sort': [[2, 2, 'movelimit']],
    });
    addTearDown(() => LevelRules.debugSetTable(null));
    final before = state.snapshot();
    await t.pumpWidget(MaterialApp(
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
    ));
    await t.pumpAndSettle();
    final rule = find.byKey(const Key('hub-mode-selected-level-rule'));
    final trail = find.byType(LevelSetupTrail);
    expect(rule, findsOneWidget);
    expect(t.getTopLeft(rule).dy, greaterThanOrEqualTo(t.getBottomLeft(trail).dy));
    t.widget<LevelSetupTrail>(trail).onPick(1);
    await t.pumpAndSettle();
    expect(rule, findsNothing);
    expect(state.snapshot(), before);
  });
}

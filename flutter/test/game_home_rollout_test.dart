import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/animal_queue/screen.dart' show AnimalQueueBoard;
import 'package:psygames_flutter/games/cake_sort/board.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/sets.dart';
import 'package:psygames_flutter/games/hanoi/board.dart';
import 'package:psygames_flutter/games/hanoi/model.dart' show levelParams;
import 'package:psygames_flutter/games/kids_sort/screen.dart' show KidsSortSetupField;
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/tower_london/board.dart';
import 'package:psygames_flutter/games/visual_search/model.dart' show vsLevelParams;
import 'package:psygames_flutter/games/visual_search/screen.dart' show VisualSearchSetupField;
import 'package:psygames_flutter/shell/catalog_screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_art.dart';
import 'package:psygames_flutter/shell/hub_mode_home.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart' show HubModeHomeChoice;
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
      'psygames_puzzles_same_game_level___shared__': '3',
      'psygames_puzzles_same game_level___shared__': '4',
      'psygames_water_sort_level___shared__': '2',
      'psygames_dots_connect_level___shared__': '7',
      'psygames_submarines_level___shared__': '7',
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
      // The additional Sorting, Connect Dots and Duel modes have exact homes.
      expect(StandaloneGameHomes.all, hasLength(71));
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
      expect(state.get('psygames_puzzles_same_game_level___shared__'), '3');
      expect(state.get('psygames_puzzles_same game_level___shared__'), '4');
    },
  );

  for (final (slug, levelKey, label, size) in [
    ('dots-connect', 'dots_connect', 'dotsConnect', 6),
    ('submarines', 'submarines', 'submarines', 8),
  ]) {
    testWidgets('$slug previews the saved level, then plays the chosen board', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final route = '/games/$slug';
      final state = await SharedState.open();
      final before = state.snapshot();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
      final opened = nav.currentState!.push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModeHome(
            state: state,
            mode: (
              route: route,
              name: L.t(label),
              description: '',
              art: null,
              icon: Icons.grid_on,
              level: 7,
              levelKey: levelKey,
            ),
          ),
        ),
      );
      Finder sample(int level) => find.byKey(ValueKey('hub-field-$route-$level'));
      Future<void> waitFor(Finder finder) async {
        await t.runAsync(() async {
          for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 32));
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
        });
        await t.pumpAndSettle();
        expect(finder, findsOneWidget);
      }

      await waitFor(sample(7));
      final trail = find.byType(LevelSetupTrail);
      expect(t.widget<LevelSetupTrail>(trail).current, 7);
      final levelSix = find.byKey(const Key('level-node-6'));
      await t.ensureVisible(levelSix);
      await t.tap(levelSix);
      await t.pumpAndSettle();
      expect(t.widget<LevelSetupTrail>(trail).current, 6);
      expect(sample(6), findsOneWidget);
      expect(sample(7), findsNothing);
      expect(state.snapshot(), before);
      final shot = find.byKey(const Key('sub-cell-0-0'));
      final endCell = find.byKey(ValueKey('sub-cell-${size - 1}-${size - 1}'));
      final beyond = find.byKey(ValueKey('sub-cell-$size-$size'));
      if (slug == 'dots-connect') {
        final board = t.widget<DotsBoard>(find.byType(DotsBoard));
        expect(board.level.size, size);
        expect(board.game.paths, isEmpty);
        expect(board.onChanged, isNull);
      } else {
        expect(endCell, findsOneWidget);
        expect(beyond, findsNothing);
        expect(t.widget<GestureDetector>(shot).onTap, isNull);
        expect(find.byKey(const Key('sub-ship-ship0')), findsNothing);
      }
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      final choice = (await opened)!;
      expect(choice.params, {'auto': '1', 'menuReplayLevel': '6'});
      expect(state.snapshot(), before);

      GamePreset.set(choice.params);
      addTearDown(GamePreset.clear);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
      if (slug == 'dots-connect') {
        await waitFor(find.byType(DotsBoard));
        final live = t.widget<DotsBoard>(find.byType(DotsBoard));
        expect(live.level.size, size);
        expect(live.onChanged, isNotNull);
      } else {
        await waitFor(endCell);
        expect(beyond, findsNothing);
        expect(t.widget<GestureDetector>(shot).onTap, isNotNull);
        expect(find.byKey(const Key('sub-ship-ship0')), findsNothing);
      }
      expect(state.get('psygames_${levelKey}_level___shared__'), '7');
    });
  }

  for (final (slug, skin) in [
    ('water-sort', TubeSkin.water),
    ('ball-sort', TubeSkin.balls),
    ('nut-sort', TubeSkin.nuts),
  ]) {
    testWidgets('$slug previews all vessels and keeps unknown layers hidden', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final route = '/games/$slug';
      final id = slug.replaceAll('-', '_');
      final state = await SharedState.open();
      await state.set('psygames_${id}_level___shared__', '16');
      final before = state.snapshot();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
      final opened = nav.currentState!.push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModeHome(
            state: state,
            mode: (
              route: route,
              name: slug,
              description: '',
              art: null,
              icon: Icons.science,
              level: 16,
              levelKey: id,
            ),
          ),
        ),
      );
      final finder = find.byType(TubesField);
      Future<void> waitForBoard() async {
        await t.runAsync(() async {
          for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 32));
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
        });
        await t.pumpAndSettle();
        expect(finder, findsOneWidget);
      }

      await waitForBoard();
      final preview = t.widget<TubesField>(finder);
      expect(preview.key, ValueKey('tubes-preview-${skin.name}-16'));
      expect(preview.skin, skin);
      expect(preview.hidden, hasLength(12));
      expect(preview.onTapTube, isNull);
      expect(preview.onPourTo, isNull);
      expect(find.byType(DragTarget<int>), findsNothing);
      expect(find.byType(Draggable<int>), findsNothing);
      final frame = t.getRect(finder).inflate(0.5);
      expect(preview.field.length, 14);
      for (var i = 0; i < preview.field.length; i++) {
        final vessel = t.getRect(find.byKey(ValueKey('tube-$i')));
        expect(frame.contains(vessel.topLeft), isTrue);
        expect(frame.contains(vessel.bottomRight), isTrue);
      }
      expect(find.text('?'), findsWidgets);
      expect(state.snapshot(), before);
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      final choice = (await opened)!;
      GamePreset.set(choice.params);
      addTearDown(GamePreset.clear);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
      await waitForBoard();
      final live = t.widget<TubesField>(finder);
      expect(live.field.toJson(), preview.field.toJson());
      expect(live.hidden, preview.hidden);
      expect(live.skin, preview.skin);
      expect(live.onTapTube, isNotNull);
      expect(state.get('psygames_${id}_level___shared__'), '16');
    });
  }

  for (final (slug, skin) in [
    ('cake-sort', CakeSkin.cake),
    ('pizza-sort', CakeSkin.pizza),
  ]) {
    testWidgets('$slug previews all twenty real plates without input', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final route = '/games/$slug';
      final key = slug.replaceAll('-', '_');
      final state = await SharedState.open();
      await state.set('psygames_${key}_level___shared__', '42');
      final before = state.snapshot();
      await t.pumpWidget(MaterialApp(
        home: HubModeHome(
          state: state,
          mode: (
            route: route,
            name: slug,
            description: '',
            art: null,
            icon: Icons.restaurant,
            level: 42,
            levelKey: key,
          ),
        ),
      ));
      final finder = find.byType(CakeTable);
      await t.runAsync(() async {
        for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 32));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      await t.pumpAndSettle();
      final preview = t.widget<CakeTable>(finder);
      expect(preview.key, ValueKey('cake-preview-${skin.name}-42'));
      expect(preview.skin, skin);
      expect(preview.onTapPlate, isNull);
      expect(preview.onDrop, isNull);
      expect(preview.board.length, 20);
      final frame = t.getRect(finder).inflate(0.5);
      for (var i = 0; i < 20; i++) {
        final plate = t.getRect(find.byKey(ValueKey('plate-$i')));
        expect(frame.contains(plate.topLeft), isTrue);
        expect(frame.contains(plate.bottomRight), isTrue);
      }
      expect(state.snapshot(), before);
      expect(t.takeException(), isNull);
    });
  }

  for (final (slug, boardType) in [
    ('hanoi', HanoiBoard),
    ('tower-london', TolBoard),
  ]) {
    testWidgets('$slug starts the exact position previewed for a replay', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final path = '/games/$slug';
      final gameId = slug.replaceAll('-', '_');
      final state = await SharedState.open();
      await state.set('psygames_${gameId}_level___shared__', '9');
      final before = state.snapshot();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
      final opened = nav.currentState!.push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModeHome(
            state: state,
            mode: (
              route: path,
              name: slug,
              description: '',
              art: null,
              icon: Icons.flag,
              level: 9,
              levelKey: gameId,
            ),
          ),
        ),
      );
      final board = find.byType(boardType);
      Future<void> waitForBoard() async {
        await t.runAsync(() async {
          for (var i = 0; i < 80 && board.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 32));
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
        });
        await t.pumpAndSettle();
        expect(board, findsOneWidget);
      }

      await waitForBoard();
      expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current, 9);
      final level = find.byKey(const Key('level-node-8'));
      await t.ensureVisible(level);
      await t.tap(level);
      await t.pumpAndSettle();
      final preview = t.widget(board);
      expect(preview.key, ValueKey('$slug-preview-8'));
      expect(find.byType(DragTarget<int>), findsNothing);
      expect(find.byType(Draggable<int>), findsNothing);
      expect(state.snapshot(), before);
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      final launch = (await opened)!.params;
      expect(launch, {'auto': '1', 'menuReplayLevel': '8'});
      GamePreset.set(launch);
      addTearDown(GamePreset.clear);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[path]!(state)));
      await waitForBoard();
      if (preview is HanoiBoard) {
        final live = t.widget<HanoiBoard>(board);
        expect(live.state.pegs, preview.state.pegs);
        expect(live.state.discs, levelParams(8).discs);
        expect(live.onDrop, isNotNull);
      } else {
        final demo = preview as TolBoard;
        final live = t.widget<TolBoard>(board);
        expect(live.state.pegs, demo.state.pegs);
        expect(live.state.caps, demo.state.caps);
        expect(live.goal.pegs, demo.goal.pegs);
        expect(live.onDrop, isNotNull);
      }
      expect(state.get('psygames_${gameId}_level___shared__'), '9');
    });
  }

  for (final (slug, level, type) in [
    ('animal-queue', 10, AnimalQueueBoard),
    ('kids-sort', 5, KidsSortSetupField),
    ('visual-search', 17, VisualSearchSetupField),
  ]) {
    testWidgets('$slug shows a passive example for the selected level at large text', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final path = '/games/$slug';
      final gameId = slug.replaceAll('-', '_');
      final state = await SharedState.open();
      await state.set('psygames_${gameId}_level___shared__', '$level');
      final before = state.snapshot();
      await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.7)),
          child: child!,
        ),
        home: HubModeHome(
          state: state,
          mode: (
            route: path,
            name: slug,
            description: '',
            art: null,
            icon: Icons.flag,
            level: level,
            levelKey: gameId,
          ),
        ),
      ));
      await t.pumpAndSettle();
      final board = find.byType(type);
      expect(t.widget(board).key, ValueKey('$slug-preview-$level'));
      final trail = find.byType(LevelSetupTrail);
      expect(t.widget<LevelSetupTrail>(trail).current, level);
      final earlier = find.byKey(ValueKey('level-node-${level - 1}'));
      await t.ensureVisible(earlier);
      await t.tap(earlier);
      await t.pumpAndSettle();
      final sharedScroll = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ).first;
      t.state<ScrollableState>(sharedScroll).position.jumpTo(0);
      await t.pumpAndSettle();
      final preview = t.widget(board);
      expect(preview.key, ValueKey('$slug-preview-${level - 1}'));
      if (preview is AnimalQueueBoard) {
        expect(preview.game.animals.length, 7);
        expect(preview.game.clues, isNotEmpty);
        expect(preview.game.queue, isEmpty);
        final options = find.descendant(of: board, matching: find.byType(InkWell));
        expect(options, findsNWidgets(7));
        expect(t.widgetList<InkWell>(options).every((option) => option.onTap == null), isTrue);
      } else if (preview is KidsSortSetupField) {
        expect(find.byKey(const Key('ks-preview-card')), findsOneWidget);
        expect(find.byKey(const Key('ks-preview-box-0')), findsOneWidget);
        expect(find.byKey(const Key('ks-box-0')), findsNothing);
        expect(t.widget<Text>(find.byKey(const Key('ks-preview-count'))).data, endsWith(': 24'));
      } else {
        expect(find.byKey(const Key('vs-preview-square')), findsOneWidget);
        final items = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('vs-preview-item-'),
        );
        expect(items, findsNWidgets(vsLevelParams(level - 1, 1).count));
        expect(find.byKey(const Key('item0')), findsNothing);
      }
      expect(state.snapshot(), before);
      expect(t.takeException(), isNull);
    });
  }

  for (final (width, columns, rows) in [(320.0, 3, 6), (620.0, 4, 4)]) {
    testWidgets('goods home previews the chosen set and width $width before committing', (t) async {
      t.view.physicalSize = Size(width, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      const path = '/games/goods-sort';
      final state = await SharedState.open();
      await state.set('psygames_goods_sort_level___shared__', '12');
      await state.set(goodsSetKey(state), 'mix');
      final before = state.snapshot();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
      final opened = nav.currentState!.push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModeHome(
            state: state,
            mode: const (
              route: path,
              name: 'goods',
              description: '',
              art: null,
              icon: Icons.shopping_basket,
              level: 12,
              levelKey: 'goods_sort',
            ),
          ),
        ),
      );
      Future<void> waitFor(Finder finder) async {
        await t.runAsync(() async {
          for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 32));
            await Future<void>.delayed(const Duration(milliseconds: 15));
          }
        });
        await t.pumpAndSettle();
        expect(finder, findsOneWidget);
      }

      final field = find.byType(GoodsField);
      await waitFor(find.byKey(const Key('goods-preview-mix-12')));
      final mix = t.widget<GoodsField>(field);
      final toys = find.byKey(const Key('hub-goods-set-toys'));
      expect(t.widget<ChoiceChip>(find.byKey(const Key('hub-goods-set-pets'))).onSelected, isNull);
      await t.ensureVisible(toys);
      await t.tap(toys);
      await t.pump();
      t.state<ScrollableState>(find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ).first).position.jumpTo(0);
      await waitFor(find.byKey(const Key('goods-preview-toys-12')));
      final preview = t.widget<GoodsField>(field);
      expect(preview.board.cells, isNot(mix.board.cells));
      expect(preview.level.cols, columns);
      expect(preview.level.rows, rows);
      expect(preview.interactive, isFalse);
      expect(preview.covered, preview.level.covered);
      expect(find.byType(DragTarget<GoodsPick>), findsNothing);
      final frame = t.getRect(field).inflate(0.5);
      for (var i = 0; i < preview.board.cells.length; i++) {
        final niche = t.getRect(find.byKey(ValueKey('niche-$i')));
        expect(frame.contains(niche.bottomRight), isTrue);
      }
      expect(state.snapshot(), before);
      await t.tap(find.byKey(const Key('hub-mode-home-start')));
      await t.pumpAndSettle();
      final params = (await opened)!.params;
      expect(state.get(goodsSetKey(state)), 'toys');
      GamePreset.set(params);
      addTearDown(GamePreset.clear);
      await t.pumpWidget(MaterialApp(home: HybridApp.native[path]!(state)));
      await waitFor(field);
      final live = t.widget<GoodsField>(field);
      expect(live.board.cells, preview.board.cells);
      expect(live.shelf, preview.shelf);
      expect(live.covered, preview.covered);
      expect(live.interactive, isTrue);
      expect(state.get('psygames_goods_sort_level___shared__'), '12');
    });
  }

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

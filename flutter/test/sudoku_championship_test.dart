import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/championship/board.dart';
import 'package:psygames_flutter/games/sudoku/championship/puzzle.dart';
import 'package:psygames_flutter/games/sudoku/championship/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_playlist.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:psygames_flutter/games/unified_trail/playlist.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'hybrid_overlay_route_repro_test.dart'
    show FakeWebViewPlatform, resetHarnessSingletons;
import 'support/sudoku_hub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<ChampionshipVariant, List<ChampionshipPuzzle>> banks;
  setUpAll(() async {
    banks = {
      for (final kind in ChampionshipVariant.values)
        kind: await loadChampionshipBank(kind),
    };
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
  });

  test(
    'the original bank is finite and all whole-board solutions are unique',
    () {
      expect(banks.values.map((bank) => bank.length), [2, 2, 4]);
      for (final bank in banks.values) {
        expect(bank.first.givens.where((v) => v == 0), hasLength(1));
        for (final puzzle in bank) {
          final answer = puzzle.solve().single;
          expect(puzzle.isSolved(answer), isTrue);
          expect(puzzle.isSolved(puzzle.givens), isFalse);
        }
      }
      expect(banks[ChampionshipVariant.polyomino]!.map((p) => p.islandSize), [
        2,
        3,
        4,
        5,
      ]);
    },
  );

  test('linked rules use exact, independent masks and reject wraparound', () {
    ChampionshipPuzzle model(bool left, bool right) => ChampionshipPuzzle(
      variant: ChampionshipVariant.linked,
      givens: List.filled(108, 0),
      leftMask: [left, ...List.filled(35, false)],
      rightMask: [right, ...List.filled(35, false)],
    );
    final values = List<int>.filled(108, 0)
      ..[0] = 3
      ..[36] = 4
      ..[72] = 5;
    expect(model(true, true).conflicts(values), isEmpty);
    expect(model(false, true).conflicts(values), {0, 36});
    expect(model(true, false).conflicts(values), {36, 72});
    values[0] = 2;
    expect(model(false, true).conflicts(values), isEmpty);
    expect(model(true, true).conflicts(values), {0, 36});
    values[0] = 6;
    values[36] = 1;
    values[72] = 2;
    expect(model(true, true).conflicts(values), {0, 36});
  });

  test('flower has 49 distinct cells, three contiguous axes and region-only conflicts', () {
    expect(flowerCells.toSet(), hasLength(49));
    final puzzle = ChampionshipPuzzle(
      variant: ChampionshipVariant.flower,
      givens: List.filled(49, 0),
    );
    for (final axis in <int Function(HexCell)>[
      (p) => p.r,
      (p) => p.q,
      (p) => p.r + p.q,
    ]) {
      int index(HexCell p) => axis((q: 1, r: 0)) == 0 ? p.q : p.r;
      for (final key in flowerCells.map(axis).toSet()) {
        final centers =
            flowerCells.where((p) => axis(p) == key).map(index).toList()
              ..sort();
        expect(centers.length, lessThanOrEqualTo(7));
        expect(centers.last - centers.first + 1, centers.length);
      }
      final line = flowerLines.firstWhere(
        (line) =>
            line.length >= 2 &&
            axis(flowerCells[line.first]) == axis(flowerCells[line.last]) &&
            line.any((i) => i ~/ 7 != line.first ~/ 7),
      );
      final a = line.first;
      final b = line.firstWhere((i) => i ~/ 7 != a ~/ 7);
      expect(
        puzzle.conflicts(
          List.filled(49, 0)
            ..[a] = 5
            ..[b] = 5,
        ),
        {a, b},
      );
    }
    // Two non-collinear arms of the same rosette.
    expect(
      puzzle.conflicts(
        List.filled(49, 0)
          ..[1] = 5
          ..[3] = 5,
      ),
      {1, 3},
    );
    final short = flowerLines.firstWhere((line) => line.length == 2);
    expect(
      puzzle.conflicts(
        List.filled(49, 0)
          ..[short.first] = 3
          ..[short.last] = 5,
      ),
      isEmpty,
    );
  });

  test('parity uses maximal edge components and compares exact cells', () {
    ChampionshipPuzzle model(List<List<int>> islands) => ChampionshipPuzzle(
      variant: ChampionshipVariant.polyomino,
      givens: List.filled(81, 0),
      islandSize: 2,
      islands: islands,
    );
    final even = List<int>.filled(81, 0)
      ..[0] = 2
      ..[1] = 4
      ..[2] = 1
      ..[9] = 3
      ..[10] = 5;
    expect(
      model([
        [0, 1],
      ]).conflicts(even),
      isEmpty,
    );
    expect(
      model([
        [9, 10],
      ]).conflicts(even),
      containsAll([0, 1]),
    );
    expect(model([]).conflicts(even), {0, 1});
    final odd = even.toList()
      ..[0] = 1
      ..[1] = 7
      ..[2] = 2
      ..[9] = 4
      ..[10] = 6;
    expect(
      model([
        [0, 1],
      ]).conflicts(odd),
      isEmpty,
    );
    expect(
      model([
        [0, 1],
      ]).conflicts(even.toList()..[1] = 7),
      containsAll([0, 1]),
    );
    expect(
      model([
        [0, 1],
      ]).conflicts(even.toList()..[9] = 6),
      containsAll([0, 9]),
    );
    final diagonal = even.toList()..[11] = 8;
    expect(parityComponents(diagonal, 2), [
      [0, 1],
    ]);
    final longer = even.toList()
      ..[2] = 6
      ..[3] = 7
      ..[11] = 9;
    expect(parityComponents(longer, 2), isEmpty);
    expect(model([]).conflicts(longer), isEmpty);
  });

  test('standalone cards do not become tasks on existing trails', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final catalog = await HubCardRoster.loadCatalog();
    final routes = ChampionshipVariant.values.map((kind) => kind.route).toSet();
    final cards = HubCardRoster(
      state,
      '/games/sudoku-hub',
    ).resolve(catalog).cards;
    expect(
      cards.where((card) => routes.contains(card.route) && card.standaloneOnly),
      hasLength(3),
    );
    final roster = await HubTrailRoster.forHub(
      state: state,
      hubRoute: '/games/sudoku-hub',
      trailRoute: '/games/sudoku',
    );
    expect(roster.routes.intersection(routes), isEmpty);
    final playlist = await HubPlaylist.load();
    for (final kind in ChampionshipVariant.values) {
      expect(playlist.routes, contains(kind.route));
      expect(playlist.levelsOf(kind.route), hasLength(banks[kind]!.length));
    }
    expect(
      playlist
          .missingFrom(roster, const [])
          .any((step) => routes.contains(step.route)),
      isFalse,
    );
    expect(
      buildUnifiedPlaylist(catalog)
          .any((entry) => routes.contains(entry.route)),
      isFalse,
    );
  });

  for (final kind in ChampionshipVariant.values) {
    testWidgets(
      '${kind.id}: hub, unscored invalid fill, saved notes, and real victory',
      (t) async {
        t.view.physicalSize = const Size(360, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final oldEffects = LevelResult.effects;
        LevelResult.effects = false;
        addTearDown(() => LevelResult.effects = oldEffects);
        resetHarnessSingletons();
        SharedPreferences.setMockInitialValues({
          'psygames_first_run_done': '1',
          'psygames_rules_seen_/games/sudoku-hub': '1',
          'psygames_rules_seen_${kind.route}': '1',
        });
        final state = await SharedState.open();
        final server = (await t.runAsync(AssetServer.start))!;
        addTearDown(server.stop);
        final web = FakeWebViewPlatform();
        WebViewPlatform.instance = web;
        await t.pumpWidget(
          MaterialApp(
            home: HybridApp(state: state, server: server),
          ),
        );
        await t.pump(const Duration(milliseconds: 400));
        web.controllers.first.emit(SharedState.channel, {
          'op': 'route',
          'url': '${server.origin}/games/sudoku-hub',
        });
        await _until(t, find.byType(HubScreen));
        final card = find.byKey(ValueKey('hub-card-${sudokuHubCard(kind.route)}'));
        Future<void> open() async {
          final mode = find.byKey(ValueKey('hub-mode-${kind.route}'));
          // После игры раздел возвращает сразу в список режимов.
          if (mode.evaluate().isEmpty) {
            if (card.evaluate().isEmpty) {
              await t.scrollUntilVisible(
                card,
                240,
                scrollable: find
                    .descendant(
                      of: find.byType(HubScreen),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
            }
            for (var attempt = 0; attempt < 8; attempt++) {
              await t.ensureVisible(card.first);
              await t.pump(const Duration(milliseconds: 150));
              if (card.hitTestable().evaluate().isNotEmpty) break;
            }
            expect(card.hitTestable(), findsWidgets);
            await t.tap(card.hitTestable().first);
          }
          await showHubMode(t, kind.route);
          await _until(t, mode);
          await t.ensureVisible(mode);
          await t.pump(const Duration(milliseconds: 150));
          await t.tap(mode);
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.byKey(const Key('hub-mode-play')));
          await _until(t, find.byType(ChampionshipBoard));
          await t.pump(const Duration(milliseconds: 400));
        }

        await open();
        final puzzle = banks[kind]!.first;
        final solution = puzzle.solve().single;
        final blank = puzzle.givens.indexOf(0);
        final cell = find.byKey(Key('championship-cell-$blank'));
        Finder hudValue(String item, String value) => find.descendant(
          of: find.byKey(Key('championship-hud-$item')),
          matching: find.text(value),
        );
        expect(hudValue('level', '1/${banks[kind]!.length}'), findsOneWidget);
        expect(hudValue('progress', '0/1'), findsOneWidget);
        expect(hudValue('stars', '0/3'), findsOneWidget);
        expect(
          t.getBottomLeft(find.byKey(const Key('championship-hud-level'))).dy,
          lessThan(t.getTopLeft(find.byKey(const Key('game-field'))).dy),
        );
        if (kind == ChampionshipVariant.linked) {
          expect(
            t.widget<ChampionshipBoard>(find.byType(ChampionshipBoard)).grid,
            blank ~/ 36,
          );
        }
        final store = SharedLevelStore(state);
        expect(await store.readStars(kind.gameId), isEmpty);
        await t.tap(cell);
        await t.tap(find.byKey(Key('digit${solution[blank] == 1 ? 2 : 1}')));
        await t.pump();
        expect(await store.readStars(kind.gameId), isEmpty);
        expect(hudValue('progress', '1/1'), findsOneWidget);
        expect(hudValue('stars', '0/3'), findsOneWidget);
        await t.tap(find.byKey(const Key('championship-undo')));
        await t.pump();
        expect(hudValue('progress', '0/1'), findsOneWidget);
        await t.tap(find.byKey(const Key('championship-pencil')));
        await t.pump();
        await t.tap(find.byKey(Key('digit${solution[blank]}')));
        await t.pump();
        final board = t.widget<ChampionshipBoard>(
          find.byType(ChampionshipBoard),
        );
        expect(board.notes[blank], 1 << (solution[blank] - 1));
        final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
        navigator.pop();
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await _until(t, find.byKey(ValueKey('hub-mode-${kind.route}')));
        await open();
        expect(
          t
              .widget<ChampionshipBoard>(find.byType(ChampionshipBoard))
              .notes[blank],
          board.notes[blank],
        );
        t.view.physicalSize = const Size(640, 360);
        await t.pump();
        expect(
          t.widget<ChampionshipBoard>(find.byType(ChampionshipBoard)).selected,
          blank,
        );
        t.view.physicalSize = const Size(360, 640);
        await t.pump();
        await t.tap(find.byKey(const Key('championship-pencil')));
        await t.pump();
        await t.tap(find.byKey(Key('digit${solution[blank]}')));
        await _until(t, find.byType(LevelResult));
        expect(hudValue('level', '1/${banks[kind]!.length}'), findsOneWidget);
        expect(hudValue('progress', '1/1'), findsOneWidget);
        expect(hudValue('stars', '3/3'), findsOneWidget);
        expect(await store.readStars(kind.gameId), {1: 3});
        expect(await store.readInt('${kind.gameId}.level'), 2);
        expect(t.takeException(), isNull);
      },
    );
  }
}

Future<void> _until(WidgetTester t, Finder finder) async {
  for (var attempt = 0; attempt < 45; attempt++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsWidgets);
}

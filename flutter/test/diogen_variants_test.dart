import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/modal_catalog.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/grid_puzzles.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/rules.dart';
import 'package:psygames_flutter/games/unified_trail/playlist.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'hybrid_overlay_route_repro_test.dart'
    show FakeWebViewPlatform, resetHarnessSingletons;
import 'support/sudoku_hub.dart';

const tentsAnswer = {1, 8, 10, 17, 19, 20};
const mineAnswer = {9: 2, 10: 1, 14: 2, 15: 1};
const magnetMates = [1, 0, 3, 2, 8, 6, 5, 11, 4, 10, 9, 7, 13, 12, 15, 14];
const magnetPoles = [0, 0, 2, 1, 0, 2, 1, 2, 0, 0, 0, 1, 1, 2, 1, 2];
const mazeAnswer = {0, 6, 12, 29, 35};

Iterable<List<int>> choose(List<int> cells, int count, [int first = 0]) sync* {
  if (count == 0) {
    yield [];
    return;
  }
  for (var i = first; i <= cells.length - count; i++) {
    for (final tail in choose(cells, count - 1, i + 1)) {
      yield [cells[i], ...tail];
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
  });

  test(
    'Tents uses diagonal tree assignment, no adjacent tents, unique board',
    () {
      final available = {
        for (final tree in tentPairs.trees)
          ...adjacent(tree, 5, diagonal: true),
      }.difference(tentPairs.trees).toList()..sort();
      final answers = [
        for (final placed in choose(available, 6))
          if (tentPairs.won([
            for (var i = 0; i < 25; i++) placed.contains(i) ? 1 : 0,
          ]))
            placed.toSet(),
      ];
      expect(answers, [tentsAnswer]);
      expect(adjacent(19, 5), isNot(contains(13)));
      expect(adjacent(19, 5, diagonal: true), contains(13));
      expect(
        tentPairs.won([for (var i = 0; i < 25; i++) i == 2 ? 1 : 0]),
        isFalse,
      );
    },
  );

  test('colored Mines distinguishes both mine types and has one solution', () {
    final open = [
      for (var i = 0; i < 16; i++)
        if (!coloredMines.clues.containsKey(i)) i,
    ];
    final solutions = <List<int>>[];
    final board = List<int>.filled(16, 0);
    void scan(int next) {
      if (next == open.length) {
        if (coloredMines.won(board)) solutions.add([...board]);
        return;
      }
      for (var v = 0; v <= 2; v++) {
        board[open[next]] = v;
        scan(next + 1);
      }
    }

    scan(0);
    expect(solutions, [
      [for (var i = 0; i < 16; i++) mineAnswer[i] ?? 0],
    ]);
    expect(coloredMines.won([...solutions.single]..[9] = 1), isFalse);
  });

  test(
    'magnets require exact pairing of strip neighbors and a unique result',
    () {
      expect(stripMagnets.won(magnetPoles, magnetMates), isTrue);
      expect(stripMagnets.won(magnetPoles, [...magnetMates]..[0] = 4), isFalse);
      expect(stripMagnets.canPair(1, 5), isFalse);
      final solutions = <(List<int>, List<int>)>[];
      final poles = List<int>.filled(16, -1);
      final mates = List<int>.filled(16, -1);
      void scan() {
        final i = mates.indexOf(-1);
        if (i < 0) {
          if (stripMagnets.won(poles, mates)) {
            solutions.add(([...poles], [...mates]));
          }
          return;
        }
        for (final j in adjacent(i, 4)) {
          if (mates[j] >= 0 || !stripMagnets.canPair(i, j)) continue;
          mates[i] = j;
          mates[j] = i;
          for (final (a, b) in [(0, 0), (1, 2), (2, 1)]) {
            if ((i == stripMagnets.givenNeutral && a != 0) ||
                (j == stripMagnets.givenNeutral && b != 0)) {
              continue;
            }
            poles[i] = a;
            poles[j] = b;
            scan();
          }
          mates[i] = -1;
          mates[j] = -1;
        }
      }

      scan();
      expect(solutions, hasLength(1));
      expect(solutions.single.$1, magnetPoles);
      expect(solutions.single.$2, magnetMates);
    },
  );

  test('numeric modes use their rules and the shared uniqueness solver', () {
    expect(visibleCount([2, 5, 3, 4, 1]), 2);
    expect(visibleProduct([2, 5, 3, 4, 1]), 10);
    expect(towersProductLineOk([2, 0, 0, 0, 0], 15), isFalse);
    expect(towersProductLineOk([2, 0, 0, 0, 0], 10), isTrue);
    for (final numbers in [multipliedTowers, countingCircles]) {
      final rows = numbers.solutions.take(2).single;
      expect(numbers.won(rows.expand((row) => row).toList()), isTrue);
    }
    expect(solveGrids(countingCircles.puzzle, 6, 2, 3).take(2), hasLength(2));
    expect(
      countingCirclesOk(
        [
          [2, 1],
          [1, 2],
        ],
        [0],
      ),
      isFalse,
    );
    expect(
      countingCirclesOk(
        [
          [2, 1],
          [1, 2],
        ],
        [0, 3],
      ),
      isTrue,
    );
  });

  test('robot loops through commands with blocked moves and calculator uses fixed wiring', () {
    final path = robotBoards.first.run([0, 1]);
    expect(path[1], path.first);
    expect(path.last, robotBoards.first.finish);
    expect(robotBoards.last.run([0, 0, 2, 1]).last, robotBoards.last.finish);
    expect(robotBoards.first.run([0]).last, isNot(robotBoards.first.finish));
    expect(calculators.first.won([15, 80, 1200]), isFalse);
    expect(
      [for (final game in calculators) game.solutions().single],
      [
        [80, 15, 1200],
        [65, 86, 5590],
        [75, 57, 4275],
      ],
    );
  });

  test('maze shortest route uses exact 3-D poses; longest feasible route is verified', () {
    expect(rollingMaze.shortestPath({})!.length - 1, 8);
    final path = rollingMaze.shortestPath(mazeAnswer)!;
    expect(path.length - 1, mazeTarget);
    expect(path.last.toSet(), rollingMaze.finish.toSet());
    expect(path.any((pose) => pose.any((v) => v.z > 0)), isTrue);
    expect(path.every((pose) => pose.toSet().length == 5), isTrue);
    expect(rollingMaze.shortestPath({rollingMaze.blockedCells.first}), isNull);
    final available = [
      for (var i = 0; i < rollingMaze.size * rollingMaze.size; i++)
        if (!rollingMaze.blockedCells.contains(i)) i,
    ];
    for (final placement in choose(available, 5)) {
      final length =
          (rollingMaze.shortestPath(placement.toSet())?.length ?? 0) - 1;
      expect(length, lessThanOrEqualTo(mazeTarget));
    }
  });

  test(
    'real aliases select existing games, and new rules have their own entries',
    () async {
      final catalog = await Catalog.load();
      for (final text in ['мася', 'МАСЮ', 'Masyu', 'Pearl', ' Pearl–Loop ']) {
        expect(catalog.find(text, null).map((e) => e.route), [
          '/games/puzzles?mode=Pearl',
        ]);
      }
      expect(
        catalog.find('Сапер', null).first.route,
        '/games/puzzles?mode=Mines',
      );
      expect(
        catalog.find('Towers', null).first.route,
        '/games/sudoku?mode=towers',
      );
      expect(
        catalog.find('счётные круги', null).first.route,
        DiogenGame.circles.route,
      );
      expect(
        catalog.find('небоскрёбы с произведением', null).first.route,
        DiogenGame.towerProduct.route,
      );
      for (final alias in [
        '15-puzzle',
        'Rolling Cube',
        'Map Colouring',
        'Light Up',
      ]) {
        expect(catalog.find(alias, null), isNotEmpty);
      }
      expect(
        catalog.entries.where((e) => e.route == '/games/puzzles?mode=Pearl'),
        hasLength(1),
      );
    },
  );

  test(
    'Diogen boards are in the unified trail and in their respective hubs',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final routes = DiogenGame.values.map((game) => game.route).toSet();
      expect(
        buildUnifiedPlaylist(await HubCardRoster.loadCatalog())
            .map((entry) => entry.route)
            .toSet()
            .intersection(routes),
        routes,
      );
      for (final hub in ['sudoku', 'counting', 'spatial']) {
        final roster = await HubTrailRoster.forHub(
          state: state,
          hubRoute: '/games/$hub-hub',
          trailRoute: '/games/$hub-trail',
          additional: hub == 'sudoku' ? const [classicalSudokuCard] : const [],
        );
        expect(
          roster.routes.intersection(routes),
          switch (hub) {
            'spatial' => {DiogenGame.robot.route, DiogenGame.rollingMaze.route},
            'counting' => {DiogenGame.coloredMines.route, DiogenGame.calculator.route},
            _ => {
              DiogenGame.circles.route,
              for (final game in DiogenGame.values)
                if (game.parent != null && game != DiogenGame.coloredMines)
                  game.route,
            },
          },
        );
      }
    },
  );

  for (final game in [DiogenGame.robot, DiogenGame.rollingMaze]) {
    testWidgets('${game.slug}: guest win leaves personal draft and stars alone', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final resume = ResumeStore(state, game.gameId, 1);
      await resume.save({'level': 1, 'checked': true, 'preserve': true});
      final draft = resume.peek();
      final levels = SharedLevelStore(state);
      await levels.writeStars(game.gameId, {1: 1});
      final outcomes = <(bool, bool, int?)>[];
      GamePreset.set({
        'auto': '1',
        'lvl': '1',
        'ladderGame': 'spatial_trail',
        'ladderRun': game.slug,
      });
      LevelLadder.newScreen();
      LevelLadder.onOutcome = (won, lesson) {
        outcomes.add((won, lesson, LevelLadder.reportingOutcome?.stars));
      };
      addTearDown(() {
        LevelLadder.onOutcome = null;
        GamePreset.clear();
        LevelLadder.newScreen();
      });
      await tester.pumpWidget(
        MaterialApp(home: DiogenScreen(state: state, game: game)),
      );
      await tester.pumpAndSettle();
      await play(tester, game, firstPart: true);
      await play(tester, game, firstPart: false);
      await tester.pumpAndSettle();
      expect(outcomes, [(true, false, 3)]);
      expect(resume.peek(), draft);
      expect(await levels.readStars(game.gameId), {1: 1});
      expect(find.byKey(const Key('diogen-next')), findsNothing);
    });
  }

  test('minimax uses only interior extrema and undirected lines enforce their rules', () {
    expect(towersExtremaOk([4, 5, 1, 3, 2], 2, 1), isTrue);
    // The source diagram's emphasized row has 2 peaks and 1 valley.
    // Counting record heights from the two ends would give 2 and 3.
    expect(towersExtremaOk([4, 5, 1, 3, 2], 2, 3), isFalse);
    // The rising seven-cell row in the source solution has two zero clues.
    expect(towersExtremaOk([1, 2, 3, 4, 5, 6, 7], 0, 0), isTrue);
    expect(towersExtremaOk([1, 2, 3, 4, 5, 6, 7], 0, 1), isFalse);
    expect(towersExtremaOk([1, 2, 3, 4, 5, 6, 7], 1, 0), isFalse);
    expect(towersExtremaOk([5, 4, 3, 2, 1], 0, 0), isTrue);
    expect(towersExtremaOk([1, 0, 3, 4, 5], 2, 2), isFalse);
    expect(creaseLineOk([2, 4, 5]), isTrue);
    expect(creaseLineOk([5, 4, 2]), isTrue);
    expect(creaseLineOk([2, 0, 3]), isFalse);
    expect(creaseLineOk([2, 5, 4]), isFalse);
    expect(alternatingStripeOk([2, 5, 1, 4]), isTrue);
    expect(alternatingStripeOk([2, 5, 2, 4]), isFalse);
    expect(alternatingStripeOk([1, 2, 3, 4]), isFalse);
    for (final board in [minimaxTowers, creasingSudoku, stripedSudoku]) {
      final solved = board.solutions.take(2).single.expand((r) => r).toList();
      expect(board.won(solved), isTrue);
    }
  });

  test(
    'the four WSC boards have one solution under their actual published rules',
    () {
      for (final board in [
        flameSudoku,
        pinocchioSudoku,
        cloneSudoku,
        antiCloneSudoku,
      ]) {
        final solved = board.solutions.take(2).single.expand((r) => r).toList();
        expect(board.won(solved), isTrue);
        expect(solveGrids(board.puzzle, 9, 3, 3).take(2), hasLength(2));
      }
      expect(
        flamePathOk(
          [
            [2, 1],
            [1, 2],
          ],
          {1},
        ),
        isFalse,
      );
      expect(
        flamePathOk(
          [
            [2, 0],
            [1, 2],
          ],
          {1},
        ),
        isTrue,
      );
      expect(
        pinocchioOk(
          [
            [1, 2],
            [3, 4],
          ],
          {0: 1, 1: 2},
        ),
        isFalse,
      );
      expect(
        pinocchioOk(
          [
            [1, 2],
            [3, 4],
          ],
          {0: 2, 1: 2},
        ),
        isTrue,
      );
      expect(
        pinocchioOk(
          [
            [1, 2],
            [3, 4],
          ],
          {0: 2, 1: 1},
        ),
        isFalse,
      );
      for (final forbidden in [1, 5, 9]) {
        expect(
          flamePathOk([[2, forbidden], [forbidden, 3]], {1, 5, 9}),
          isFalse,
          reason: 'Only diagonal corners would be reachable with $forbidden blocked',
        );
      }
      expect(flamePathOk([[2, 4], [5, 3]], {1, 5, 9}), isTrue);
      expect(clonePairsOk([[4, 4], [6, 4]], [(0, 1)], true), isFalse);
      expect(clonePairsOk([[4, 7], [6, 4]], [(0, 1)], true), isFalse);
      expect(clonePairsOk([[4, 6], [6, 4]], [(0, 1), (2, 3)], true), isTrue);
      // Comparing equal digits as for ordinary clones cannot satisfy Anti Clone.
      expect(clonePairsOk([[4, 6], [6, 4]], [(0, 3), (1, 2)], true), isFalse);
      expect(
        clonePairsOk(
          [
            [4, 6],
            [6, 4],
          ],
          [(0, 3)],
          false,
        ),
        isTrue,
      );
      expect(
        clonePairsOk(
          [
            [4, 6],
            [6, 4],
          ],
          [(0, 1)],
          true,
        ),
        isTrue,
      );
      expect(
        clonePairsOk(
          [
            [4, 6],
            [6, 4],
          ],
          [(0, 1)],
          false,
        ),
        isFalse,
      );
    },
  );

  for (final game in DiogenGame.values) {
    testWidgets('${game.slug}: hub, rules, save, restore, win and stars', (
      t,
    ) async {
      final hub = switch (game) {
        DiogenGame.robot || DiogenGame.rollingMaze => '/games/spatial-hub',
        DiogenGame.coloredMines ||
        DiogenGame.calculator => '/games/counting-hub',
        _ => '/games/sudoku-hub',
      };
      final parent =
          [DiogenGame.towerProduct, DiogenGame.minimax].contains(game)
          ? '/games/sudoku?mode=towers'
          : game.parent;
      final resumeRules = [hub, game.route, ?parent];
      resetHarnessSingletons();
      SharedPreferences.setMockInitialValues({
        'psygames_first_run_done': '1',
        for (final route in resumeRules) 'psygames_rules_seen_$route': '1',
        'psygames_puzzles_tents_level___shared__': '4',
        'psygames_puzzles_mines_level___shared__': '5',
        'psygames_puzzles_magnets_level___shared__': '6',
        'psygames_sudoku_towers_step___shared__': '7',
        'psygames_puzzles_towers_level___shared__': '8',
      });
      final state = await SharedState.open();
      final baseline = state.snapshot();
      final server = (await t.runAsync(AssetServer.start))!;
      addTearDown(server.stop);
      final web = FakeWebViewPlatform();
      WebViewPlatform.instance = web;
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = effects);
      await t.pumpWidget(
        MaterialApp(
          home: HybridApp(state: state, server: server),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      web.controllers.first.emit(SharedState.channel, {
        'op': 'route',
        'url': '${server.origin}$hub',
      });

      // Игра без родителя, но со своими режимами: карточка сначала спрашивает режим,
      // а после выхода развилка возвращает в тот же список.
      // В «Судоку» каждая игра лежит внутри карточки.
      final family = hubFamilies
          .where((family) => family.routes.contains(game.route))
          .firstOrNull;
      final inFamily = parent != null || (family?.routes.length ?? 1) > 1;
      final ownModes = !inFamily &&
          diogenModalModes.any((mode) => mode.parent == game.route);
      Future<void> open({bool returning = false}) async {
        if (!returning || (!inFamily && !ownModes)) {
          final card = find.byKey(ValueKey(
            'hub-card-${family?.routes.first ?? parent ?? game.route}',
          ));
          await until(t, card);
          await t.ensureVisible(card);
          await t.pump(const Duration(milliseconds: 350));
          await t.tap(card.hitTestable());
        }
        if (inFamily) {
          final mode = find.byKey(ValueKey('hub-mode-${game.route}'));
          await showHubMode(t, game.route);
          await until(t, mode);
          await t.ensureVisible(mode);
          await t.pump(const Duration(milliseconds: 200));
          await t.tap(mode.hitTestable());
          await t.pump(const Duration(milliseconds: 200));
          await tap(t, 'hub-mode-play');
        }
        if (ownModes) {
          await until(t, find.byKey(ValueKey('hub-mode-${game.route}')));
          await tap(t, 'hub-mode-play');
        }
        await until(t, find.byType(DiogenScreen));
        await t.pump(const Duration(milliseconds: 500));
        if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
          await tap(t, 'game-start');
          await t.pump(const Duration(milliseconds: 350));
        }
      }

      await open();
      final shell = find.byTooltip(L.t('btn_rules')).hitTestable();
      final help = find.byKey(const Key('game-help-menu')).hitTestable();
      if (help.evaluate().isNotEmpty) {
        await t.tap(help.first);
        await t.pump();
        await t.pump(const Duration(milliseconds: 450));
        await tap(t, 'game-rules');
      } else if (shell.evaluate().isNotEmpty) {
        await t.tap(shell.first);
      } else {
        final header = find.byIcon(Icons.school_outlined).hitTestable();
        await t.tap(header.first);
      }
      await until(t, find.byKey(const Key('game-rules')));
      expect(find.text(L.t(game.ruleKey)), findsOneWidget);
      await t.tap(find.text(L.t('btn_got_it')));
      await t.pump(const Duration(milliseconds: 350));

      await play(t, game, firstPart: true);
      final store = SharedLevelStore(state);
      final resume = ResumeStore(
        state,
        game.gameId,
        1,
        profile: state.activeProfile,
      );
      expect(await store.readStars(game.gameId), isEmpty);
      final saved = resume.peek();
      expect(saved, isNotNull);

      final navigator = t.state<NavigatorState>(find.byType(Navigator).first);
      navigator.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 750));
      await open(returning: true);
      expect(resume.peek(), saved);
      // The remaining user-facing moves require the restored first move.
      await play(t, game, firstPart: false);
      await until(t, find.byType(LevelResult));
      expect(await store.readStars(game.gameId), {1: 3});
      if (game == DiogenGame.robot ||
          game == DiogenGame.calculator ||
          game == DiogenGame.rollingMaze) {
        expect(await store.readInt('${game.gameId}.level'), 2);
        await t.pump(const Duration(seconds: 1));
        await tap(t, 'diogen-next');
        expect(resume.peek()?['level'], 2);
      }
      for (final entry in baseline.entries.where(
        (e) => e.key.endsWith('___shared__'),
      )) {
        expect(state.get(entry.key), entry.value, reason: entry.key);
      }
      expect(t.takeException(), isNull);
    });
  }
}

Future<void> until(WidgetTester t, Finder finder) async {
  for (var i = 0; i < 65; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 8)),
    );
    await t.pump(const Duration(milliseconds: 80));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsWidgets);
}

Future<void> tap(WidgetTester t, String key) async {
  final target = find.byKey(Key(key)).hitTestable();
  expect(target, findsOneWidget);
  await t.tap(target);
  await t.pump(const Duration(milliseconds: 60));
}

Future<void> play(
  WidgetTester t,
  DiogenGame game, {
  required bool firstPart,
}) async {
  Future<void> cell(int i) => tap(t, 'diogen-cell-$i');
  Future<void> mark(int i) => tap(t, 'diogen-mark-$i');
  switch (game) {
    case DiogenGame.tentPairs:
      for (final i in firstPart ? tentsAnswer.take(1) : tentsAnswer.skip(1)) {
        await cell(i);
      }
    case DiogenGame.coloredMines:
      for (final e
          in firstPart
              ? mineAnswer.entries.take(1)
              : mineAnswer.entries.skip(1)) {
        await mark(e.value);
        await cell(e.key);
      }
    case DiogenGame.stripMagnets:
      final pairs = [
        for (var i = 0; i < magnetMates.length; i++)
          if (magnetMates[i] > i) (i, magnetMates[i]),
      ];
      for (final (i, j) in firstPart ? pairs.take(1) : pairs.skip(1)) {
        await cell(i);
        await cell(j);
      }
      if (!firstPart) {
        for (final (i, pole) in magnetPoles.indexed) {
          if (i == stripMagnets.givenNeutral) continue;
          await mark(pole);
          await cell(i);
        }
      }
    case DiogenGame.robot:
      await tap(t, 'diogen-command-${firstPart ? 0 : 1}');
      if (!firstPart) {
        await tap(t, 'diogen-robot-run');
        await t.pump(const Duration(seconds: 4));
      }
    case DiogenGame.calculator:
      final inputs = firstPart ? [0] : [1, 2];
      for (final i in inputs) {
        await tap(t, 'diogen-calculator-row-$i');
        for (final digit in ['80', '15', '1200'][i].split('')) {
          await tap(t, 'digit$digit');
        }
      }
      await t.pump(const Duration(milliseconds: 400));
    case DiogenGame.rollingMaze:
      for (final i in firstPart ? mazeAnswer.take(1) : mazeAnswer.skip(1)) {
        await cell(i);
      }
    case DiogenGame.towerProduct ||
        DiogenGame.circles ||
        DiogenGame.minimax ||
        DiogenGame.creasing ||
        DiogenGame.stripe ||
        DiogenGame.flame ||
        DiogenGame.pinocchio ||
        DiogenGame.clone ||
        DiogenGame.antiClone:
      final model = switch (game) {
        DiogenGame.towerProduct => multipliedTowers,
        DiogenGame.minimax => minimaxTowers,
        DiogenGame.creasing => creasingSudoku,
        DiogenGame.stripe => stripedSudoku,
        DiogenGame.flame => flameSudoku,
        DiogenGame.pinocchio => pinocchioSudoku,
        DiogenGame.clone => cloneSudoku,
        DiogenGame.antiClone => antiCloneSudoku,
        _ => countingCircles,
      };
      final blanks = model.givens.indexed
          .where((e) => e.$2 == 0)
          .map((e) => e.$1);
      for (final i in firstPart ? blanks.take(1) : blanks.skip(1)) {
        final r = i ~/ model.n, c = i % model.n;
        await tap(t, 'cell_${r}_$c');
        await tap(t, 'digit${model.solution[r][c]}');
      }
  }
  if (!firstPart && game == DiogenGame.rollingMaze) {
    await tap(t, 'diogen-check');
  }
}

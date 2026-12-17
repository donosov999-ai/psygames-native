import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart' show LevelAwardStars, LevelSetupTrail, VictoryTrailTiming;
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/reward_effects.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _advance = Key('level-advance-trail');
const _captureDir = String.fromEnvironment('LEVEL_TRAIL_CAPTURE_DIR');

class _LocalHttp extends HttpOverrides {}

Future<void> _bindReviewChrome(WidgetTester t, SharedState state) async {
  if (_captureDir.isEmpty) return;
  final server = await AssetServer.start();
  final client = HttpOverrides.runWithHttpOverrides(
    HttpClient.new,
    _LocalHttp(),
  );
  client.idleTimeout = Duration.zero;
  final owner = Object();
  PetHost.bind(owner, state, server.origin, server.assetRevision);
  GameExit.feedback = () {};
  debugNetworkImageHttpClientProvider = () => client;
  addTearDown(() async {
    PetHost.unbind(owner);
    GameExit.feedback = null;
    debugNetworkImageHttpClientProvider = null;
    client.close(force: true);
    await server.stop();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await L.load('ru');
    await AssetManifest.loadFromAssetBundle(rootBundle);
    if (_captureDir.isNotEmpty) {
      final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader('MaterialIcons')..addFont(Future.value(icons))).load();
      final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (font.existsSync()) {
        final data = (await font.readAsBytes()).buffer.asByteData();
        for (final family in ['Roboto', '.SF Pro Text']) {
          await (FontLoader(family)..addFont(Future.value(data))).load();
        }
      }
    }
  });

  setUp(() {
    resetGameClock();
    LevelLadder.newScreen();
    GamePreset.clear();
    LevelResult.effects = true;
  });
  tearDown(() => LevelResult.effects = false);

  testWidgets('Кошки: реальная победа на 312×640, дальше видно без прокрутки', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(312, 640);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({'language': 'ru', uiTemplateKey: 'aurora_v1'});
    final state = (await t.runAsync(SharedState.open))!;
    final boundary = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appShellTheme(state, brightness: Brightness.light),
        home: AuroraGameScope(route: '/games/cats', child: CatsScreen(state: state)),
      ),
    ));
    final boardView = find.byType(CatsBoardView);
    await t.runAsync(() async {
      for (var i = 0; i < 50 && boardView.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump();
      }
    });
    final board = t.widget<CatsBoardView>(boardView).board;
    if (_captureDir.isNotEmpty) {
      await t.runAsync(() async {
        final context = t.element(boardView);
        await Future.wait([
          for (final cat in ['ginger', 'tuxedo', 'calico', 'lilac'])
            precacheImage(AssetImage('assets/cats/$cat.webp'), context),
        ]);
      });
    }
    for (final cell in board.solutionCells) {
      await t.longPress(find.byKey(Key('cell_${cell ~/ board.n}_${cell % board.n}')));
      await t.pump();
    }
    expect(find.byKey(const Key('level-victory-celebration')), findsOneWidget);
    expect(find.byType(LevelAwardStars), findsNothing);
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 20));
    await t.pump();
    expect(find.byKey(const Key('level-victory-celebration')), findsNothing);
    expect(t.widget<LevelAwardStars>(find.byType(LevelAwardStars)).earned, 3);
    final button = find.byKey(const Key('level-result-next'));
    final pause = find.byKey(const Key('game-pause'));
    expect(button.hitTestable(), findsOneWidget);
    expect(t.getRect(button).bottom, lessThan(t.getRect(pause).top));
    if (_captureDir.isNotEmpty) {
      // The capture loads real fonts. In the default harness (Ahem) or at
      // large text sizes, reviewing the board may scroll but actions may not.
      expect(t.getRect(boardView).bottom, lessThan(t.getRect(button).top));
      await t.runAsync(() async {
        final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 2);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory(_captureDir).create(recursive: true);
        await File('$_captureDir/cats-312-result.png').writeAsBytes(bytes.buffer.asUint8List());
        image.dispose();
      });
    }
    await t.tap(button);
    for (var i = 0; i < 12 && find.byKey(_advance).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(_advance), findsOneWidget);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    for (var i = 0; i < 25 && find.byKey(_advance).evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(milliseconds: 180));
    }
    expect(LevelLadder.current?.level, 2);
    expect(find.byKey(_advance), findsNothing);
    expect(t.takeException(), isNull);
  });

  test('games do not own the result celebration or level journey', () {
    final shellOnly = RegExp(
      r'\b(?:VictorySparks|presentLevelAdvance|presentLevelJourney)\s*\(',
    );
    final bypasses = Directory('lib/games')
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => shellOnly.hasMatch(file.readAsStringSync()))
        .map((file) => file.path)
        .toList();
    expect(bypasses, isEmpty);
  });

  for (final back in [false, true]) {
    testWidgets('saved board win shares celebration and journey; Back=$back', (
      t,
    ) async {
      final ladder = LevelLadder(
        gameId: 'legacy_board',
        store: MemoryLevelStore(),
        lastLevel: 4,
      );
      await ladder.load();
      final completed = <bool>[];
      late BuildContext board;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (context) {
          board = context;
          return const Text('board');
        })),
      ));

      expect(await LevelResult.presentSavedBoardWin(board, ladder, counted: true), isTrue);
      await t.pump();
      expect(find.byKey(const Key('level-victory-overlay')), findsNothing);
      final counted = await ladder.win(report: false, errors: 0);
      final pending = LevelResult.presentSavedBoardWin(board, ladder, counted: counted)
          .then(completed.add);
      await t.pump();
      expect(find.byType(LevelAwardStars), findsNothing);
      expect(find.byKey(const Key('level-result-sparks')), findsOneWidget);
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      expect(find.byType(LevelAwardStars), findsOneWidget);
      expect(find.byKey(const Key('level-result-sparks')), findsNothing);
      expect(find.byKey(_advance), findsNothing);
      expect(completed, isEmpty);
      for (var i = 0; i < 10 && find.byKey(_advance).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      final journey = find.byKey(_advance);
      expect(journey, findsOneWidget);
      expect(completed, isEmpty);

      if (back) {
        Navigator.of(t.element(journey)).pop();
        await t.pumpAndSettle();
        await t.pump(const Duration(seconds: 4));
        expect(completed, isEmpty);
        expect(find.byKey(const Key('level-victory-overlay')), findsOneWidget);
        expect(find.byKey(const Key('level-result-sparks')), findsNothing);
        await t.tap(find.byKey(const Key('level-result-next')));
      } else {
        for (var i = 0; i < 30 && completed.isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }
      await t.pumpAndSettle();
      await pending;
      expect(completed, [true]);
      expect(journey, findsNothing);
      expect(find.byKey(const Key('level-victory-overlay')), findsNothing);
      expect(await LevelResult.presentSavedBoardWin(board, ladder, counted: counted), isTrue);
      await t.pump();
      expect(find.byKey(const Key('level-victory-overlay')), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  for (final replay in [false, true]) {
    testWidgets('a saved ${replay ? 'replay' : 'last level'} celebrates without an unlock', (
      t,
    ) async {
      final ladder = LevelLadder(
        gameId: 'finite_board',
        store: MemoryLevelStore(),
        lastLevel: 4,
        maxLevel: 4,
      );
      await ladder.load();
      await ladder.setLevel(4);
      if (replay) await ladder.pick(2);
      final played = ladder.level;
      final counted = await ladder.win(report: false, stars: 2);
      expect(counted, isTrue);
      expect(ladder.lastUnlock, isNull);
      expect(ladder.best, 4);
      expect(ladder.level, 4);
      expect((await ladder.stars())[played], 2);
      late BuildContext board;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (context) {
          board = context;
          return const Text('board');
        })),
      ));

      final completed = <bool>[];
      final pending = LevelResult.presentSavedBoardWin(board, ladder, counted: counted)
          .then(completed.add);
      await t.pump();
      expect(find.byKey(const Key('level-result-sparks')), findsOneWidget);
      expect(find.byType(LevelAwardStars), findsNothing);
      await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
      await t.pump();
      expect(find.text(L.f('levelDone', {'n': '$played'})), findsOneWidget);
      final stars = find.byKey(const Key('level-result-stars'));
      expect(t.widget<LevelAwardStars>(stars).earned, 2);
      expect(find.byKey(const Key('level-result-sparks')), findsNothing);
      expect(find.byKey(const Key('level-result-open-map')), findsNothing);
      await t.pump(const Duration(seconds: 5));
      expect(find.byKey(_advance), findsNothing);
      expect(completed, isEmpty);
      final next = find.byKey(const Key('level-result-next'));
      expect(find.descendant(
        of: next,
        matching: find.text(L.t(replay ? 'exitConfirmStay' : 'retry')),
      ), findsOneWidget);
      await t.ensureVisible(next);
      await t.tap(next);
      await t.pumpAndSettle();
      await pending;
      expect(completed, [true]);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Leave on the completed board result closes the actual game', (
    t,
  ) async {
    final ladder = LevelLadder(
      gameId: 'finished_board',
      store: MemoryLevelStore(),
      maxLevel: 1,
    );
    await ladder.load();
    final counted = await ladder.win(report: false);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(
      navigatorKey: nav,
      home: const Scaffold(body: Text('hub')),
    ));
    late BuildContext board;
    nav.currentState!.push<void>(MaterialPageRoute(
      builder: (context) {
        board = context;
        return const Scaffold(body: Text('finished board'));
      },
    ));
    await t.pumpAndSettle();
    final pending = LevelResult.presentSavedBoardWin(board, ladder, counted: counted);
    await t.pumpAndSettle();
    final leave = find.byKey(const Key('level-result-leave'));
    await t.ensureVisible(leave);
    await t.tap(leave);
    await t.pumpAndSettle();
    expect(await pending, isFalse);
    expect(find.text('finished board'), findsNothing);
    expect(find.text('hub'), findsOneWidget);
    expect((await ladder.stars())[1], 3);
    expect(t.takeException(), isNull);
  });

  testWidgets('Судоку: победа на 92 → прежний босс → встреча → Мяудоку на 93', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    late ({int r, int c, int digit}) move;
    final state = (await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        'psygames_sudoku_level___shared__': '92',
        'psygames_sudoku_best___shared__': '92',
      });
      final state = await SharedState.open();
      final b = (await SudokuLevels.load()).boardAt(92, 0)!;
      final r = b.puzzle.indexWhere((row) => row.contains(0));
      final c = b.puzzle[r].indexOf(0);
      move = (r: r, c: c, digit: b.solution[r][c]);
      final grid = b.solution.map((row) => [...row]).toList();
      grid[r][c] = 0;
      await ResumeStore(state, sudokuGameId, sudokuResumeVersion).save(
        sudokuSnapshot(
          level: 92, road: 'normal', variant: b.variant, n: b.n, br: b.br, bc: b.bc,
          puzzle: b.puzzle, solution: b.solution, grid: grid,
          given: b.puzzle.map((row) => row.map((n) => n != 0).toList()).toList(),
          colors: List.generate(b.n, (_) => List.filled(b.n, 0)),
          marks: List.generate(b.n, (_) => List.filled(b.n, 0)),
          geometry: b.geometryJson, errors: 0, hintUses: 0, hintMax: 2,
          backtracks: 0, elapsed: 29, moves: const [],
        ),
      );
      await t.pumpWidget(MaterialApp(
        navigatorKey: nav,
        home: SudokuScreen(state: state, useAuthoredTrail: true),
      ));
      for (var i = 0; i < 80 && find.byKey(const Key('cell_0_0')).evaluate().isEmpty; i++) {
        await t.pump();
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      return state;
    }))!;
    expect(LevelLadder.current?.level, 92);
    await t.tap(find.byKey(Key('cell_${move.r}_${move.c}')));
    await t.pump();
    await t.tap(find.byKey(Key('digit${move.digit}')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 360));
    expect(find.byKey(const Key('boss-round')), findsOneWidget);
    expect(find.byKey(const Key('level-sector-greeting-93')), findsNothing);
    nav.currentState!.pop(false);
    await t.pump();
    final greeting = find.byKey(const Key('level-sector-greeting-93'));
    for (var i = 0; i < 50 && greeting.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(greeting, findsOneWidget);
    expect(find.byKey(const Key('level-sector-landmark-93')), findsOneWidget);
    expect(find.text('Дальше — Мяудоку'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ladderstep-game')), findsOneWidget);
    expect(find.text(L.t('catsTitle')), findsOneWidget);
    expect(state.get('psygames_sudoku_best___shared__'), '93');
    expect(t.takeException(), isNull);
  });

  testWidgets('Судоку: последний ход на 85 → звёзды → тропа → доска 86', (
    t,
  ) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final boundary = GlobalKey();
    Future<void> capture(String name) async {
      if (_captureDir.isEmpty) return;
      if (name.startsWith('sudoku-map')) {
        // Let the real asset decoders finish without advancing the fake clock.
        await t.runAsync(() async {
          for (var i = 0; i < 25; i++) {
            final sprite = find.byKey(const Key('level-map-synapse'));
            final frames = find.descendant(
              of: sprite,
              matching: find.byType(RawImage),
            );
            if (frames.evaluate().isNotEmpty &&
                t
                    .widgetList<RawImage>(frames)
                    .every((frame) => frame.image != null)) {
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await t.pump();
          }
          fail('Встроенные кадры Синапса не отрисовались');
        });
      }
      await t.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(_captureDir).create(recursive: true);
        await File('$_captureDir/$name.png')
            .writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
    }

    late ({int r, int c, int digit}) move;
    final state = (await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        uiTemplateKey: 'aurora_v1',
        'psygames_sudoku_level___shared__': '85',
        'psygames_sudoku_best___shared__': '85',
        'psygames_sudoku_stars___shared__': '{"83":2,"84":3}',
      });
      final state = await SharedState.open();
      final b = (await SudokuLevels.load()).boardAt(85, 0)!;
      final r = b.puzzle.indexWhere((row) => row.contains(0));
      final c = b.puzzle[r].indexOf(0);
      move = (r: r, c: c, digit: b.solution[r][c]);
      final grid = b.solution.map((row) => [...row]).toList();
      grid[r][c] = 0;
      await ResumeStore(state, sudokuGameId, sudokuResumeVersion).save(
        sudokuSnapshot(
          level: 85,
          road: 'normal',
          variant: b.variant,
          n: b.n,
          br: b.br,
          bc: b.bc,
          puzzle: b.puzzle,
          solution: b.solution,
          grid: grid,
          given: b.puzzle
              .map((row) => row.map((n) => n != 0).toList())
              .toList(),
          colors: List.generate(b.n, (_) => List.filled(b.n, 0)),
          marks: List.generate(b.n, (_) => List.filled(b.n, 0)),
          geometry: b.geometryJson,
          errors: 0,
          hintUses: 0,
          hintMax: 2,
          backtracks: 0,
          elapsed: 29,
          moves: const [],
        ),
      );
      return state;
    }))!;
    await t.runAsync(() async {
      await _bindReviewChrome(t, state);
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(state, brightness: Brightness.light),
            home: AuroraGameScope(
              route: '/games/sudoku',
              child: SudokuScreen(state: state, showLevelSetup: true),
            ),
          ),
        ),
      );
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 20));
        if (find
            .byKey(const Key('setup-level-stars-84'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      if (_captureDir.isNotEmpty) {
        for (var i = 0; i < 18; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 18));
          await t.pump(const Duration(milliseconds: 16));
        }
      }
    });
    expect(LevelLadder.current?.level, 85);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byKey(const Key('game-pause')), findsNothing);
    expect(find.byKey(const Key('cell_0_0')), findsNothing);
    expect(find.byKey(const Key('setup-level-stars-84')), findsOneWidget);
    await capture('sudoku-entry-levels');
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    expect(find.byKey(const Key('setup-level-trail')), findsNothing);
    expect(find.byKey(const Key('cell_0_0')), findsOneWidget);

    await t.tap(find.byKey(Key('cell_${move.r}_${move.c}')));
    await t.pump();
    await t.tap(find.byKey(Key('digit${move.digit}')));
    await t.pump();
    expect(LevelLadder.current?.lastUnlock, (from: 85, to: 86, stars: 3));
    final next = find.byKey(const Key('next'));
    expect(next, findsNothing, reason: 'салют ещё не является экраном итога');
    expect(find.byType(LevelAwardStars), findsNothing);
    expect(find.byKey(const Key('level-result-sparks')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 120));
    await capture('sudoku-85-celebration');
    await t.pump(const Duration(milliseconds: 380));
    final victory = find.byKey(const Key('level-victory-overlay'));
    expect(victory, findsOneWidget);
    expect(next.hitTestable(), findsOneWidget);
    expect(find.byType(LevelAwardStars), findsOneWidget);
    expect(find.byKey(const Key('level-result-sparks')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(LevelAwardStars),
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsNWidgets(3),
    );
    expect(t.getCenter(victory).dx, 195);
    await capture('sudoku-85-won');

    await t.pump(const Duration(milliseconds: 850));
    expect(victory, findsOneWidget, reason: 'результат и звёзды не должны мелькать');
    expect(find.byKey(_advance), findsNothing);
    await t.pump(const Duration(milliseconds: 320));
    await t.pump();
    await t.pump(const Duration(milliseconds: 640));
    final animation = find.byKey(_advance);
    expect(animation, findsOneWidget);
    expect(next, findsNothing);
    final marker = find.byKey(const Key('level-map-synapse'));
    expect(marker, findsOneWidget);
    // The standard cat is bundled independently of the web build.
    final frame0 = find.byKey(const ValueKey('level-map-synapse-frame-0'));
    expect(
      (t.widget<Image>(frame0).image as AssetImage).assetName,
      'assets/trail_cat/idle0.webp',
    );
    final destination = find.byKey(const Key('level-node-86'));
    expect(t.getSize(destination).width, 58);
    final markerStart = t.getCenter(marker);
    final stars = find.byKey(const Key('level-stars-85'));
    expect(
      find.descendant(of: stars, matching: find.byIcon(Icons.star_rounded)),
      findsNWidgets(3),
    );
    await capture('sudoku-map-start-85');
    await t.pump(const Duration(milliseconds: 80));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(t.getCenter(marker).dx, isNot(closeTo(markerStart.dx, 1)));
    await capture('sudoku-map-walking-85-to-86');
    await t.pump(const Duration(milliseconds: 780));
    await t.pump();
    expect(t.getSize(destination).width, 72);
    expect(
      t.getCenter(marker).dx,
      closeTo(t.getCenter(destination).dx - 63, 1),
    );
    expect(t.getCenter(marker).dy, closeTo(t.getCenter(destination).dy - 8, 2));
    expect(LevelLadder.current?.level, 86);
    await capture('sudoku-map-arrival-86');
    await t.pump(const Duration(seconds: 1));
    expect(animation, findsOneWidget, reason: 'новый уровень остаётся виден после прибытия');
    expect(t.getSize(destination).width, 72);
    await t.runAsync(() async {
      await t.pump(const Duration(milliseconds: 450));
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 25));
        if (animation.evaluate().isEmpty &&
            find.byKey(const Key('digit1')).evaluate().isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    expect(animation, findsNothing);
    expect(next, findsNothing);
    expect(find.byKey(const Key('digit1')), findsOneWidget);
    expect(state.get('psygames_sudoku_level___shared__'), '86');
    await capture('sudoku-board-86');
    debugNetworkImageHttpClientProvider = null;
  });

  testWidgets('входной экран: звёзды, локальный выбор и кнопка старта', (
    t,
  ) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const personalKey = 'psygames_sudoku_level___shared__';
    const resumeKey = 'psygames_resume_sudoku___shared__';
    // The replay must not change or delete the saved main game. It is never
    // loaded here; its contents are not part of the replay.
    const mainGame = '{"v":4,"state":{"level":86}}';
    SharedPreferences.setMockInitialValues({
      uiTemplateKey: 'aurora_v1',
      personalKey: '86',
      resumeKey: mainGame,
      'psygames_sudoku_stars___shared__': '{"84":2,"85":3}',
    });
    final state = await SharedState.open();
    await t.runAsync(() async {
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, brightness: Brightness.light),
          home: SudokuScreen(state: state, showLevelSetup: true),
        ),
      );
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 20));
        if (find
            .byKey(const Key('setup-level-stars-85'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    final stars = find.byKey(const Key('setup-level-stars-85'));
    final preview = find.byKey(const Key('sudoku-setup-preview'));
    final trail = find.byType(LevelSetupTrail);
    final difficulty = find.byType(ChoiceChip).first;
    expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
    expect(t.getBottomLeft(trail).dy, lessThan(t.getTopLeft(difficulty).dy));
    expect(
      find.descendant(of: stars, matching: find.byIcon(Icons.star_rounded)),
      findsNWidgets(3),
    );
    await t.tap(find.byKey(const Key('level-node-87')));
    expect(LevelLadder.current?.level, 86);
    await t.tap(find.byKey(const Key('level-node-85')));
    await t.pump();
    expect(
      LevelLadder.current?.level,
      86,
      reason: 'выбор не меняет сохранение до старта',
    );
    expect(find.byKey(const Key('cell_0_0')), findsNothing);
    await t.tap(find.byKey(const Key('game-start')));
    await t.pump();
    expect(LevelLadder.current?.level, 85);
    expect(find.byKey(const Key('cell_0_0')), findsOneWidget);
    expect(state.get(personalKey), '86');
    expect(state.get(resumeKey), mainGame);
  });

  for (final (description, game, replay, cap) in [
    ('переигровка', 'sudoku', true, 100),
    ('последняя ступень', 'math_sprint', false, 85),
  ]) {
    testWidgets('$description: нет автоматического перехода и ложной разблокировки', (t) async {
      final ladder = LevelLadder(
        gameId: game,
        store: MemoryLevelStore(),
        maxLevel: cap,
        lastLevel: cap,
      );
      await ladder.load();
      await ladder.setLevel(85);
      if (replay) await ladder.pick(84);
      final level = ladder.level;
      await ladder.win(report: false);
      var advances = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LevelResult.adapt(
              LevelOutcomeAdapter(
                passed: true,
                playedLevel: level,
                advanceLadder: ladder,
                playNext: () => advances++,
                layout: GameOutcomeLayout.inline,
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 5));
      expect(advances, 0);
      expect(find.byKey(_advance), findsNothing);
      await t.tap(find.byKey(const Key('level-result-next')));
      await t.pump();
      expect(advances, 1);
      expect(find.byKey(_advance), findsNothing);
    });
  }

  testWidgets('a finite legacy save uses the same Synapse journey once', (t) async {
    final oldAuto = LevelResult.autoAdvance;
    LevelResult.autoAdvance = true;
    addTearDown(() => LevelResult.autoAdvance = oldAuto);
    var started = 0;
    await t.pumpWidget(MaterialApp(
      home: GameShell(
        title: 'Kids',
        levelMap: false,
        field: (_, h) => SizedBox(
          height: h,
          child: LevelResult.adapt(LevelOutcomeAdapter(
            passed: true,
            playedLevel: 1,
            recordedJourney: const RecordedLevelJourney(
              from: 1, to: 2, last: 5, earnedStars: 3, stars: {1: 3},
            ),
            playNext: () => started++,
          )),
        ),
      ),
    ));
    expect(find.byKey(const Key('level-result-countdown')), findsNothing);
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
    await t.pump();
    expect(find.byKey(const Key('level-result-countdown')), findsOneWidget);
    await t.pump(VictoryTrailTiming.result - VictoryTrailTiming.celebration -
        const Duration(milliseconds: 50));
    expect(find.byKey(_advance), findsNothing);
    expect(started, 0);
    await t.pump(const Duration(milliseconds: 100));
    await t.pumpAndSettle();
    expect(find.byKey(_advance), findsOneWidget);
    expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
    expect(started, 0);
    // Each beat starts from a rendered frame of its own. A large single pump
    // can elapse before the camera's first tick and not advance the walk.
    for (var i = 0; i < 22 && started == 0; i++) {
      await t.pump(const Duration(milliseconds: 180));
    }
    await t.pumpAndSettle();
    expect(started, 1);
    expect(find.byKey(_advance), findsNothing);
    await t.pump(const Duration(seconds: 4));
    expect(started, 1);
  });

  testWidgets('a pending round becomes a timed journey only after its own saved win', (t) async {
    final oldAuto = LevelResult.autoAdvance;
    LevelResult.autoAdvance = true;
    addTearDown(() => LevelResult.autoAdvance = oldAuto);
    final ladder = LevelLadder(gameId: 'pending_memory', store: MemoryLevelStore(), lastLevel: 5);
    await ladder.load();
    var started = 0;
    final committed = ValueNotifier(false);
    addTearDown(committed.dispose);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: ValueListenableBuilder<bool>(
        valueListenable: committed,
        builder: (_, ready, _) => LevelResult.rankedRound(
          passed: true,
          playedLevel: 1,
          ladder: ladder,
          countedWin: ready,
          settled: ready,
          next: () => started++,
        ),
      )),
    ));
    await t.pump(const Duration(seconds: 4));
    expect(find.text(L.f('levelDone', {'n': '1'})), findsNothing);
    expect(find.byKey(const Key('level-result-next')), findsNothing);
    expect(started, 0);
    await ladder.win(report: false);
    committed.value = true;
    await t.pump();
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
    await t.pump();
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    await t.pump(VictoryTrailTiming.result - VictoryTrailTiming.celebration -
        const Duration(milliseconds: 50));
    expect(find.byKey(_advance), findsNothing);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    expect(find.byKey(_advance), findsOneWidget);
    expect(started, 0);
    Navigator.of(t.element(find.byKey(_advance))).pop();
    await t.pumpAndSettle();
    expect(find.byKey(_advance), findsNothing);
    expect(started, 0, reason: 'Back cancels the just-opened journey');
  });

  for (final layout in GameOutcomeLayout.values) {
    testWidgets('общая карта вне Судоку: $layout, без автозапуска в фоне', (
      t,
    ) async {
      final ladder = LevelLadder(
        gameId: 'math_sprint',
        store: MemoryLevelStore(),
        lastLevel: 100,
      );
      await ladder.load();
      await ladder.setLevel(10);
      await ladder.win(report: false);
      var advances = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: LevelResult.adapt(
              LevelOutcomeAdapter(
                passed: true,
                playedLevel: 10,
                advanceLadder: ladder,
                playNext: () => advances++,
                auto: false,
                layout: layout,
              ),
            ),
          ),
        ),
      );
      if (layout == GameOutcomeLayout.inline) {
        await t.pump(VictoryTrailTiming.result + const Duration(milliseconds: 50));
      } else {
        await t.pump(const Duration(seconds: 2));
        expect(find.byKey(_advance), findsNothing);
        await t.tap(find.byKey(const Key('level-result-next')));
      }
      await t.pump();
      expect(find.byKey(_advance), findsOneWidget);
      expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      addTearDown(
        () =>
            t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
      );
      await t.pump(VictoryTrailTiming.destination + const Duration(milliseconds: 50));
      expect(
        advances,
        0,
        reason: 'до возврата в приложение партия не стартует',
      );
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.byKey(_advance), findsOneWidget,
          reason: 'arrival remains visible after foregrounding');
      expect(advances, 0);
      await t.pump(VictoryTrailTiming.destination + const Duration(milliseconds: 50));
      await t.pumpAndSettle();
      expect(advances, 1);
      expect(find.byKey(_advance), findsNothing);
    });
  }

  testWidgets('Synapse and the camera pause mid-walk in the background', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final ladder = LevelLadder(
      gameId: 'foreground_journey',
      store: MemoryLevelStore(),
      lastLevel: 20,
    );
    await ladder.load();
    await ladder.setLevel(10);
    await ladder.win(report: false, stars: 3);
    var started = 0;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: LevelResult.adapt(
        LevelOutcomeAdapter(
          passed: true,
          playedLevel: 10,
          advanceLadder: ladder,
          playNext: () => started++,
        ),
      )),
    ));
    await t.pump(VictoryTrailTiming.celebration + const Duration(milliseconds: 1));
    await t.pump();
    await t.tap(find.byKey(const Key('level-result-next')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    final marker = find.byKey(const Key('level-map-synapse'));
    final origin = find.byKey(const Key('level-node-10'));
    final destination = find.byKey(const Key('level-node-11'));
    final firstNodePosition = t.getCenter(origin);
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    await t.pump(const Duration(milliseconds: 475));
    final inFlight = t.getCenter(marker);
    final scrolled = t.getCenter(origin);
    expect(scrolled, isNot(firstNodePosition));

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    addTearDown(() =>
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await t.pump(const Duration(seconds: 8));
    expect(started, 0);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(t.getCenter(marker), inFlight);
    expect(t.getCenter(origin), scrolled);
    expect(find.byKey(const Key('level-stars-10')), findsOneWidget);

    await t.pump(VictoryTrailTiming.walk);
    expect((t.getCenter(marker).dy - t.getCenter(destination).dy).abs(), lessThan(18));
    expect(started, 0, reason: 'the destination holds after arriving');
    await t.pump(VictoryTrailTiming.destination + const Duration(milliseconds: 50));
    await t.pumpAndSettle();
    expect(started, 1);
    await t.pump(const Duration(seconds: 4));
    expect(started, 1);
    expect(await ladder.stars(), {10: 3});
  });

  testWidgets('уменьшение движения: Синапс сразу у 86, звёзды остаются', (
    t,
  ) async {
    final ladder = LevelLadder(
      gameId: 'sudoku',
      store: MemoryLevelStore(),
      lastLevel: 100,
    );
    await ladder.load();
    await ladder.setLevel(85);
    await ladder.win(report: false, errors: 1);
    var advances = 0;
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: LevelResult.adapt(
            LevelOutcomeAdapter(
              passed: true,
              playedLevel: 85,
              auto: false,
              playNext: () => advances++,
              layout: GameOutcomeLayout.inline,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(VictorySparks), findsNothing);
    await t.pump(VictoryTrailTiming.result + const Duration(milliseconds: 50));
    await t.pump();
    expect(find.byKey(_advance), findsOneWidget);
    final marker = find.byKey(const Key('level-map-synapse'));
    final destination = find.byKey(const Key('level-node-86'));
    final starPath = find.byKey(const Key('level-stars-85'));
    expect(t.getSize(destination).width, 72);
    expect(
      t.getCenter(marker).dx,
      closeTo(t.getCenter(destination).dx - 63, 1),
    );
    expect(t.getCenter(marker).dy, closeTo(t.getCenter(destination).dy - 8, 2));
    expect(
      find.descendant(of: starPath, matching: find.byIcon(Icons.star_rounded)),
      findsNWidgets(ladder.lastUnlock!.stars),
    );
    final before = t.getCenter(marker);
    await t.pump(const Duration(seconds: 1));
    expect(t.getCenter(marker), before);
    expect(advances, 0);
    await t.pump(const Duration(milliseconds: 425));
    await t.pumpAndSettle();
    expect(find.byKey(_advance), findsNothing);
    expect(advances, 1);
  });

  testWidgets(
    'Назад с тропы не запускает 86; ручной повтор запускает только выбранный',
    (t) async {
      final ladder = LevelLadder(
        gameId: 'sudoku',
        store: MemoryLevelStore(),
        lastLevel: 100,
      );
      await ladder.load();
      await ladder.setLevel(85);
      await ladder.win(report: false, errors: 0);
      var advances = 0;
      final replays = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: GameShell(
            title: 'Sudoku',
            playLevel: (level) async => replays.add(level),
            field: (_, _) => LevelResult.adapt(
              LevelOutcomeAdapter(
                passed: true,
                playedLevel: 85,
                auto: false,
                playNext: () => advances++,
                layout: GameOutcomeLayout.inline,
              ),
            ),
          ),
        ),
      );
      await t.pump(VictoryTrailTiming.result + const Duration(milliseconds: 50));
      await t.pumpAndSettle();
      final back = find.byTooltip(L.t('back'));
      expect(find.byKey(_advance), findsOneWidget);
      expect(back, findsOneWidget);
      await t.tap(back);
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 3));
      expect(find.byKey(_advance), findsNothing);
      expect(advances, 0);
      expect(replays, isEmpty);
      final open = find.byKey(const Key('level-result-open-map'));
      expect(open, findsOneWidget);
      await t.tap(open);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('level-node-85')));
      await t.pumpAndSettle();
      expect(replays, [85]);
      expect(advances, 0);
      expect(ladder.best, 86);
      expect((await ladder.stars())[85], 3);
    },
  );

  testWidgets('босс поверх победы: ждём возврата и берём лестницу Судоку', (
    t,
  ) async {
    final main = LevelLadder(
      gameId: 'sudoku',
      store: MemoryLevelStore(),
      lastLevel: 100,
    );
    await main.load();
    await main.setLevel(85);
    await main.win(report: false);
    final boss = LevelLadder(gameId: 'samurai', store: MemoryLevelStore());
    final navigator = GlobalKey<NavigatorState>();
    var advances = 0;
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(
          body: LevelResult.adapt(
            LevelOutcomeAdapter(
              passed: true,
              playedLevel: 85,
              advanceLadder: main,
              auto: false,
              playNext: () => advances++,
              layout: GameOutcomeLayout.inline,
            ),
          ),
        ),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('boss')),
      ),
    );
    await boss.load();
    await t.pump();
    await t.pump(const Duration(seconds: 3));
    expect(find.text('boss'), findsOneWidget);
    expect(advances, 0);
    expect(find.byKey(_advance), findsNothing);
    expect(LevelLadder.current, boss);

    navigator.currentState!.pop();
    await t.pump();
    await t.pump(VictoryTrailTiming.result + const Duration(milliseconds: 60));
    await t.pump();
    await t.pump(VictoryTrailTiming.departure - const Duration(milliseconds: 10));
    expect(find.byKey(_advance), findsOneWidget);
    expect(find.byKey(const Key('level-stars-85')), findsOneWidget);
    expect(advances, 0);
    await t.pump(const Duration(milliseconds: 25));
    await t.pump(VictoryTrailTiming.walk + const Duration(milliseconds: 10));
    await t.pump();
    await t.pump(VictoryTrailTiming.destination + const Duration(milliseconds: 30));
    await t.pumpAndSettle();
    expect(advances, 1);
  });
}

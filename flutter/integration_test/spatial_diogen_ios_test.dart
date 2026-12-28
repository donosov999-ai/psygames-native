import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/cube_route/screen.dart';
import 'package:psygames_flutter/games/flip/switch_panel.dart';
import 'package:psygames_flutter/games/navigator/hex_routes.dart';
import 'package:psygames_flutter/games/navigator/jump_sums.dart';
import 'package:psygames_flutter/games/navigator/cardinal_routes.dart';
import 'package:psygames_flutter/games/navigator/dice_route.dart';
import 'package:psygames_flutter/games/spatial_clock/screen.dart';
import 'package:psygames_flutter/games/spatial_lab/hex_arrows.dart';
import 'package:psygames_flutter/games/spatial_lab/tile_variants.dart';
import 'package:psygames_flutter/games/spatial_lamps/screen.dart';
import 'package:psygames_flutter/games/spatial_points/screen.dart';
import 'package:psygames_flutter/games/spatial_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_winds/screen.dart';
import 'package:psygames_flutter/games/spatial_cuts/screen.dart';
import 'package:psygames_flutter/games/spatial_cuts/hex_reassembly.dart';
import 'package:psygames_flutter/games/spatial_cuts/digit_reassembly.dart';
import 'package:psygames_flutter/games/spatial_cuts/triangular_screen.dart';
import 'package:psygames_flutter/games/spatial_hex_loops/screen.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/games/spatial_symmetry/screen.dart';
import 'package:psygames_flutter/games/spatial_unique_route/screen.dart';
import 'package:psygames_flutter/games/spatial_rings/screen.dart';
import 'package:psygames_flutter/games/spatial_pinball/screen.dart';
import 'package:psygames_flutter/games/spatial_vanes/screen.dart';
import 'package:psygames_flutter/games/spatial_pyramid/screen.dart';
import 'package:psygames_flutter/games/spatial_polyhedron/screen.dart';
import 'package:psygames_flutter/games/spatial_prime_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_cuboid_snakes/screen.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/main.dart' as app;
import 'package:psygames_flutter/shell/feedback_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

Future<void> capture(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 300));
  final frame = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(FeedbackHost.shotKey),
  );
  final image = await frame.toImage(pixelRatio: tester.view.devicePixelRatio);
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final path = '${Directory.systemTemp.path}/spatial-diogen-$name.png';
    await File(path).writeAsBytes(png.buffer.asUint8List());
    debugPrint('DIOGEN_FRAME $path');
  } finally {
    image.dispose();
  }
}

Future<void> see(WidgetTester tester, Finder finder) async {
  final clock = Stopwatch()..start();
  while (finder.evaluate().length != 1 &&
      clock.elapsed < const Duration(seconds: 20)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

Future<void> acknowledgeRules(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 350));
  for (final id in ['game-rules-close', 'level-rule-ok']) {
    final dismiss = key(id).hitTestable();
    if (dismiss.evaluate().length == 1) {
      await tester.tap(dismiss);
      await tester.pump(const Duration(milliseconds: 350));
    }
  }
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await see(tester, finder);
  final target = finder.hitTestable();
  final clock = Stopwatch()..start();
  while (target.evaluate().length != 1 &&
      clock.elapsed < const Duration(seconds: 12)) {
    final visible = finder.evaluate();
    if (visible.length == 1) {
      await Scrollable.ensureVisible(visible.single, alignment: .45);
    }
    await tester.pump(const Duration(milliseconds: 150));
  }
  expect(target, findsOneWidget);
  await tester.tap(target);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'PsyGames opens the implemented Diogen entries from the spatial hub on iOS',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        'psygames_theme_override': 'light',
        'psygames_first_run_done': '1',
        'psygames_onboarding_picked_nzt48': '1',
        'psygames_sound_enabled': 'false',
      });
      await app.main();
      await tapVisible(tester, key('native-tab-/games'));
      final search = key('catalog-search');
      await tapVisible(tester, search);
      await tester.enterText(search, '/games/spatial-hub');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 350));
      await tapVisible(tester, key('catalog-row-/games/spatial-hub'));
      await tester.pump(const Duration(milliseconds: 450));
      const scenarios =
          <
            ({
              String id,
              String? group,
              String route,
              List<String> moves,
              List<String> finish,
            })
          >[
            (
              id: '035',
              group: '/games/puzzles?mode=Flip',
              route: switchPanelRoute,
              moves: ['switch-panel-1'],
              finish: ['switch-panel-7'],
            ),
            (
              id: '036',
              group: '/games/puzzles?mode=Cube',
              route: markedCubeRoute,
              moves: ['cube-route-7'],
              finish: [],
            ),
            (
              id: '132',
              group: '/games/puzzles?mode=Cube',
              route: numberedCubeRoute,
              moves: ['cube-route-1'],
              finish: [],
            ),
            (
              id: '067',
              group: '/games/navigator',
              route: hexCycleRoute,
              moves: ['hex-route-0', 'hex-route-1'],
              finish: ['hex-route-7'],
            ),
            (
              id: '090',
              group: '/games/navigator',
              route: jumpSumsRoute,
              moves: ['jump-sums-5', 'jump-sums-8'],
              finish: ['jump-sums-2'],
            ),
            (
              id: '104',
              group: '/games/navigator',
              route: hexRallyRoute,
              moves: ['hex-route-3'],
              finish: ['hex-route-11'],
            ),
            (
              id: '056',
              group: '/games/navigator',
              route: stoneRoute,
              moves: ['cardinal-route-3'],
              finish: [],
            ),
            (
              id: '115',
              group: '/games/navigator',
              route: columnMazeRoute,
              moves: ['cardinal-route-3'],
              finish: [],
            ),
            (
              id: '126',
              group: '/games/navigator',
              route: diceRoute,
              moves: ['dice-route-turn'],
              finish: [],
            ),
            (
              id: '008',
              group: '/games/spatial-lab?mode=twiddle',
              route: keypadRoute,
              moves: ['tile-variant-0'],
              finish: ['tile-variant-3'],
            ),
            (
              id: '138',
              group: '/games/spatial-lab?mode=net',
              route: slidePipeRoute,
              moves: ['tile-variant-8'],
              finish: [],
            ),
            (
              id: '076',
              group: '/games/spatial-lab?mode=twiddle',
              route: hexArrowsRoute,
              moves: ['hex-arrows-4'],
              finish: [],
            ),
            (
              id: '057',
              group: null,
              route: distancesRoute,
              moves: ['spatial-point-7', 'spatial-point-2'],
              finish: [],
            ),
            (
              id: '051',
              group: null,
              route: trianglesRoute,
              moves: ['spatial-point-2'],
              finish: [],
            ),
            (
              id: '038',
              group: null,
              route: fourLampsRoute,
              moves: ['lamps-switch-0', 'lamps-wait'],
              finish: [],
            ),
            (
              id: '011',
              group: null,
              route: fourWindsRoute,
              moves: ['spatial-wind-1', 'spatial-wind-0'],
              finish: [],
            ),
            (
              id: '005',
              group: spatialSnakeFamilyRoute,
              route: hiddenSnakeRoute,
              moves: ['spatial-snake-14'],
              finish: [],
            ),
            (
              id: '070',
              group: spatialSnakeFamilyRoute,
              route: stripedSnakeRoute,
              moves: ['spatial-snake-12'],
              finish: [],
            ),
            (
              id: '131',
              group: spatialSnakeFamilyRoute,
              route: countedLoopRoute,
              moves: ['spatial-snake-8', 'spatial-snake-4'],
              finish: [],
            ),
            (
              id: '030',
              group: null,
              route: clockSectorsRoute,
              moves: ['spatial-clock-step-1'],
              finish: [],
            ),
            (
              id: '007',
              group: '/games/spatial-fewest-cuts',
              route: arithmeticCutsRoute,
              moves: ['tri-cut-axis-0'],
              finish: [],
            ),
            (
              id: '017',
              group: '/games/spatial-fewest-cuts',
              route: fewestCutsRoute,
              moves: ['spatial-cut-13'],
              finish: ['spatial-cut-18'],
            ),
            (
              id: '023',
              group: '/games/spatial-fewest-cuts',
              route: cornerCutsRoute,
              moves: ['spatial-cut-0', 'spatial-cut-1'],
              finish: [],
            ),
            (
              id: '041',
              group: '/games/spatial-fewest-cuts',
              route: similarCutsRoute,
              moves: ['tri-cut-axis-0'],
              finish: [],
            ),
            (
              id: '094',
              group: '/games/spatial-fewest-cuts',
              route: tenCutsRoute,
              moves: ['spatial-cut-4', 'spatial-cut-10'],
              finish: [],
            ),
            (
              id: '059',
              group: '/games/puzzles?mode=Loopy',
              route: honeycombLoopsRoute,
              moves: ['hex-loop-0'],
              finish: [],
            ),
            (
              id: '074',
              group: '/games/puzzles?mode=Loopy',
              route: markedHexLoopRoute,
              moves: ['hex-loop-0'],
              finish: [],
            ),
            (
              id: '080',
              group: '/games/one-line',
              route: uniqueRoute,
              moves: ['unique-route-cell-0'],
              finish: [],
            ),
            (
              id: '092',
              group: '/games/puzzles?mode=Loopy',
              route: cubeNumberLoopRoute,
              moves: ['loop-editor-cell-0'],
              finish: [],
            ),
            (
              id: '095',
              group: '/games/puzzles?mode=Loopy',
              route: cityWallRoute,
              moves: ['loop-editor-cell-0'],
              finish: [],
            ),
            (
              id: '099',
              group: '/games/puzzles?mode=Loopy',
              route: robotLoopRoute,
              moves: ['loop-editor-cell-0'],
              finish: [],
            ),
            (
              id: '045',
              group: spatialSnakeFamilyRoute,
              route: sectionSnakeRoute,
              moves: ['loop-editor-cell-0'],
              finish: [],
            ),
            (
              id: '033',
              group: '/games/puzzles?mode=Loopy',
              route: symmetricLineRoute,
              moves: ['symmetry-point-0'],
              finish: [],
            ),
            (
              id: '042',
              group: null,
              route: fiveRingsRoute,
              moves: ['five-rings-0-0'],
              finish: [],
            ),
            (
              id: '020',
              group: null,
              route: pinballRoute,
              moves: ['pinball-start-0'],
              finish: [],
            ),
            (
              id: '025',
              group: null,
              route: weatherVanesRoute,
              moves: ['spatial-fan-0'],
              finish: [],
            ),
            (
              id: '107',
              group: null,
              route: pyramidRoute,
              moves: ['pyramid-bead-0'],
              finish: [],
            ),
            (
              id: '024',
              group: spatialSnakeFamilyRoute,
              route: primeSnakesRoute,
              moves: ['spatial-prime-snake-0'],
              finish: [],
            ),
            (
              id: '089',
              group: '/games/puzzles?mode=Loopy',
              route: arrowLoopRoute,
              moves: ['spatial-arrow-loop-0'],
              finish: [],
            ),
            (
              id: '118',
              group: spatialSnakeFamilyRoute,
              route: cuboidSnakesRoute,
              moves: ['cuboid-snakes-board'],
              finish: [],
            ),
            (
              id: '130',
              group: '/games/spatial-fewest-cuts',
              route: hexReassemblyRoute,
              moves: ['hex-reassembly-board'],
              finish: [],
            ),
            (
              id: '054',
              group: '/games/spatial-fewest-cuts',
              route: digitReassemblyRoute,
              moves: ['digit-reassembly-source-0', 'digit-reassembly-source-1'],
              finish: [],
            ),
            (
              id: '137',
              group: null,
              route: polyhedronFlyRoute,
              moves: ['spatial-fly-angle'],
              finish: [],
            ),
          ];
      const start = int.fromEnvironment('DIOGEN_CAPTURE_START');
      const ids = String.fromEnvironment('DIOGEN_CAPTURE_IDS');
      for (final scenario in scenarios.skip(start)) {
        if (ids.isNotEmpty && !ids.split(',').contains(scenario.id)) continue;
        debugPrint('DIOGEN_SCENARIO ${scenario.id}');

        final group = scenario.group;
        final card = key('hub-card-${group ?? scenario.route}');
        await see(tester, card);
        await Scrollable.ensureVisible(tester.element(card), alignment: .45);
        await tester.pump(const Duration(milliseconds: 350));
        if (group == null) await capture(tester, '${scenario.id}-entry');
        await tapVisible(tester, card);
        await tester.pump(const Duration(milliseconds: 400));
        await acknowledgeRules(tester);
        if (group != null) {
          final mode = key('hub-mode-${scenario.route}');
          await see(tester, mode);
          await Scrollable.ensureVisible(tester.element(mode), alignment: .45);
          await tester.pump(const Duration(milliseconds: 400));
          await tapVisible(tester, mode);
          await capture(tester, '${scenario.id}-entry');
          await tapVisible(tester, key('hub-mode-play'));
          await acknowledgeRules(tester);
        }
        final firstControl = key(scenario.moves.first);
        if (group == null) {
          // A direct hub card can land on the course setup; quick Play from
          // a family picker already opens the selected board.
          final entry = find
              .byWidgetPredicate(
                (widget) =>
                    widget.key == ValueKey(scenario.moves.first) ||
                    widget.key == const Key('game-start'),
              )
              .hitTestable();
          await see(tester, entry);
          if (key('game-start').hitTestable().evaluate().isNotEmpty) {
            await tapVisible(tester, key('game-start'));
            await acknowledgeRules(tester);
          }
        }
        await see(tester, firstControl);
        final game = Navigator.of(tester.element(firstControl));
        await tester.pump(const Duration(milliseconds: 450));
        for (final control in scenario.moves) {
          await tapVisible(tester, key(control));
          await tester.pump(const Duration(milliseconds: 120));
        }
        if (scenario.id == '130') {
          final source = hexCutSource(hexReassemblyBoards.first);
          final board = hexReassemblyBoards.first;
          for (final y in [board.top, board.bottom]) {
            final at =
                source.where((point) => (point.dy - y).abs() < 1e-7).toList()
                  ..sort((left, right) => left.dx.compareTo(right.dx));
            for (final point in [at[1], at[2]]) {
              final rect = tester.getRect(firstControl);
              await tester.tapAt(rect.center + point * (rect.width / 8));
              await tester.pump(const Duration(milliseconds: 200));
            }
          }
          await see(tester, find.byType(Slider));
        }
        if (scenario.id == '137') {
          await tapVisible(tester, find.text(L.t('spatialFlyTryVertex')));
          await capture(tester, '${scenario.id}-vertex');
          await tapVisible(tester, find.text('−0.1°'));
        }
        await capture(tester, '${scenario.id}-play');
        if (scenario.id == '054') {
          await tapVisible(tester, key('digit-reassembly-assemble'));
          await see(
            tester,
            key(
              'digit-reassembly-target-${digitReassemblyBoards.first.targetCells.first}',
            ),
          );
          await capture(tester, '${scenario.id}-target');
        }
        expect(find.text(L.t('check')).hitTestable(), findsNothing);
        if (scenario.finish.isNotEmpty) {
          for (final control in scenario.finish) {
            await tapVisible(tester, key(control));
            await tester.pump(const Duration(milliseconds: 300));
          }
          await see(tester, key('level-result-next'));
          await capture(tester, '${scenario.id}-win');
        }
        expect(tester.takeException(), isNull);
        game.pop();
        await tester.pump(const Duration(milliseconds: 400));
        if (group != null) {
          final returnedPicker = key('hub-mode-play');
          await see(tester, returnedPicker);
          Navigator.of(tester.element(returnedPicker)).pop();
        }
        await tester.pump(const Duration(milliseconds: 400));
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}

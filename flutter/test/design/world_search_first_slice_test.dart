import 'package:psygames_flutter/games/domino_hitori/screen.dart';
import 'package:psygames_flutter/games/domino_square/screen.dart';
import 'package:psygames_flutter/games/pointing_crowd/screen.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/logical_fleet/quad_screen.dart';
import 'package:psygames_flutter/games/logical_fleet/garland_deals.dart';
import 'package:psygames_flutter/games/logical_fleet/screen.dart';
import 'package:psygames_flutter/games/rectangle_count/screen.dart';
import 'package:psygames_flutter/games/open_pairs/deals.dart';
import 'package:psygames_flutter/games/open_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:psygames_flutter/games/pyramid_climbers/board.dart';
import 'package:psygames_flutter/games/pyramid_climbers/screen.dart';

import 'package:psygames_flutter/games/fish_ships/board.dart';
import 'package:psygames_flutter/games/fish_ships/deals.dart';
import 'package:psygames_flutter/games/fish_ships/screen.dart';

import '../fish_ships_test.dart'
    show fishAssembly, finishAssembly, completeFishRound, pressFish, fishTarget;
import '../pyramid_climbers_test.dart' show climberSolutions;
import '../fleet_quad_test.dart' show firstQuadFleet, altFirstQuadFleet;
import '../fleet_shapes_test.dart'
    show firstShapeSolution, firstShapeWrongFleet;

const output = String.fromEnvironment('WORLD_CAPTURE_DIR');
const captureMode = String.fromEnvironment('WORLD_CAPTURE_MODE');
const classic = bool.fromEnvironment('WORLD_TEST_CLASSIC');

void main() {
  testWidgets('start each mode and render its field in both themes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fonts = {
        'MaterialIcons': await rootBundle.load(
          'fonts/MaterialIcons-Regular.otf',
        ),
      };
      // Без настоящего шрифта (Linux в CI) буквы — квадраты Ahem, поле уезжает за
      // край и клетка не нажимается. Там берём Roboto из самого Flutter.
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final systemFont = [
        File('/System/Library/Fonts/Supplemental/Arial.ttf'),
        if (flutterRoot != null)
          File(
            '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
          ),
      ].where((file) => file.existsSync()).firstOrNull;
      if (systemFont != null) {
        final data = systemFont.readAsBytesSync().buffer.asByteData();
        for (final name in [
          'Ahem',
          'Roboto',
          '.SF Pro Text',
          '.SF Pro Display',
        ]) {
          fonts[name] = data;
        }
      }
      for (final font in fonts.entries) {
        await (FontLoader(font.key)..addFont(Future.value(font.value))).load();
      }
      await L.load('ru');
    });
    tester.view
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 44, bottom: 26);
    addTearDown(tester.view.reset);
    final frame = GlobalKey();

    Future<void> capture(String tag) async {
      expect(tester.takeException(), isNull, reason: tag);
      if (output.isEmpty) return;
      await tester.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = await boundary.toImage(pixelRatio: 2);
        try {
          final bytes = (await pixels.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          Directory(output).createSync(recursive: true);
          await File('$output/$tag.png')
              .writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          pixels.dispose();
        }
      });
    }

    for (final size in [const Size(402, 874), const Size(312, 730)]) {
      tester.view.physicalSize = size;
      for (final brightness in Brightness.values) {
        for (final modeName in [
          'lighthouse',
          'minesweeper',
          'garland',
          'shapes',
          'retrograde',
          'quad',
          'rectangle-count',
          'open-pairs',
          'pointing-crowd',
          'pyramid-climbers',
          'fish-ships',
          'domino-hitori',
          'domino-square',
          'domino-construction',
        ]) {
          final mode = FleetMode.values
              .where((value) => value.name == modeName)
              .firstOrNull;
          if (captureMode.isNotEmpty &&
              !captureMode.split(',').contains(modeName)) {
            continue;
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          SharedPreferences.setMockInitialValues({});
          final state = await SharedState.open();
          final route = switch (modeName) {
            'rectangle-count' => rectangleCountRoute,
            'open-pairs' => openPairsRoute,
            'pointing-crowd' => pointingCrowdRoute,
            'pyramid-climbers' => pyramidClimbersRoute,
            'fish-ships' => fishShipsRoute,
            'domino-hitori' => dominoHitoriRoute,
            'domino-square' => dominoSquareRoute,
            'domino-construction' => dominoConstructionRoute,
            _ => '/games/logical-fleet?mode=$modeName',
          };
          final tag =
              '${size.width.toInt()}-${brightness.name}-${mode ?? modeName}';
          Future<void> mount() async {
            await tester.pumpWidget(
              RepaintBoundary(
                key: frame,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: appShellTheme(
                    state,
                    brightness: brightness,
                    templateOverride: classic
                        ? UiTemplate.classic
                        : UiTemplate.aurora,
                  ),
                  home: AuroraGameScope(
                    route: route,
                    child: switch (modeName) {
                      'rectangle-count' => RectangleCountScreen(state: state),
                      'open-pairs' => OpenPairsScreen(state: state),
                      'pointing-crowd' => PointingCrowdScreen(state: state),
                      'pyramid-climbers' => PyramidClimbersScreen(state: state),
                      'fish-ships' => FishShipsScreen(state: state),
                      'domino-hitori' => DominoHitoriScreen(state: state),
                      'domino-square' => DominoPlacementScreen(state: state),
                      'domino-construction' => DominoPlacementScreen(
                        state: state,
                        construction: true,
                      ),
                      'quad' => QuadFleetScreen(state: state),
                      _ => LogicalFleetScreen(state: state, initialMode: mode!),
                    },
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await mount();
          await capture('$tag-setup');
          await tester.tap(find.text(L.t('start')).hitTestable().last);
          await tester.pumpAndSettle();
          if (modeName == 'fish-ships') {
            final levels = SharedLevelStore(state);
            await pressFish(tester, 'move-3');
            await tester.pumpAndSettle();
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<FishShipsBoard>(find.byType(FishShipsBoard).last)
                  .origins[1],
              (row: 0, column: 7),
            );
            await finishAssembly(tester, resumed: true);
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<FishShipsBoard>(find.byType(FishShipsBoard).last)
                  .origins,
              fishAssembly,
            );
            await capture('$tag-assembled');
            await pressFish(tester, 'mode-fleets');
            await pressFish(tester, 'part-0');
            final clue = fishShipsCourse.first.parts.first.clue.keys.first;
            await pressFish(tester, fishTarget((part: 0, cell: clue)));
            await tester.pumpAndSettle();
            expect(
              find.text(
                'Здесь корабль занял бы подсказку, рыбака, рыбу или леску.',
              ),
              findsOneWidget,
            );
            expect(await levels.readStars(fishShipsGameId), isEmpty);
            await capture('$tag-error');
            await completeFishRound(tester, 0);
            await tester.pumpAndSettle();
            expect(await levels.readStars(fishShipsGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'pyramid-climbers') {
            final levels = SharedLevelStore(state);
            Future<void> press(int cell) async {
              final target = find
                  .byKey(ValueKey('pyramid-climber-cell-$cell'))
                  .hitTestable();
              expect(target, findsOneWidget);
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            await press(6);
            await press(3);
            await capture('$tag-game');
            await press(2);
            expect(
              find.text(
                'Нужна соседняя клетка выше, с новой для этого пути буквой.',
              ),
              findsOneWidget,
            );
            expect(await levels.readStars(pyramidClimbersGameId), isEmpty);
            await capture('$tag-error');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final board = tester.widget<ClimbersBoard>(
              find.byType(ClimbersBoard).last,
            );
            expect(board.paths.first, [6, 3]);
            await press(3);
            await tester.tap(
              find.byKey(const Key('pyramid-climbers-trim')).hitTestable(),
            );
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<ClimbersBoard>(find.byType(ClimbersBoard).last)
                  .paths
                  .first,
              [6],
            );
            for (final path in climberSolutions.first.where(
              (path) => path.length > 1,
            )) {
              for (final cell in path) {
                await press(cell);
              }
            }
            expect(await levels.readStars(pyramidClimbersGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'domino-construction') {
            final levels = SharedLevelStore(state);
            Future<void> press(String suffix) async {
              final target = find
                  .byKey(ValueKey('domino-construction-$suffix'))
                  .hitTestable();
              expect(target, findsOneWidget);
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            await press('stock-1-2');
            await press('flip');
            await press('cell-2');
            await press('cell-7');
            expect(
              find.text(
                'Займи обе половинки одного контура и соблюдай напечатанные числа.',
              ),
              findsOneWidget,
            );
            await capture('$tag-error');
            await press('cell-3');
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final placed = tester.widget<InkWell>(
              find
                  .byKey(const ValueKey('domino-construction-stock-1-2'))
                  .hitTestable(),
            );
            expect(
              placed.onTap,
              isNull,
              reason: 'Placed tile survives re-entry',
            );
            for (final (x, y, a, b, flip) in [
              (1, 1, 4, 5, false),
              (2, 2, 1, 7, false),
              (1, 3, 10, 16, false),
              (2, 3, 12, 13, true),
              (3, 3, 22, 28, false),
            ]) {
              await press('stock-$x-$y');
              if (flip) await press('flip');
              await press('cell-$a');
              await press('cell-$b');
            }
            expect(await levels.readStars(dominoConstructionGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'domino-square') {
            final levels = SharedLevelStore(state);
            Future<void> press(String suffix) async {
              final target = find
                  .byKey(ValueKey('domino-square-$suffix'))
                  .hitTestable();
              expect(target, findsOneWidget);
              await tester.tap(target);
              await tester.pumpAndSettle();
            }

            await press('stock-1-2');
            await press('flip');
            await press('cell-5');
            await press('cell-15');
            expect(
              find.text('Выбери вторую свободную клетку сбоку от первой.'),
              findsOneWidget,
            );
            expect(await levels.readStars(dominoSquareGameId), isEmpty);
            await capture('$tag-error');
            await press('cell-6');
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            final placed = tester.widget<InkWell>(
              find
                  .byKey(const ValueKey('domino-square-stock-1-2'))
                  .hitTestable(),
            );
            expect(
              placed.onTap,
              isNull,
              reason: 'Placed tile survives re-entry',
            );
            await press('stock-2-4');
            await press('flip');
            await press('cell-7');
            await press('cell-11');
            await press('stock-3-4');
            await press('cell-4');
            await press('cell-8');
            await press('stock-2-3');
            await press('cell-14');
            await press('cell-15');
            expect(await levels.readStars(dominoSquareGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'domino-hitori') {
            final levels = SharedLevelStore(state);
            Future<void> shade(int cell) async {
              await tester.tap(
                find.byKey(ValueKey('domino-hitori-cell-$cell')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            await shade(2);
            await shade(3);
            await capture('$tag-game');
            await shade(7);
            expect(find.text(L.t('worldDominoHitoriWrong')), findsOneWidget);
            expect(await levels.readStars(dominoHitoriGameId), isEmpty);
            await capture('$tag-error');
            await shade(7);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            for (final cell in [5, 9, 11, 15]) {
              await shade(cell);
            }
            expect(await levels.readStars(dominoHitoriGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'pointing-crowd') {
            final levels = SharedLevelStore(state);
            Future<void> mark(int cell) async {
              await tester.tap(
                find.byKey(ValueKey('crowd-cell-$cell')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            await mark(5);
            await capture('$tag-game');
            await mark(0);
            expect(find.text(L.t('worldPointingCrowdTie')), findsOneWidget);
            expect(await levels.readStars(pointingCrowdGameId), isEmpty);
            await capture('$tag-error');
            await mark(0);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('crowd-mark-5')), findsOneWidget);
            for (final cell in [6, 10, 11]) {
              await mark(cell);
            }
            expect(await levels.readStars(pointingCrowdGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'open-pairs') {
            final puzzle = openPairsCourse.first;
            final levels = SharedLevelStore(state);
            final matches = [
              for (var i = 0; i < puzzle.pictures.length; i++)
                for (var j = i + 1; j < puzzle.pictures.length; j++)
                  if (puzzle.matches(i, j)) (i, j),
            ];

            Future<void> tapCard(int card) async {
              await tester.tap(
                find.byKey(ValueKey('open-pairs-card-$card')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            final (first, match) = matches.first;
            final decoy = List.generate(
              puzzle.pictures.length,
              (i) => i,
            ).firstWhere((i) => i != first && i != match);
            await tapCard(first);
            await tapCard(decoy);
            expect(find.text(L.t('worldOpenPairsWrong')), findsOneWidget);
            expect(await levels.readStars('open_pairs'), isEmpty);
            await capture('$tag-error');
            await tapCard(first);
            await tapCard(match);
            expect(find.text('1/3'), findsOneWidget);
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(find.text('1/3'), findsOneWidget);
            for (final (a, b) in matches.skip(1)) {
              await tapCard(a);
              await tapCard(b);
            }
            expect(await levels.readStars('open_pairs'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (modeName == 'quad') {
            final levels = SharedLevelStore(state);
            Future<void> tap(String key) async {
              await tester.tap(find.byKey(ValueKey(key)).hitTestable());
              await tester.pumpAndSettle();
            }

            Future<void> mark(int quadrant, int cell) =>
                tap('quad-fleet-$quadrant-${cell ~/ 4}-${cell % 4}');

            for (final (index, cells) in firstQuadFleet.indexed) {
              await tap('quad-fleet-focus-$index');
              for (final cell in index == 1 ? altFirstQuadFleet : cells) {
                await mark(index, cell);
              }
              if (index == 0) await capture('$tag-game');
            }
            await tap('quad-fleet-all');
            expect(find.text(L.t('worldQuadFleetSeamWrong')), findsOneWidget);
            expect(await levels.readStars(quadFleetGameId), isEmpty);
            await capture('$tag-error');
            await tap('quad-fleet-focus-1');
            for (final cell in [8, 14, 10, 12]) {
              await mark(1, cell);
            }
            expect(await levels.readStars(quadFleetGameId), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == null) {
            Future<void> tap(String key) async {
              await tester.tap(find.byKey(ValueKey(key)).hitTestable());
              await tester.pumpAndSettle();
            }

            final levels = SharedLevelStore(state);
            await tap('rectangle-count-digit-1');
            expect(find.text(L.t('worldRectangleCountWrong')), findsNothing);
            await capture('$tag-game');
            await tap('rectangle-count-digit-9');
            expect(find.text(L.t('worldRectangleCountWrong')), findsOneWidget);
            expect(await levels.readStars('rectangle_count'), isEmpty);
            await capture('$tag-error');
            await tap('rectangle-count-erase');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(find.text('1·'), findsOneWidget);
            await tap('rectangle-count-digit-0');
            expect(await levels.readStars('rectangle_count'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == FleetMode.retrograde) {
            const levelKey = 'logical_fleet_WW-234';
            final levels = SharedLevelStore(state);
            Future<void> tapCell(int row, int col) async {
              await tester.tap(
                find.byKey(ValueKey('fleet-$row-$col')).hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            await tapCell(0, 4);
            expect(find.text(L.t('worldFleetRetrogradeWrong')), findsOneWidget);
            expect(await levels.readStars(levelKey), isEmpty);
            await capture('$tag-error');
            await tapCell(0, 4);
            await tapCell(3, 2);
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            await tapCell(4, 2);
            expect(await levels.readStars(levelKey), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == FleetMode.shapes) {
            final levels = SharedLevelStore(state);
            const levelKey = 'logical_fleet_WW-246';
            Future<void> cell(FleetCell point) async {
              await tester.tap(
                find
                    .byKey(ValueKey('fleet-${point.row}-${point.column}'))
                    .hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            expect(
              find.byKey(const Key('fleet-shape-inventory')),
              findsOneWidget,
            );
            for (final point in firstShapeWrongFleet.keys) {
              await cell(point);
            }
            expect(
              find.text(L.t('worldFleetShapesWrongHulls')),
              findsOneWidget,
            );
            expect(await levels.readStars(levelKey), isEmpty);
            await capture('$tag-error');
            for (final point in firstShapeWrongFleet.keys) {
              await cell(point);
            }
            final first = firstShapeSolution.keys.first;
            await cell(first);
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(
              find.byKey(ValueKey('fleet-hull-${first.row}-${first.column}')),
              findsOneWidget,
            );
            for (final point in firstShapeSolution.keys.skip(1)) {
              await cell(point);
            }
            expect(await levels.readStars(levelKey), {1: 3});
            await capture('$tag-win');
            continue;
          }
          if (mode == FleetMode.garland) {
            Future<void> cell(FleetCell point) async {
              await tester.tap(
                find
                    .byKey(ValueKey('fleet-${point.row}-${point.column}'))
                    .hitTestable(),
              );
              await tester.pumpAndSettle();
            }

            Future<void> tap(String key) async {
              await tester.tap(find.byKey(ValueKey(key)).hitTestable());
              await tester.pumpAndSettle();
            }

            final deal = fleetGarlandDeals.first;
            final levels = SharedLevelStore(state);
            for (final ship in deal.lighthouseShips) {
              for (final point in ship.cells) {
                await cell(point);
              }
            }
            expect(await levels.readStars('logical_fleet_WW-049'), isEmpty);
            await tap('fleet-pair-radar');
            await tap('fleet-garland-place');
            await cell((row: 0, column: 0));
            expect(find.text(L.t('worldFleetGarlandBlocked')), findsOneWidget);
            await capture('$tag-error');
            await cell((row: 2, column: 3));
            expect(
              find.byKey(const Key('fleet-garland-remove')),
              findsOneWidget,
            );
            await capture('$tag-game');
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
            await mount();
            await tester.tap(find.text(L.t('start')).hitTestable().last);
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('fleet-garland-remove')),
              findsOneWidget,
            );
            for (final ship in deal.minesweeperShips) {
              for (final point in ship.cells) {
                await cell(point);
              }
            }
            expect(await levels.readStars('logical_fleet_WW-049'), {1: 3});
            await capture('$tag-win');
            continue;
          }
          final solution = mode == FleetMode.lighthouse
              ? [(row: 2, column: 0), (row: 3, column: 0), (row: 2, column: 2)]
              : [(row: 3, column: 2), (row: 3, column: 3), (row: 1, column: 3)];
          final levels = SharedLevelStore(state);
          final bad = mode == FleetMode.lighthouse
              ? [(row: 1, column: 3)]
              : [
                  (row: 1, column: 1),
                  (row: 2, column: 1),
                  (row: 3, column: 2),
                  (row: 3, column: 3),
                ];
          final undo = find.byWidgetPredicate(
            (widget) => widget is AuxAction && widget.label == L.t('btn_undo'),
          );
          for (final point in bad) {
            await tester.tap(
              find
                  .byKey(ValueKey('fleet-${point.row}-${point.column}'))
                  .hitTestable(),
            );
            await tester.pumpAndSettle();
          }
          expect(await levels.readStars('logical_fleet_${mode.id}'), isEmpty);
          await capture('$tag-error');
          for (final _ in bad) {
            await tester.tap(undo);
            await tester.pumpAndSettle();
          }
          for (final (step, point) in solution.indexed) {
            final cell = find
                .byKey(ValueKey('fleet-${point.row}-${point.column}'))
                .hitTestable();
            await tester.tap(cell);
            await tester.pumpAndSettle();
            if (step == 0) {
              final hull = find.byKey(
                ValueKey('fleet-hull-${point.row}-${point.column}'),
              );
              expect(hull, findsOneWidget);
              await tester.tap(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is AuxAction && widget.label == L.t('btn_undo'),
                ),
              );
              await tester.pumpAndSettle();
              expect(hull, findsNothing);
              await tester.tap(cell);
              await tester.pumpAndSettle();
              await capture('$tag-game');
            }
          }
          expect(await levels.readStars('logical_fleet_${mode.id}'), {1: 3});
          await capture('$tag-win');
        }
      }
    }
  });
}

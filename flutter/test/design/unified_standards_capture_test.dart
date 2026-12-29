import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/dots_connect/level_bank.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit_screen.dart';
import 'package:psygames_flutter/games/falling_blocks/model.dart';
import 'package:psygames_flutter/games/falling_blocks/screen.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../path_fill_test.dart' as path_fill;

const out = String.fromEnvironment('UNIFIED_STANDARD_CAPTURE_DIR');
const sandOnly = bool.fromEnvironment('UNIFIED_CAPTURE_SAND_ONLY');
const dotsOnly = bool.fromEnvironment('UNIFIED_CAPTURE_DOTS_ONLY');
Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  testWidgets(
    'versioned game screens and mode entries at phone size',
    (t) async {
      await t.runAsync(() async {
        final icons = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
        await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(icons))).load();
        final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
        if (arial.existsSync()) {
          final font = arial.readAsBytesSync().buffer.asByteData();
          for (final family in [
            'Ahem',
            'Roboto',
            'Roboto-Regular',
            '.SF Pro Text',
            '.SF Pro Display',
          ]) {
            await (FontLoader(family)..addFont(Future.value(font))).load();
          }
        }
      });
      await L.load('ru');
      Directory(out).createSync(recursive: true);
      t.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      addTearDown(GamePreset.clear);
      final frame = GlobalKey();
      Future<void> ready(Finder finder) async {
        for (var i = 0; i < 90; i++) {
          await t.pump(const Duration(milliseconds: 60));
          if (finder.evaluate().isNotEmpty) return;
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
          );
        }
        expect(finder, findsWidgets);
      }

      Future<void> picture(
        String name, {
        Duration delay = const Duration(milliseconds: 370),
      }) async {
        await t.runAsync(() async {
          await Future.wait([
            for (final element in find.byType(Image).evaluate())
              if ((element.widget as Image).image is AssetImage ||
                  (element.widget as Image).image is ExactAssetImage)
                precacheImage((element.widget as Image).image, element),
          ]);
        });
        await t.pump(delay);
        expect(t.takeException(), isNull, reason: name);
        await t.runAsync(() async {
          final boundary =
              frame.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final pixels = await boundary.toImage(pixelRatio: 2);
          try {
            final png = (await pixels.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            await File('$out/$name.png').writeAsBytes(png.buffer.asUint8List());
          } finally {
            pixels.dispose();
          }
        });
      }

      Future<void> tapVisible(Finder item) async {
        await Scrollable.ensureVisible(t.element(item), alignment: .48);
        await t.pumpAndSettle();
        expect(item.hitTestable(), findsOneWidget, reason: '$item');
        await t.tap(item.hitTestable());
        await t.pumpAndSettle();
      }

      Future<SharedState> mount(
        Widget Function(SharedState) create,
        Brightness brightness, {
        Map<String, String> params = const {},
        Map<String, Object> preferences = const {},
      }) async {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        SharedPreferences.setMockInitialValues(preferences);
        final state = await SharedState.open();
        GamePreset.set(params);
        LevelLadder.newScreen();
        await t.pumpWidget(
          RepaintBoundary(
            key: frame,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: appShellTheme(
                state,
                brightness: brightness,
                templateOverride: UiTemplate.aurora,
              ),
              home: create(state),
            ),
          ),
        );
        await t.pump();
        return state;
      }

      Future<void> captureSand({required bool clear}) async {
        const mode = FallingMode.sand;
        final stock = FallingBoard(mode, 50);
        final color = stock.piece.value == 2 ? 1 : 2;
        final prefix = clear ? 'sand-clear' : 'sand-spill';
        final lane = clear ? 3 : 2;
        final board = FallingBoard(
          mode,
          stock.seed,
          cells: [
            for (var y = 0; y < mode.height; y++)
              for (var x = 0; x < mode.width; x++)
                if (clear)
                  if (y == mode.height - 1 && (x < 9 || x >= 12))
                    stock.piece.value
                  else if (y == mode.height - 2 && (x < 4 || x >= 20))
                    color
                  else
                    0
                else if (y >= mode.height - (9 - (x - 8).abs()))
                  if (y < mode.height - 4) color else 3
                else
                  0,
          ],
        );
        final drop = board.drop(lane)!;
        expect(drop.settling.length, greaterThan(1));
        expect(drop.sandClears.isNotEmpty, clear);
        await mount(
          (state) => AuroraGameScope(
            route: mode.route,
            child: HybridApp.native[mode.route]!(state),
          ),
          Brightness.dark,
          params: const {'auto': '1'},
          preferences: {
            'psygames_${mode.id}_level___shared__': '4',
            'psygames_resume_${mode.id}___shared__': jsonEncode({
              'v': 1,
              'savedAt': DateTime.now().millisecondsSinceEpoch,
              'state': {'level': 4, ...board.toJson()},
            }),
          },
        );
        final field = find.byType(FallingField);
        await ready(field);
        expect(t.widget<FallingField>(field).board.cells, board.cells);
        await t.tap(key('fall-lane-$lane'));
        await t.pump();
        await picture('$prefix-00', delay: Duration.zero);
        await t.tap(key('fall-drop'));
        await t.pump();
        final playback = SandPlayback(drop);
        var flashCaptured = false;
        final frames = (playback.duration.inMilliseconds / 30).ceil() + 1;
        for (var i = 1; i <= frames; i++) {
          await t.pump(const Duration(milliseconds: 30));
          final frame = t.widget<FallingField>(field);
          final visual = playback.sample(frame.progress);
          if (!flashCaptured &&
              frame.turn != null &&
              visual.clear != null &&
              visual.flash > .10 &&
              visual.flash < .35) {
            await picture('sand-wall-flash', delay: Duration.zero);
            flashCaptured = true;
          }
          await picture(
            '$prefix-${i.toString().padLeft(2, '0')}',
            delay: Duration.zero,
          );
        }
        await t.pumpAndSettle();
        expect(t.widget<FallingField>(field).board.cells, drop.next.cells);
        expect(flashCaptured, clear);
        await picture('$prefix-end', delay: Duration.zero);
      }

      if (sandOnly) {
        await captureSand(clear: false);
        await captureSand(clear: true);
        return;
      }

      Future<void> captureFruitAid() async {
        const mode = FallingMode.fruit;
        const full = FruitBoard(
          818,
          score: 64,
          moves: 38,
          over: true,
          fruits: [
            (id: 1, kind: 8, x: 82, y: 306, angle: .21),
            (id: 2, kind: 6, x: 239, y: 327, angle: -.32),
            (id: 3, kind: 5, x: 196, y: 244, angle: .15),
            (id: 4, kind: 4, x: 101, y: 203, angle: .4),
            (id: 5, kind: 7, x: 202, y: 145, angle: -.3),
            (id: 6, kind: 2, x: 206, y: 64, angle: -.2),
            (id: 7, kind: 1, x: 76, y: 154, angle: .5),
            (id: 8, kind: 0, x: 272, y: 212, angle: 0.0),
          ],
        );
        await mount(
          (state) => AuroraGameScope(
            route: mode.route,
            child: HybridApp.native[mode.route]!(state),
          ),
          Brightness.dark,
          params: const {'auto': '1'},
          preferences: {
            'psygames_${mode.id}_level___shared__': '7',
            'psygames_resume_${mode.id}___shared__': jsonEncode({
              'v': 1,
              'savedAt': DateTime.now().millisecondsSinceEpoch,
              'state': {'level': 7, ...full.toJson()},
            }),
          },
        );
        await ready(key('fruit-overflow'));
        expect(
          find.text('Ящик полон. Используй помощник или закончи партию.'),
          findsOneWidget,
        );
        expect(find.text('Очистка'), findsOneWidget);
        await picture('03-fruit-aid-full');
        await t.tap(key('fruit-sweep'));
        await t.pumpAndSettle();
        final field = t.widget<FruitField>(key('fruit-board'));
        expect(field.board.over, isFalse);
        expect(
          field.board.fruits.every((fruit) => fruit.kind >= fruitSweepTiers),
          isTrue,
        );
        expect(field.board.score, full.score);
        await picture('03-fruit-aid-swept');
      }

      const groups = [
        ('block-puzzles', 'block-puzzles', '/games/block-puzzles?mode=squares'),
        (
          'falling-blocks',
          'falling-blocks',
          '/games/falling-blocks?mode=fruit',
        ),
        ('number-chains', 'number-chains', '/games/number-chains?mode=easy'),
        ('number-slide', 'number-slide', '/games/number-slide'),
        ('freecell', 'card-solitaire', '/games/card-solitaire?mode=freecell'),
        ('goods', 'goods-sort', '/games/goods-sort-workshop'),
        ('dots', 'dots-connect', '/games/dots-connect?mode=multi-fill'),
        ('duel', 'submarines', '/games/submarines?duel=bot'),
      ];
      final selectedGroups = dotsOnly
          ? const [
              ('dots-classic', 'dots-connect', '/games/dots-connect'),
              (
                'dots-one-color',
                'dots-connect',
                '/games/dots-connect?mode=block-fill',
              ),
              (
                'dots-many-colors',
                'dots-connect',
                '/games/dots-connect?mode=multi-fill',
              ),
            ]
          : groups;
      for (final (i, group) in selectedGroups.indexed) {
        final (name, parent, route) = group;
        final brightness = dotsOnly || i.isEven
            ? Brightness.light
            : Brightness.dark;
        await mount(
          (state) => switch (name) {
            final dots when dots.startsWith('dots') => SpatialHubScreen(
              state: state,
            ),
            'duel' => SearchHubScreen(state: state),
            _ => SortingHubScreen(state: state),
          },
          brightness,
        );
        await ready(key('hub-search'));
        final tile = key('hub-card-/games/$parent');
        if (tile.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            tile,
            120,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tapVisible(tile);
        final option = key('hub-mode-$route');
        await ready(option);
        await tapVisible(option);
        final preview = key('hub-mode-preview');
        if (dotsOnly || const {'goods', 'dots', 'duel'}.contains(name)) {
          await ready(key('hub-mode-field-$route'));
        }
        await ready(preview);
        final modeScroll = find
            .ancestor(of: preview, matching: find.byType(Scrollable))
            .first;
        t.state<ScrollableState>(modeScroll).position.jumpTo(0);
        await t.pumpAndSettle();
        expect(preview.hitTestable(), findsOneWidget);
        await picture('01-$name-modes');
        if (name.startsWith('dots')) {
          await ready(find.byType(LevelSetupTrail));
          expect(
            t.widget<GameShell>(find.byType(GameShell).last).startAction?.key,
            const Key('hub-mode-play'),
          );
        }
        final next = name.startsWith('dots')
            ? key('hub-mode-settings-$route')
            : key('hub-mode-play');
        await tapVisible(next);
        await ready(key('hub-mode-home-start'));
        await picture('02-$name-entry');
      }
      if (dotsOnly) {
        for (final (theme, brightness) in [
          ('light', Brightness.light),
          ('dark', Brightness.dark),
        ]) {
          const mode = DotsMode.classic;
          await mount(
            (s) => AuroraGameScope(
              route: mode.route,
              child: HybridApp.native[mode.route]!(s),
            ),
            brightness,
            params: const {'auto': '1', 'level': '1'},
          );
          final board = find.byType(DotsBoard).hitTestable();
          await ready(board);
          final game = t.widget<DotsBoard>(board).game;
          expect(game.level.level, 1);
          final path = game.level.solution.values.first;
          await path_fill.drag(t, board, path);
          expect(game.paths.values.single, path);
          expect(game.filledCells, path.length);
          expect(game.isWon, isFalse);
          await picture('03-dots-classic-path-$theme');
        }
        for (final (name, mode, brightness) in [
          ('one-color', DotsMode.blockFill, Brightness.light),
          ('many-colors', DotsMode.multiFill, Brightness.dark),
        ]) {
          for (final levelNumber in [1, 12]) {
            await mount(
              (s) => AuroraGameScope(
                route: mode.route,
                child: HybridApp.native[mode.route]!(s),
              ),
              brightness,
              params: {'auto': '1', 'level': '$levelNumber'},
            );
            final board = find.byType(DotsBoard).hitTestable();
            await ready(board);
            final game = t.widget<DotsBoard>(board).game;
            expect(game.level.level, levelNumber);
            if (levelNumber > 1) {
              final path = game.level.solution.values.first;
              await path_fill.drag(
                t,
                board,
                path.take(path.length - 1).toList(),
              );
              expect(game.paths.values.single.length, path.length - 1);
              expect(game.isWon, isFalse);
            }
            await picture('03-dots-$name-level-$levelNumber');
          }
        }
        return;
      }

      const routes = <String, String>{
        'blocks-classic': '/games/block-puzzles',
        'blocks-squares': '/games/block-puzzles?mode=squares',
        'blocks-wide': '/games/block-puzzles?mode=wide',
        'blocks-challenge': '/games/block-puzzles?mode=challenge',
        'blocks-rotate': '/games/block-puzzles?mode=rotate',
        'blocks-daily': '/games/block-puzzles?mode=daily',
        'falling-numbers': '/games/falling-blocks',
        'falling-sand': '/games/falling-blocks?mode=sand',
        'falling-fruit': '/games/falling-blocks?mode=fruit',
        'falling-fruit-watermelon': '/games/falling-blocks?mode=fruit',
        'chains': '/games/number-chains',
        'slide': '/games/number-slide',
        'freecell': '/games/card-solitaire?mode=freecell',
        'goods-daily': '/games/goods-sort-daily',
        'goods-workshop': '/games/goods-sort-workshop',
        'arrows': '/games/arrow-clearance',
        'dots-one': '/games/dots-connect?mode=block-fill',
        'dots-many': '/games/dots-connect?mode=multi-fill',
        'duel-bot': '/games/submarines?duel=bot',
        'duel-friend': '/games/submarines?duel=friend',
        'one-line-fox': '/games/one-line',
        'rectangles': '/games/puzzles?mode=Rectangles',
        'water-expert': '/games/water-sort',
        'nuts-expert': '/games/nut-sort',
      };
      for (final (i, entry) in routes.entries.indexed) {
        final (name, route) = (entry.key, entry.value);
        await mount(
          (s) => AuroraGameScope(
            route: route,
            child: name == 'rectangles'
                ? PuzzlesScreen(
                    state: s,
                    mode: 'Rectangles',
                    libraryPath: File('build/tatham/libtatham.dylib')
                        .absolute
                        .path,
                  )
                : HybridApp.native[route]!(s),
          ),
          i.isEven ? Brightness.light : Brightness.dark,
          params: {'auto': '1', if (name == 'one-line-fox') 'level': '127'},
          preferences: {
            if (name == 'falling-fruit-watermelon') ...{
              'psygames_falling_blocks_fruit_level___shared__': '7',
              'psygames_resume_falling_blocks_fruit___shared__': jsonEncode({
                'v': 1,
                'savedAt': DateTime.now().millisecondsSinceEpoch,
                'state': {
                  'level': 7,
                  ...const FruitBoard(
                    818,
                    score: 56,
                    moves: 32,
                    fruits: [
                      (id: 1, kind: 8, x: 82, y: 306, angle: .21),
                      (id: 2, kind: 6, x: 239, y: 327, angle: -.32),
                      (id: 3, kind: 5, x: 197, y: 248, angle: .15),
                      (id: 4, kind: 4, x: 111, y: 210, angle: .40),
                    ],
                  ).toJson(),
                },
              }),
            },
            if (name == 'water-expert')
              'psygames_water_sort_level___shared__': '61',
            if (name == 'nuts-expert')
              'psygames_nut_sort_level___shared__': '61',
            if (name == 'rectangles')
              'psygames_puzzles_rectangles_level___shared__': '20',
          },
        );
        await ready(find.byType(GameShell));
        await ready(key('game-field'));
        if (name == 'falling-fruit-watermelon') {
          await ready(key('fruit-board'));
          expect(
            t
                .widget<FruitField>(key('fruit-board'))
                .board
                .fruits
                .any((fruit) => fruit.kind == 8),
            isTrue,
          );
        }
        await picture('03-$name-play');
        if (name == 'falling-fruit') {
          await t.tap(key('fruit-drop'));
          final flash = find.byWidgetPredicate(
            (widget) =>
                widget.key is ValueKey<String> &&
                (widget.key! as ValueKey<String>).value.startsWith(
                  'fruit-merge-flash-',
                ),
          );
          for (var i = 0; i < 45 && flash.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 40));
          }
          expect(flash, findsWidgets);
          // The frame is captured at the first visible instant of the merge.
          await picture('03-falling-fruit-merge', delay: Duration.zero);
          await t.pumpAndSettle();
        }
        if (name == 'slide') {
          final oldEffects = LevelResult.effects;
          LevelResult.effects = true;
          addTearDown(() => LevelResult.effects = oldEffects);
          await t.drag(key('slide-board'), const Offset(-100, 0));
          await ready(find.byType(LevelResult));
          await picture('04-slide-win');
          await t.pump(const Duration(seconds: 6));
          await t.pumpAndSettle();
          expect(find.byType(LevelResult), findsNothing);
          await picture('05-slide-transition');
          for (
            var i = 0;
            i < 26 && key('slide-board').hitTestable().evaluate().isEmpty;
            i++
          ) {
            await t.pump(const Duration(milliseconds: 200));
          }
          expect(key('slide-board').hitTestable(), findsOneWidget);
          await picture('06-slide-level-two');
          LevelResult.effects = oldEffects;
        }
      }
      await captureFruitAid();
    },
    skip: out.isEmpty,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}

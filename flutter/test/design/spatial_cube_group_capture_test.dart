import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cube_route/screen.dart';
import 'package:psygames_flutter/games/puzzles/fixed_task.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const out = String.fromEnvironment('SPATIAL_CUBE_GROUP_CAPTURE_DIR');
const icons = String.fromEnvironment('SPATIAL_CUBE_MODE_ICONS_DIR');
const classicRoute = '/games/puzzles?mode=Cube';

void main() {
  Future<void> fonts(WidgetTester t) => t.runAsync(() async {
    final material = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(Future.value(material))).load();
    final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (!arial.existsSync()) return;
    final data = arial.readAsBytesSync().buffer.asByteData();
    for (final family in [
      'Ahem',
      'Roboto',
      '.SF Pro Text',
      '.SF Pro Display',
    ]) {
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
  });

  Future<void> ready(WidgetTester t, Finder finder) async {
    for (var i = 0; i < 100; i++) {
      await t.pump(const Duration(milliseconds: 60));
      if (finder.evaluate().isNotEmpty) return;
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
    }
    expect(finder, findsOneWidget);
  }

  Future<void> save(
    WidgetTester t,
    GlobalKey key,
    String path,
    double ratio,
  ) async {
    await t.runAsync(
      () => Future.wait([
        for (final e in find.byType(Image).evaluate())
          if ((e.widget as Image).image is AssetImage ||
              (e.widget as Image).image is ExactAssetImage)
            precacheImage((e.widget as Image).image, e),
      ]),
    );
    await t.pump(const Duration(milliseconds: 320));
    expect(t.takeException(), isNull, reason: path);
    await t.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final pixels = await boundary.toImage(pixelRatio: ratio);
      try {
        final png = (await pixels.toByteData(format: ui.ImageByteFormat.png))!;
        final target = File(path);
        target.parent.createSync(recursive: true);
        await target.writeAsBytes(png.buffer.asUint8List());
      } finally {
        pixels.dispose();
      }
    });
  }

  testWidgets('make two mode icons from their real boards', (t) async {
    await fonts(t);
    const brightness = Brightness.light;
    final theme = applyUiTemplate(
      classicShellTheme(brightness),
      UiTemplate.aurora,
    );
    final frame = GlobalKey();
    for (final mode in CubeRouteMode.values) {
      final dots = mode == CubeRouteMode.dots;
      final puzzle = CubeRoutePuzzle(
        mode,
        (dots ? markedCubeBoards : numberedCubeBoards).first,
      );
      final from = puzzle.start;
      final current = puzzle.move(from, dots ? 7 : 1)!;
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Center(
            child: RepaintBoundary(
              key: frame,
              child: ColoredBox(
                color: GameColors.crystalBoard(
                  GameColors.aurora(brightness),
                  brightness,
                ).cellAlt,
                child: SizedBox.square(
                  dimension: 128,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Center(
                      child: CubeRouteField(
                        puzzle: puzzle,
                        current: current,
                        side: 41,
                        route: [from.cell, current.cell],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final suffix = dots ? 'dots' : 'numbers';
      await save(t, frame, '$icons/cube-route-$suffix.png', 2);
    }
  }, skip: icons.isEmpty);

  testWidgets('capture the real cube group and its three playable boards', (
    t,
  ) async {
    await fonts(t);
    await L.load('ru');
    t.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 60, bottom: 34);
    addTearDown(t.view.reset);
    addTearDown(GamePreset.clear);
    final frame = GlobalKey();
    Future<SharedState> mount(Widget Function(SharedState) build) async {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await t.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.aurora,
            ),
            home: build(state),
          ),
        ),
      );
      return state;
    }

    await mount((state) => SpatialHubScreen(state: state, onOpen: (_) {}));
    final search = find.byKey(const ValueKey('hub-search'));
    await ready(t, search);
    await t.enterText(search, 'Куб по полю');
    final group = find.byKey(const ValueKey('hub-card-$classicRoute'));
    await ready(t, group);
    await t.ensureVisible(group);
    await t.tap(group);
    await t.pumpAndSettle();
    final picker = t.widget<GameModeList>(find.byType(GameModeList));
    expect(picker.options.map((option) => option.name), [
      'Куб по полю',
      'Путь кубика',
      'Путь кубика II',
    ]);
    await save(t, frame, '$out/cube-group-picker.png', 2);

    GamePreset.set({'auto': '1'});
    final library = File('build/tatham/libtatham.dylib').absolute.path;
    expect(
      File(library).existsSync(),
      isTrue,
      reason: 'build the real Tatham engine first',
    );
    await mount(
      (state) => AuroraGameScope(
        route: classicRoute,
        child: PuzzlesScreen(
          state: state,
          mode: 'Cube',
          libraryPath: library,
          seed: 20261011,
          fixedTask: const FixedPuzzleTask(
            id: 'classic-cube-preview',
            mode: 'Cube',
            params: 'c4x4',
            seed: 20261011,
            level: 1,
          ),
        ),
      ),
    );
    await ready(t, find.byKey(const ValueKey('board')));
    await save(t, frame, '$out/cube-group-collect.png', 2);

    for (final mode in CubeRouteMode.values) {
      await mount(
        (state) => AuroraGameScope(
          route: mode.route,
          child: CubeRouteScreen(state: state, mode: mode),
        ),
      );
      await ready(t, find.byKey(const ValueKey('cube-route-field')));
      final name = mode == CubeRouteMode.dots ? 'dots' : 'numbers';
      await save(t, frame, '$out/cube-group-$name.png', 2);
    }
  }, skip: out.isEmpty);
}

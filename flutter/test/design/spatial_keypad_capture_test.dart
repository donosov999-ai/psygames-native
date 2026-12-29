import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cube_route/screen.dart';
import 'package:psygames_flutter/games/flip/switch_panel.dart';
import 'package:psygames_flutter/games/spatial_lab/tile_variants.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const captureDir = String.fromEnvironment('SPATIAL_KEYPAD_CAPTURE_DIR');

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'capture the Russian ${brightness.name} keypad with the first key selected',
      (t) async {
        await t.runAsync(() async {
          final icons = await rootBundle.load(
            'fonts/MaterialIcons-Regular.otf',
          );
          await (FontLoader(
            'MaterialIcons',
          )..addFont(Future.value(icons))).load();
          final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
          if (!arial.existsSync()) return;
          final font = arial.readAsBytesSync().buffer.asByteData();
          for (final family in [
            'Ahem',
            'Roboto',
            '.SF Pro Text',
            '.SF Pro Display',
          ]) {
            await (FontLoader(family)..addFont(Future.value(font))).load();
          }
        });
        await L.load('ru');
        t.view
          ..physicalSize = const Size(402, 874)
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(top: 60, bottom: 34);
        addTearDown(t.view.reset);
        addTearDown(GamePreset.clear);
        GamePreset.set({'auto': '1'});
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        final frame = GlobalKey();
        for (final scene in [
          (
            name: 'keypad',
            route: keypadRoute,
            tap: 'tile-variant-0',
            hint: 'keypad-inline-rule',
            hintText: 'Меняй соседние клавиши, если их сумма 9–11.',
            child: TileVariantScreen(state: state, variant: TileVariant.keypad),
          ),
          (
            name: 'switch-panel',
            route: switchPanelRoute,
            tap: 'switch-panel-1',
            hint: 'switch-panel-inline-rule',
            hintText: 'Нажми две крайние клетки тройки по прямой.',
            child: SwitchPanelScreen(state: state),
          ),
          (
            name: 'cube-marked',
            route: markedCubeRoute,
            tap: 'cube-route-7',
            hint: 'cube-route-inline-rule',
            hintText: 'Точка — сверху 1. Без точки — другая грань.',
            child: CubeRouteScreen(state: state, mode: CubeRouteMode.dots),
          ),
          (
            name: 'cube-face',
            route: numberedCubeRoute,
            tap: 'cube-route-1',
            hint: 'cube-route-inline-rule',
            hintText: 'Верхняя грань совпадает с числом на клетке.',
            child: CubeRouteScreen(state: state, mode: CubeRouteMode.faces),
          ),
        ]) {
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
                home: AuroraGameScope(
                  key: ValueKey(scene.route),
                  route: scene.route,
                  child: scene.child,
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.tap(find.byKey(ValueKey(scene.tap)));
          await t.runAsync(() async {
            await Future.wait([
              for (final e in find.byType(Image).evaluate())
                if ((e.widget as Image).image is AssetImage ||
                    (e.widget as Image).image is ExactAssetImage)
                  precacheImage((e.widget as Image).image, e),
            ]);
          });
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(
            find.descendant(
              of: find.byKey(ValueKey(scene.hint)),
              matching: find.text(scene.hintText),
            ),
            findsOneWidget,
          );
          if (scene.name.startsWith('cube-')) {
            expect(
              find.byKey(const ValueKey('cube-route-trail')),
              findsOneWidget,
            );
          }
          await t.runAsync(() async {
            final boundary =
                frame.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final pixels = await boundary.toImage(pixelRatio: 3);
            try {
              final png = (await pixels.toByteData(
                format: ui.ImageByteFormat.png,
              ))!;
              Directory(captureDir).createSync(recursive: true);
              final suffix = brightness == Brightness.light ? '' : '-dark';
              final name = '${scene.name}-after$suffix';
              await File('$captureDir/$name.png')
                  .writeAsBytes(png.buffer.asUint8List());
            } finally {
              pixels.dispose();
            }
          });
        }
      },
      skip: captureDir.isEmpty,
    );
  }
}

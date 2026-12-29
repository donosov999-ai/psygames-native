import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_loop_editor/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const out = String.fromEnvironment('SPATIAL_LOOP_CAPTURE_DIR');

void main() {
  testWidgets('capture all four live loop fields and a completed snake', (
    t,
  ) async {
    await t.runAsync(() async {
      final material = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(material))).load();
      final arial = File('/System/Library/Fonts/Supplemental/Arial.ttf');
      if (!arial.existsSync()) return;
      final data = arial.readAsBytesSync().buffer.asByteData();
      for (final font in [
        'Ahem',
        'Roboto',
        '.SF Pro Text',
        '.SF Pro Display',
      ]) {
        await (FontLoader(font)..addFont(Future.value(data))).load();
      }
    });
    await L.load('ru');
    t.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 60, bottom: 34);
    addTearDown(t.view.reset);
    addTearDown(GamePreset.clear);
    final frame = GlobalKey();
    Future<void> tap(int cell) async {
      final tile = find.byKey(ValueKey('loop-editor-cell-$cell'));
      expect(
        t.widget<OutlinedButton>(tile).onPressed,
        isNotNull,
        reason: 'tile $cell',
      );
      await t.tap(tile);
      await t.pump();
    }

    Future<void> capture(String name) async {
      await t.runAsync(
        () => Future.wait([
          for (final e in find.byType(Image).evaluate())
            if ((e.widget as Image).image is AssetImage ||
                (e.widget as Image).image is ExactAssetImage)
              precacheImage((e.widget as Image).image, e),
        ]),
      );
      await t.pump(const Duration(milliseconds: 250));
      expect(t.takeException(), isNull, reason: name);
      await t.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = await boundary.toImage(pixelRatio: 3);
        try {
          final bytes = (await pixels.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          Directory(out).createSync(recursive: true);
          await File('$out/$name.png').writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          pixels.dispose();
        }
      });
    }

    const solution = [0, 1, 2, 3, 8, 9, 14, 19, 24, 23, 22, 17, 16, 11, 10, 5];
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final (mode, route, name, prefix) in [
        (
          LoopEditorMode.sections,
          sectionSnakeRoute,
          'section-snake',
          solution.take(7),
        ),
        (LoopEditorMode.city, cityWallRoute, 'city-wall', [0, 1, 2, 3, 7, 11]),
        (
          LoopEditorMode.robots,
          robotLoopRoute,
          'robot-loop',
          [4, 8, 9, 5, 6, 10],
        ),
        (LoopEditorMode.cube, cubeNumberLoopRoute, 'cube-number-loop', [0, 2]),
      ]) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        GamePreset.set({'auto': '1'});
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
                route: route,
                child: LoopEditorScreen(state: state, mode: mode),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (brightness == Brightness.light) {
          await tap(0);
          await capture('$name-after');
          await t.tap(find.text(L.t('btn_undo')));
          await t.pumpAndSettle();
        }
        for (final cell in prefix) {
          await tap(cell);
        }
        final suffix = brightness == Brightness.dark ? '-dark' : '';
        await capture('$name-path$suffix');
        if (mode == LoopEditorMode.sections && brightness == Brightness.light) {
          for (final cell in [
            ...solution.skip(prefix.length),
            solution.first,
          ]) {
            await tap(cell);
          }
          await t.pumpAndSettle();
          expect(
            state.get('psygames_${sectionSnakeKey}_level___shared__'),
            '2',
          );
          await capture('section-snake-solved');
        }
      }
    }
  }, skip: out.isEmpty);
}

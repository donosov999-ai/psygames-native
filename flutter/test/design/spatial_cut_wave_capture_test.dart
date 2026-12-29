import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_cuts/grid_cuts.dart';
import 'package:psygames_flutter/games/spatial_cuts/hex_reassembly.dart';
import 'package:psygames_flutter/games/spatial_cuts/screen.dart';
import 'package:psygames_flutter/games/spatial_cuts/triangular_cuts.dart';
import 'package:psygames_flutter/games/spatial_cuts/triangular_screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../spatial_hex_reassembly_test.dart' show cutFirstHexBoard;

const _out = String.fromEnvironment('SPATIAL_GEOMETRY_CAPTURE_DIR');

void main() {
  testWidgets('capture five geometry games in both Aurora themes', (t) async {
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
    Future<void> capture(String name) async {
      await t.runAsync(
        () => Future.wait([
          for (final e in find.byType(Image).evaluate())
            if ((e.widget as Image).image is AssetImage ||
                (e.widget as Image).image is ExactAssetImage)
              precacheImage((e.widget as Image).image, e),
        ]),
      );
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull, reason: name);
      await t.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = await boundary.toImage(pixelRatio: 3);
        try {
          final bytes = (await pixels.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          Directory(_out).createSync(recursive: true);
          await File('$_out/$name.png')
              .writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          pixels.dispose();
        }
      });
    }

    for (final brightness in Brightness.values) {
      final suffix = brightness == Brightness.dark ? '-dark' : '';
      for (final (route, name) in [
        (arithmeticCutsRoute, 'triangle'),
        (similarCutsRoute, 'similar'),
        (cornerCutsRoute, 'corners'),
        (tenCutsRoute, 'ten'),
        (hexReassemblyRoute, 'hex'),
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
                child: switch (route) {
                  arithmeticCutsRoute => TriangleCutScreen(
                    state: state,
                    mode: TriangleCutMode.areas,
                  ),
                  similarCutsRoute => TriangleCutScreen(
                    state: state,
                    mode: TriangleCutMode.similar,
                  ),
                  cornerCutsRoute => GridCutScreen(
                    state: state,
                    mode: GridCutMode.corners,
                  ),
                  tenCutsRoute => GridCutScreen(
                    state: state,
                    mode: GridCutMode.ten,
                  ),
                  _ => HexReassemblyScreen(state: state),
                },
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (route == hexReassemblyRoute) await cutFirstHexBoard(t);
        expect(find.text(L.t('check')), findsNothing);
        await capture('$name-after$suffix');
        if (suffix.isNotEmpty) continue;
        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          await t.ensureVisible(target);
          await t.tap(target);
          await t.pumpAndSettle();
        }

        switch (route) {
          case arithmeticCutsRoute:
            await tap('tri-cut-pos-2');
            await tap('tri-cut-apply');
            await tap('tri-cut-axis-1');
            await tap('tri-cut-pos-1');
          case similarCutsRoute:
            await tap('tri-cut-pos-3');
          case cornerCutsRoute:
            await tap('spatial-cut-0');
            await tap('spatial-cut-1');
          case tenCutsRoute:
            final board = tenCutBoards.first;
            final cell = board.cells.first;
            await tap('spatial-cut-$cell');
            final neighbor = cutNeighbors(
              board,
              cell,
            ).firstWhere(board.cells.contains);
            await tap('spatial-cut-$neighbor');
          case hexReassemblyRoute:
            await tap('hex-reassembly-piece-1');
        }
        await capture('$name-work');
      }
    }
  }, skip: _out.isEmpty);
}

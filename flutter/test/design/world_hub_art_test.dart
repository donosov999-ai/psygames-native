import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/rectangle_modes.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/shell/hub_art.dart';

import '../support/spatial_frame_capture.dart';
import 'package:psygames_flutter/games/sudoku/hub_families.dart';

import '../support/sudoku_hub.dart';

const _output = String.fromEnvironment('WORLD_ART_REVIEW_DIR');

/// В длинном списке обложки ужаты под размер плитки.
String? _assetOf(ImageProvider image) => switch (image) {
  ResizeImage(:final AssetImage imageProvider) => imageProvider.assetName,
  AssetImage(:final assetName) => assetName,
  _ => null,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Every new mode and family has bundled art in both themes', () async {
    final art = await HubArt.load();
    // У «Расставь по полю» своей картинки нет: там обложка «Кошек».
    final families = [
      for (final group in sudokuHubFamilies)
        if (group.titleKey != 'sudokuHubPlace') group,
    ];
    expect(
      (art['byFamily'] as Map).keys,
      unorderedEquals(families.map((g) => g.titleKey)),
    );
    expect(
      (art['worldByRoute'] as Map).keys,
      unorderedEquals(worldModes.map((m) => m.route)),
    );

    Future<void> decode(String? asset, int side) async {
      expect(asset, startsWith('assets/world_art/'));
      final data = await rootBundle.load(asset!);
      final decoder = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await decoder.getNextFrame();
      expect(frame.image.width, side, reason: asset);
      expect(frame.image.height, side, reason: asset);
      frame.image.dispose();
      decoder.dispose();
    }

    for (final look in Brightness.values) {
      for (final group in families) {
        await decode(HubArt.family(art, group.titleKey, look), 256);
      }
      for (final mode in worldModes) {
        final asset =
            ((art['worldByRoute'] as Map)[mode.route] as Map)[look.name]
                as String;
        await decode(asset, 128);
      }
      expect(HubArt.family(art, 'puzzlesRectangles', look), isNull);
      expect(
        HubArt.resolve(art, '/games/puzzles?mode=Rectangles', look),
        contains('rectangles.webp'),
      );
    }
  });

  for (final look in Brightness.values) {
    testWidgets(
      '${look.name}: every card and actual mode icon appear in the hub',
      (t) async {
        final shots = SpatialFrameCapture(t, _output);
        await shots.prepare();
        t.view.physicalSize = look == Brightness.dark
            ? const Size(312, 730)
            : const Size(402, 874);
        await shots.open('/games/sudoku-hub', look, autoStart: false);
        final data = (await t.runAsync(HubArt.load))!;
        for (final group in sudokuHubFamilies) {
          final route = group.routes.first;
          final card = find.byKey(ValueKey('hub-card-$route'));
          await t.scrollUntilVisible(
            card,
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          final asset = HubArt.family(data, group.titleKey, look);
          Finder artIn(Finder root, String? file) => find.descendant(
            of: root,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Image && _assetOf(widget.image) == file,
            ),
          );
          // У «Расставь по полю» своей общей картинки нет, стоит обложка первой игры.
          expect(
            artIn(card, asset ?? HubArt.resolve(data, route, look)),
            findsOneWidget,
          );
          if (group.titleKey == 'worldLineLogicFamily') {
            if (_output.isNotEmpty) await shots.save('hub-${look.name}');
            await t.tap(card.hitTestable());
            await t.pumpAndSettle();
            final row = find.byKey(ValueKey('hub-mode-$route'));
            final modeArt = HubArt.resolve(data, route, look);
            expect(modeArt, startsWith('assets/world_art/'));
            expect(modeArt, isNot(asset));
            expect(artIn(row, modeArt), findsOneWidget);
            if (_output.isNotEmpty) await shots.save('modes-${look.name}');
            Navigator.of(t.element(row)).pop();
            await t.pumpAndSettle();
          }
        }
      },
    );

    testWidgets('${look.name}: catalogue captures all four Rectangle modes', (
      t,
    ) async {
      final shots = SpatialFrameCapture(t, _output);
      await shots.prepare();
      t.view.physicalSize = look == Brightness.dark
          ? const Size(312, 730)
          : const Size(402, 874);
      for (final (index, route) in rectangleModes.routes.indexed) {
        await shots.open('/games/sudoku-hub', look, autoStart: false);
        final card = find.byKey(
          ValueKey('hub-card-${sudokuHubCard(route)}'),
        );
        await t.scrollUntilVisible(
          card,
            180,
          scrollable: find.byType(Scrollable).first,
        );
          await t.pumpAndSettle();
        await t.tap(card.hitTestable());
        await t.pumpAndSettle();
        if (index != 0) {
          final row = find.byKey(ValueKey('hub-mode-$route'));
          await showHubMode(t, route);
          await t.ensureVisible(row);
          await t.pumpAndSettle();
          await t.tap(row.hitTestable());
          await t.pumpAndSettle();
        }
        expect(
          find.byKey(const Key('hub-mode-play')).hitTestable(),
          findsOneWidget,
        );
        if (_output.isNotEmpty) {
          await shots.save('rectangle-${index + 1}-${look.name}');
        }
      }
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/deshon_screen.dart';
import 'package:psygames_flutter/games/pentomino/garland_screen.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_screen.dart';
import 'package:psygames_flutter/games/pentomino/placement_variants.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings_screen.dart';
import 'package:psygames_flutter/games/pentomino/statue_park_screen.dart';
import 'package:psygames_flutter/shell/level_result.dart';

import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('PLACEMENT_REVIEW_OUTPUT');
const _selected = String.fromEnvironment('PLACEMENT_REVIEW_MODES');

void main() {
  if (_output.isEmpty) {
    test('manual placement variant review', () {}, skip: true);
    return;
  }

  for (final (slug, route) in [
    for (final mode in PlacementVariant.values) (mode.slug, mode.route),
    ('pentominous-deshon', deshonRoute),
    ('pento-paint', pentoPaintRoute),
    for (final mode in PlanetMode.values) (mode.slug, mode.route),
    ('pentasight-tetrasight', garlandRoute),
    ('pentonuri-romanis', pentonuriRoute),
    for (final mode in StatueParkMode.values) (mode.slug, mode.route),
  ]) {
    if (_selected.isNotEmpty && !_selected.split(',').contains(slug)) continue;
    testWidgets('$slug on both phone sizes', (tester) async {
      final previousEffects = LevelResult.effects;
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = previousEffects);
      final capture = SpatialFrameCapture(tester, _output);
      await capture.prepare();
      for (final (size, theme) in [
        (const Size(402, 874), Brightness.dark),
        (const Size(312, 730), Brightness.light),
      ]) {
        tester.view.physicalSize = size;
        await capture.open(route, theme, autoStart: false);
        final prefix = '$slug-${size.width.toInt()}-${theme.name}';
        if (PlacementVariant.values.any((mode) => mode.slug == slug)) {
          expect(find.byKey(const Key('pento-preview-pieces')), findsOneWidget);
        }
        await capture.save('$prefix-entry');
        await capture.tap('sorting-ranked-start');
        await capture.save('$prefix-board');
        final placement = PlacementVariant.values
            .where((mode) => mode.slug == slug)
            .firstOrNull;
        if (placement != null) {
          final level = placement.levels.first;
          final board = level.puzzle;
          await capture.tap(
            'pento-cell-${board.width - 1}-${board.height - 1}',
          );
          await capture.save('$prefix-error');
          for (final (index, move) in level.solution.indexed) {
            for (var turn = 0; turn < move.turns; turn++) {
              await capture.tap('pento-rotate');
            }
            if (move.mirror) await capture.tap('pento-mirror');
            final cell = 'pento-cell-${move.cell.x}-${move.cell.y}';
            if (index == level.solution.length - 1) {
              await capture.winAfter(cell, '$prefix-win');
            } else {
              await capture.tap(cell);
            }
          }
        }
      }
    });
  }
}

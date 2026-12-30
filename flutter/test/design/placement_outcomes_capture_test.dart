import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/deshon_course.dart';
import 'package:psygames_flutter/games/pentomino/deshon_screen.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/neptune_course.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_course.dart';
import 'package:psygames_flutter/games/pentomino/pento_paint_screen.dart';
import 'package:psygames_flutter/games/pentomino/pentonuri_course.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings_screen.dart';
import 'package:psygames_flutter/games/pentomino/venus_course.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';

import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('PLACEMENT_REVIEW_OUTPUT');

void main() {
  if (_output.isEmpty) {
    test('manual placement outcome review', () {}, skip: true);
    return;
  }

  for (final (size, theme) in [
    (const Size(312, 730), Brightness.light),
    (const Size(402, 874), Brightness.dark),
  ]) {
    final suffix = '${size.width.toInt()}-${theme.name}';

    Future<SpatialFrameCapture> prepare(
      WidgetTester tester,
      String route,
    ) async {
      final capture = SpatialFrameCapture(tester, _output);
      await capture.prepare();
      tester.view.physicalSize = size;
      final previousEffects = LevelResult.effects;
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = previousEffects);
      await _start(capture, route, theme);
      return capture;
    }

    testWidgets('Deshon shows a wrong partition and a win at $suffix', (
      tester,
    ) async {
      final capture = await prepare(tester, deshonRoute);
      final level = deshonCourse.first;
      for (var y = 0; y < level.puzzle.height; y++) {
        for (var x = 0; x < level.puzzle.width; x++) {
          await capture.tap('deshon-cell-$x-$y');
        }
      }
      expect(find.text(L.t('incorrect')), findsOneWidget);
      await capture.save('pentominous-deshon-$suffix-error');
      await _start(capture, deshonRoute, theme);
      final steps = _ordered(
        level.solution,
        (a, b) => (a.x - b.x).abs() + (a.y - b.y).abs() == 1,
      );
      await _play(
        capture,
        steps.map((cell) => 'deshon-cell-${cell.x}-${cell.y}').toList(),
        'pentominous-deshon-$suffix-win',
      );
    });

    for (final (slug, route, level) in [
      ('pento-paint', pentoPaintRoute, pentoPaintCourse.first),
      ('pentonuri-romanis', pentonuriRoute, pentonuriCourse.first),
    ]) {
      testWidgets('$slug confirms both stages at $suffix', (tester) async {
        final capture = await prepare(tester, route);
        final puzzle = level.puzzle;
        for (var y = 0; y < puzzle.height; y++) {
          for (var x = 0; x < puzzle.width; x++) {
            await capture.tap('pento-paint-cell-$x-$y');
          }
        }
        expect(find.text(L.t('incorrect')), findsOneWidget);
        await capture.save('$slug-$suffix-error');
        await _start(capture, route, theme);
        final groups = _ordered(
          level.solution,
          (a, b) => (a.x - b.x).abs() + (a.y - b.y).abs() == 1,
        );
        await _play(
          capture,
          [
            ...level.painted,
            ...groups,
          ].map((cell) => 'pento-paint-cell-${cell.x}-${cell.y}').toList(),
          '$slug-$suffix-win',
        );
      });
    }

    for (final mode in PlanetMode.values) {
      testWidgets('${mode.slug} shows a completed field at $suffix', (
        tester,
      ) async {
        final capture = await prepare(tester, mode.route);
        final neptune = mode == PlanetMode.neptune;
        final rings = neptune
            ? neptuneCourse.first.solution
            : venusCourse.first.solution;
        const field = 'planet-rings-field';
        final finder = find.byKey(const ValueKey(field));
        if (!neptune) {
          for (final cell in venusCourse.first.start.cells) {
            await tester.tapAt(
              _planetPoint(tester, finder, venusCourse.first.start, cell),
            );
            await tester.pumpAndSettle();
          }
          expect(find.text(L.t('incorrect')), findsOneWidget);
          await capture.save('${mode.slug}-$suffix-error');
          await _start(capture, mode.route, theme);
        }
        for (final ring in [1, 2]) {
          await tester.tap(
            find.text(L.t(ring == 1 ? 'wwPlanetMiddle' : 'wwPlanetOuter')),
          );
          await tester.pumpAndSettle();
          for (var shift = 0; shift < rings.offsets[ring]; shift++) {
            await capture.tap('planet-turn-right');
          }
        }
        final cells = neptune
            ? neptuneCourse.first.shaded.toList()
            : _ordered(venusCourse.first.regions, rings.touches);
        for (final cell in cells.take(cells.length - 1)) {
          await tester.tapAt(_planetPoint(tester, finder, rings, cell));
          await tester.pumpAndSettle();
        }
        await capture.winAfter(
          field,
          '${mode.slug}-$suffix-win',
          position: _planetPoint(tester, finder, rings, cells.last),
        );
      });
    }
  }
}

Future<void> _start(
  SpatialFrameCapture capture,
  String route,
  Brightness theme,
) async {
  await capture.open(route, theme, autoStart: false);
  await capture.tap('sorting-ranked-start');
}

Future<void> _play(
  SpatialFrameCapture capture,
  List<String> cells,
  String name,
) async {
  for (final cell in cells.take(cells.length - 1)) {
    await capture.tap(cell);
  }
  await capture.winAfter(cells.last, name);
}

List<Cell> _ordered(
  List<Set<Cell>> regions,
  bool Function(Cell, Cell) touches,
) {
  final out = <Cell>[];
  for (final region in regions) {
    final visited = <Cell>[];
    final remaining = region.toSet();
    while (remaining.isNotEmpty) {
      final next = remaining.firstWhere(
        (cell) =>
            visited.isEmpty || visited.any((prior) => touches(cell, prior)),
      );
      visited.add(next);
      remaining.remove(next);
    }
    out.addAll(visited);
  }
  return out;
}

Offset _planetPoint(
  WidgetTester tester,
  Finder field,
  PlanetRings rings,
  Cell cell,
) {
  final aligned = rings.aligned(cell);
  final radius =
      tester.getSize(field).shortestSide * .48 * (.19 + (aligned.y + .5) * .27);
  final heading = -pi / 2 + (aligned.x + .5) * 2 * pi / rings.sectors;
  return tester.getCenter(field) + Offset.fromDirection(heading, radius);
}

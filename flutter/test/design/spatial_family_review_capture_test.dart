import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cube_route/mode.dart';
import 'package:psygames_flutter/games/spatial_arrow_loop/screen.dart';
import 'package:psygames_flutter/games/spatial_cuts/screen.dart';
import 'package:psygames_flutter/games/spatial_hex_loops/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_symmetry/screen.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/level_map.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_FAMILY_REVIEW_DIR');
const _hub = '/games/spatial-hub';

void main() {
  testWidgets('families show the same setup chrome and the selected board', (
    tester,
  ) async {
    final shots = SpatialFrameCapture(tester, _out);
    await shots.prepare();
    for (final (anchor, file, count) in [
      (classicCubeRoute, 'cubes', 3),
      (fewestCutsRoute, 'cuts', 7),
      (spatialSnakeFamilyRoute, 'snakes', 9),
      ('/games/puzzles?mode=Loopy', 'loops', 9),
    ]) {
      for (final (width, height, theme, suffix) in [
        (402.0, 1280.0, Brightness.light, ''),
        (312.0, 690.0, Brightness.dark, '-dark-312'),
      ]) {
        tester.view.physicalSize = Size(width, height);
        await shots.open(_hub, theme);
        final card = find.byKey(Key('hub-card-$anchor'));
        await Scrollable.ensureVisible(tester.element(card), alignment: .5);
        await tester.pumpAndSettle();
        expect(card.hitTestable(), findsOneWidget);
        await tester.tap(card.hitTestable());
        await tester.pumpAndSettle();
        final list = find.byType(GameModeList);
        final modes = tester.widget<GameModeList>(list).options;
        expect(modes, hasLength(count));
        if (anchor == fewestCutsRoute) {
          expect(find.text('Разрезание фигур'), findsOneWidget);
          expect(modes.first.name, 'Равные части');
        }
        for (final option in modes) {
          expect(
            find.byKey(Key('hub-mode-settings-${option.route}')),
            findsOneWidget,
          );
        }
        final preview = find.byKey(const Key('hub-mode-preview'));
        final label = find.byKey(const Key('hub-mode-active-label'));
        final start = find.byKey(const Key('game-start-face'));
        void assertSelection(HubModeOption option) {
          final trail = find.byKey(Key('hub-family-trail-${option.route}'));
          expect(tester.widget<Text>(label).data, option.name);
          expect(
            find.byKey(Key('hub-mode-field-${option.route}')),
            findsOneWidget,
          );
          expect(trail, findsOneWidget);
          expect(
            tester.getBottomLeft(preview).dy,
            lessThan(tester.getTopLeft(trail).dy),
          );
          expect(
            tester.getBottomLeft(trail).dy,
            lessThan(tester.getTopLeft(list).dy),
          );
          expect(start.hitTestable(), findsOneWidget);
        }

        assertSelection(modes.first);
        await shots.save('$file$suffix');
        if (theme == Brightness.dark) {
          expect(label.hitTestable(), findsOneWidget);
          expect(
            find.byKey(Key('hub-mode-${modes.first.route}')).hitTestable(),
            findsOneWidget,
          );
        }
        if (file != 'cubes' && file != 'cuts') continue;
        final scroll = find
            .descendant(
              of: find.byKey(const Key('hub-family-setup-scroll')),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final option in modes.skip(1)) {
          final row = find.byKey(Key('hub-mode-${option.route}'));
          await Scrollable.ensureVisible(tester.element(row), alignment: .5);
          await tester.pumpAndSettle();
          expect(row.hitTestable(), findsOneWidget);
          await tester.tap(row.hitTestable());
          await tester.pumpAndSettle();
          tester.state<ScrollableState>(scroll).position.jumpTo(0);
          await tester.pumpAndSettle();
          assertSelection(option);
          expect(find.byType(LevelSetupTrail), findsOneWidget);
          await shots.save('$file-mode-${modes.indexOf(option) + 1}$suffix');
        }
      }
    }
  }, skip: _out.isEmpty);

  testWidgets('gameplay changes are readable in light and compact dark', (
    tester,
  ) async {
    final shots = SpatialFrameCapture(tester, _out);
    await shots.prepare();
    for (final (width, height, theme, suffix) in [
      (402.0, 874.0, Brightness.light, ''),
      (312.0, 690.0, Brightness.dark, '-dark-312'),
    ]) {
      tester.view.physicalSize = Size(width, height);
      await shots.open(honeycombLoopsRoute, theme);
      await shots.save('honeycomb$suffix');

      await shots.open(symmetricLineRoute, theme);
      final inventory = find.byKey(const Key('symmetry-inventory'));
      expect(inventory, findsOneWidget);
      expect(
        find.descendant(of: inventory, matching: find.text('Длина')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: inventory, matching: find.text('Осталось')),
        findsOneWidget,
      );
      await shots.save('symmetry$suffix');

      await shots.open(arrowLoopRoute, theme);
      for (final cell in [0, 3, 4, 5, 2, 1]) {
        await shots.tap('spatial-arrow-loop-$cell');
      }
      await shots.tap('arrow-loop-digit-mode');
      for (final (cell, digit) in [1, 0, 2, 2, 0].indexed) {
        await shots.tap('spatial-arrow-loop-$cell');
        await shots.tap('arrow-loop-digit-$digit');
      }
      await shots.tap('spatial-arrow-loop-2');
      await shots.save('arrow-digits$suffix');
    }
  }, skip: _out.isEmpty);
}

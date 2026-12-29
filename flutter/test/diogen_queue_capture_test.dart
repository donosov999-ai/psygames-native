import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/deals.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/puzzles/domino_face.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/diogen/logic_view.dart';
import 'package:psygames_flutter/games/diogen/bank.dart';
import 'package:psygames_flutter/games/spatial_polyhedron/screen.dart';
import 'package:psygames_flutter/games/spatial_pyramid/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import 'support/spatial_frame_capture.dart';

const _inventory = String.fromEnvironment('DIOGEN_QUEUE_INVENTORY');
const _output = String.fromEnvironment('DIOGEN_QUEUE_FRAMES');
const _selected = String.fromEnvironment('DIOGEN_QUEUE_NUMBERS');
const _narrow = bool.fromEnvironment('DIOGEN_QUEUE_NARROW');
const _prefs = {
  'language': 'ru',
  'psygames_first_run_done': '1',
  'psygames_active_profile': 'nzt48',
  'psygames_sound_enabled': 'false',
};

void main() {
  if (_inventory.isEmpty || _output.isEmpty || _selected.isEmpty) {
    for (final (mode, solution, id) in [
      ('approximate-pi', '(0+5)/(482-369)*71', 'approximate_pi'),
      ('arithmetic-target', '-1997+1999+2003', 'arithmetic_target'),
    ]) {
      testWidgets('$mode credits a complete expression on the last key', (
        tester,
      ) async {
        final capture = SpatialFrameCapture(tester, '');
        await capture.prepare();
        final state = await capture.open(
          '/games/math-slider?mode=$mode',
          Brightness.light,
          initialPrefs: _prefs,
        );
        expect(find.text('Проверить'), findsNothing);
        await _enterSolution(tester, solution);
        expect((await SharedLevelStore(state).readStars(id))[1], 3);
      });
    }
    return;
  }
  TathamEngine.debugLibraryPath =
      '${Directory.current.path}/build/tatham/libtatham.dylib';
  final inventory = jsonDecode(File(_inventory).readAsStringSync()) as Map;
  final items = (inventory['rows'] as List)
      .cast<Map<String, dynamic>>()
      .toList();
  final selected = _selected.split(',').toSet();
  final captured = items.where((item) => selected.contains(item['reviewNo']));
  if (captured.length != selected.length) {
    throw StateError('An unknown or duplicate review number was requested');
  }

  for (final item in captured) {
    final id = item['reviewNo'] as String;
    final route = item['route'] as String;
    testWidgets('$id ${item['title']}', (tester) async {
      final capture = SpatialFrameCapture(tester, _output);
      await capture.prepare();
      if (_narrow) {
        tester.view.physicalSize = const Size(312, 680);
      }
      final uri = Uri.parse(route);
      final create = HybridApp.native[route] ?? HybridApp.native[uri.path];
      expect(create, isNotNull);
      final state = await capture.open(
        route,
        Brightness.light,
        initialPrefs: _prefs,
        create: (state) {
          GamePreset.set({'auto': '1', ...uri.queryParameters});
          return create!(state);
        },
      );
      if (uri.path == '/games/logical-fleet' && uri.hasQuery) {
        final picker = find.byWidgetPredicate(
          (w) => w is DropdownButton<FleetMode>,
        );
        await tester.tap(picker.hitTestable());
        await tester.pumpAndSettle();
        final row = find.byKey(ValueKey('puzzle-cover-$id')).hitTestable();
        expect(row, findsWidgets);
        await tester.tap(row.last);
        await tester.pumpAndSettle();
      }
      for (final key in ['game-rules-close', 'level-rule-ok']) {
        final close = find.byKey(ValueKey(key)).hitTestable();
        if (close.evaluate().length == 1) {
          await tester.tap(close);
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      expect(find.byType(GameShell), findsWidgets);
      expect(tester.takeException(), isNull);
      if (const {
        '008',
        '020',
        '086',
        '095',
        '099',
        '105',
        '117',
        '014',
        '031',
        '065',
        '072',
        '078',
        '108',
        '120',
        '133',
        '026',
        '073',
        '087',
        '116',
      }.contains(id)) {
        expect(find.text('Проверить'), findsNothing);
      }
      if (id == '002' || id == '097' || id == '108') {
        expect(
          tester.widgetList<GameShell>(find.byType(GameShell)).last.title,
          switch (id) {
            '097' => 'Абордаж',
            '108' => 'Расстояния',
            _ => 'Логический морской бой',
          },
        );
      }
      if (id == '079' || id == '139') {
        expect(find.text('Проверить'), findsNothing);
        expect(
          find.byKey(const ValueKey('challenge-token-0')).hitTestable(),
          findsOneWidget,
        );
      }
      await capture.save('$id-play');
      if (uri.path == '/games/pentomino') {
        final mode = PlacementGoal.values.byName(
          uri.queryParameters['mode'] ?? 'maximal',
        );
        final level = placementCourse[mode]!.first;
        final store = SharedLevelStore(state);
        final key = pentominoLevelKey(mode);
        Finder kit(String key) => find.byKey(ValueKey(key));
        for (final (i, move) in level.solution.indexed) {
          for (var turn = 0; turn < move.turns; turn++) {
            await capture.tap('pento-rotate');
          }
          if (move.mirror) {
            await capture.tap('pento-mirror');
          }
          final target = mode == PlacementGoal.drop
              ? 'pento-drop-column-${move.cell.x}'
              : 'pento-cell-${move.cell.x}-${move.cell.y}';
          final anchor = kit(target);
          await tester.ensureVisible(anchor);
          await tester.tap(anchor.hitTestable());
          await tester.pump();
          if (i == 0 && level.solution.length > 1) {
            await capture.save('$id-piece', settleArt: false);
          }
          await tester.pumpAndSettle();
        }
        expect((await store.readStars(key))[1], greaterThan(0));
        if (level.solution.length == 1) {
          final next = PlacementBoard(placementCourse[mode]![1].puzzle);
          final candidates = [
            for (final cell in next.puzzle.cells)
              for (var turns = 0; turns < (next.puzzle.hex ? 6 : 4); turns++)
                if (next.place(0, cell, turns: turns) case final placed?
                    when !placed.solved)
                  (cell, turns),
          ];
          expect(candidates, isNotEmpty);
          final (cell, turns) = candidates.first;
          for (var i = 0; i < turns; i++) {
            await capture.tap('pento-rotate');
          }
          final target = mode == PlacementGoal.drop
              ? 'pento-drop-column-${cell.x}'
              : 'pento-cell-${cell.x}-${cell.y}';
          await capture.tap(target);
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.key is ValueKey &&
                  (w.key! as ValueKey).value.toString().startsWith(
                    'pento-placed-',
                  ),
            ),
            findsWidgets,
          );
          await capture.save('$id-piece');
        }
        if (id == '129') {
          final alphabet = placementCourse[PlacementGoal.diogen]![9];
          await capture.open(
            route,
            Brightness.light,
            initialPrefs: {
              ..._prefs,
              'psygames_pentomino_diogen_level___shared__': '10',
            },
            create: (state) {
              GamePreset.set({'auto': '1', ...uri.queryParameters});
              return create!(state);
            },
          );
          final move = alphabet.solution.first;
          final anchor = kit('pento-cell-${move.cell.x}-${move.cell.y}');
          await tester.ensureVisible(anchor);
          await tester.tap(anchor.hitTestable());
          await tester.pumpAndSettle();
          expect(
            kit('pento-placed-${move.cell.x}-${move.cell.y}'),
            findsOneWidget,
          );
          await capture.save('$id-letters');
        }
      }
      if (id == '010') {
        for (final (from, to) in [
          ('1-2', '0-0'),
          ('1-5', '1-1'),
          ('2-4', '1-4'),
        ]) {
          await capture.tap('match-slot-$from');
          if (from == '1-2') await capture.save('$id-material');
          await capture.tap('match-slot-$to');
        }
        expect(
          (await SharedLevelStore(state).readStars('matchstick_math'))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
      }
      if (id == '021') {
        for (final digit in ['2', '3', '9', '0']) {
          await capture.tap('digit$digit');
        }
        expect(find.text('MMCCCXC'), findsOneWidget);
        expect(find.byKey(const Key('digit1')).hitTestable(), findsOneWidget);
        expect(find.byKey(const Key('digit0')).hitTestable(), findsOneWidget);
        expect(find.byKey(const Key('erase')).hitTestable(), findsOneWidget);
        await capture.save('$id-material');
        for (var i = 0; i < 4; i++) {
          await capture.tap('erase');
        }
        for (final digit in ['2', '0', '0', '3']) {
          await capture.tap('digit$digit');
        }
        expect(
          (await SharedLevelStore(state).readStars('matchstick_math_roman'))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
      }
      if (id == '013' || id == '075') {
        final (capitals, witness) = id == '013'
            ? ([0, 8], 'AABABBAAB')
            : ([0, 4, 11, 23, 20, 12], 'AAABBACCBBACFDDECCDDEEDDD');
        for (final capital in capitals) {
          expect(find.byKey(ValueKey('map-capital-$capital')), findsOneWidget);
          final cell = find.byKey(ValueKey('map-boundaries-cell-$capital'));
          expect(tester.widget<InkWell>(cell).onTap, isNull);
        }
        for (var country = 0; country < capitals.length; country++) {
          final targets = [
            for (final (cell, char) in witness.codeUnits.indexed)
              if (!capitals.contains(cell) && char - 65 == country) cell,
          ];
          if (targets.isEmpty) continue;
          await capture.tap('map-boundaries-country-$country');
          for (final cell in targets) {
            await capture.tap('map-boundaries-cell-$cell');
          }
          if (country == (id == '013' ? 0 : 1)) {
            await capture.save('$id-material');
          }
        }
        final game = id == '013' ? 'map_boundaries' : 'inland_map';
        expect(
          (await SharedLevelStore(state).readStars(game))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
      }
      if (id == '081') {
        final puzzle = tester
            .widget<LogicBoardView>(find.byType(LogicBoardView))
            .puzzle;
        for (final (index, value) in puzzle.solution.indexed) {
          if (puzzle.givens[index] >= 0) continue;
          await capture.tap('diogen-logic-cell-$index');
          await capture.tap('diogen-logic-value-$value');
          if (index == 12) {
            expect(
              find.byKey(const ValueKey('diogen-street-house-1')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('diogen-street-road-2')),
              findsOneWidget,
            );
            await capture.save('$id-material');
          }
        }
        expect(
          (await SharedLevelStore(state).readStars('street_map'))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
      }
      if (id == '092') {
        await capture.tap('loop-editor-view-1');
        for (final cell in [4, 5, 7, 6, 4]) {
          await capture.tap('loop-editor-cell-$cell');
        }
        expect(
          (await SharedLevelStore(state)
              .readStars('spatial_cube_number_loop'))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
        await capture.tap('level-result-next');
        await capture.tap('loop-editor-cell-0');
        await capture.tap('loop-editor-cell-2');
        await capture.tap('loop-editor-view-1');
        await capture.tap('loop-editor-cell-6');
        expect(find.byKey(const ValueKey('loop-cube-face-6')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('loop-cube-overview')),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.arrow_downward), findsWidgets);
        await capture.save('$id-material');
      }
      if (const {'014', '065', '072', '108', '120'}.contains(id)) {
        final mode = FleetMode.values.firstWhere((mode) => mode.id == id);
        final puzzle = fleetDeals(mode).first;
        final marks = switch (id) {
          '014' => [
            (0, 0, 1),
            (0, 1, 1),
            (0, 2, 1),
            (0, 4, 2),
            (1, 4, 2),
            (2, 4, 2),
          ],
          '065' => [
            (6, 4, 1),
            (6, 5, 1),
            (6, 6, 1),
            (3, 6, 2),
            (4, 6, 2),
            (5, 6, 2),
            (4, 0, 3),
            (4, 1, 3),
            (4, 2, 3),
          ],
          _ => [(0, 0, 1), (0, 1, 1), if (id != '120') (0, 2, 1)],
        };
        for (final (row, col, color) in marks) {
          if (!puzzle.locked((row: row, column: col))) {
            await capture.tap('fleet-tool-$color');
            await capture.tap('fleet-$row-$col');
          }
          expect(find.byKey(ValueKey('fleet-hull-$row-$col')), findsOneWidget);
        }
        if (id == '120') {
          await capture.tap('fleet-heading-right');
          await capture.tap('fleet-0-1');
          final cell = find.byKey(const ValueKey('fleet-0-1'));
          expect(
            find.descendant(
              of: cell,
              matching: find.byIcon(Icons.arrow_forward_rounded),
            ),
            findsOneWidget,
          );
        }
        if (id == '108') {
          final cell = puzzle.distances.keys.first;
          expect(
            find.byKey(ValueKey('fleet-distance-${cell.row}-${cell.column}')),
            findsOneWidget,
          );
        }
        await capture.tap('fleet-tool-${puzzle.fleets.length + 1}');
        const water = (row: 1, column: 0);
        if (!puzzle.locked(water)) await capture.tap('fleet-1-0');
        await capture.save('$id-naval');
      }
      if (id == '031') {
        for (final key in ['fleet-0-0', 'fleet-0-1', 'fleet-0-2']) {
          await capture.tap(key);
        }
        await capture.tap('fleet-chess-rook');
        await capture.tap('fleet-6-6');
        expect(find.byKey(const ValueKey('fleet-hull-0-1')), findsOneWidget);
        await capture.save('$id-naval');
      }
      if (id == '078') {
        for (final (row, col, heading, length) in [
          (0, 1, 'down', 3),
          (0, 3, 'down', 2),
        ]) {
          await capture.tap('observer-length-$length');
          await capture.tap('observer-heading-$heading');
          await capture.tap('observer-point-$row-$col');
        }
        final observer = fleetDeals(FleetMode.observers).first.observers.first;
        await capture.tap('observer-point-${observer.row}-${observer.column}');
        expect(find.byKey(const ValueKey('observer-hull-1-1')), findsOneWidget);
        expect(find.byIcon(Icons.visibility_outlined), findsWidgets);
        await capture.save('$id-naval');
      }
      if (id == '133') {
        await capture.tap('fleet-photo-A');
        expect(find.byKey(const Key('fleet-photo-preview')), findsOneWidget);
        await capture.tap('fleet-2-3');
        expect(find.byKey(const Key('fleet-photo-preview')), findsNothing);
        await capture.tap('fleet-photo-B');
        await capture.tap('fleet-rotate-photo');
        await capture.save('$id-photo');
        await capture.tap('fleet-0-0');
        expect(find.byKey(const Key('fleet-photo-preview')), findsNothing);
        await capture.save('$id-naval');
      }
      if (const {'026', '073', '087', '116'}.contains(id)) {
        final (mode, tile, a, b) = switch (id) {
          '026' => ('equations', '4-7', 0, 8),
          '073' => ('abc', '1-5', 1, 2),
          '087' => ('sums', '0-1', 0, 1),
          _ => ('loop', '1-2', 0, 1),
        };
        await capture.tap('domino-$mode-tile-$tile');
        if (id == '026') await capture.tap('domino-$mode-flip');
        await capture.tap('domino-$mode-cell-$a');
        if (id != '026') await capture.tap('domino-$mode-cell-$b');
        for (final i in [a, b]) {
          final half = find.descendant(
            of: find.byKey(ValueKey('domino-$mode-cell-$i')),
            matching: find.byType(DominoFace),
          );
          expect(tester.widget<DominoFace>(half).asDigit, id == '026');
        }
        await capture.save('$id-tiles');
      }
      if (id == '008') {
        expect(find.byIcon(Icons.calculate_outlined), findsOneWidget);
        expect(find.byIcon(Icons.phone_android_rounded), findsOneWidget);
        await capture.tap('tile-variant-0');
        await capture.tap('tile-variant-3');
        expect(
          (await SharedLevelStore(state).readStars('spatial_keypad_swap'))[1],
          greaterThan(0),
        );
        await capture.save('$id-won');
      }
      if (id == '020') {
        for (final index in [2, 2, 5, 5, 7, 7]) {
          await capture.tap('pinball-mirror-$index');
        }
        await capture.tap('pinball-start-2');
        await tester.tap(find.byKey(const ValueKey('pinball-shoot')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 235));
        await capture.save('$id-active', settleArt: false);
        await tester.pumpAndSettle();
        expect(
          (await SharedLevelStore(state).readStars('spatial_pinball'))[1],
          greaterThan(0),
        );
      }
      if (id == '086') {
        final field = find.byKey(const Key('board'));
        final paint = find.descendant(
          of: field,
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is PuzzlePainter,
          ),
        );
        final painter =
            tester.widget<CustomPaint>(paint).painter! as PuzzlePainter;
        expect(painter.frame.ops.whereType<OpPoly>(), isNotEmpty);
        final bounds = tester.getRect(field);
        final viewport = PuzzleViewport.fit(
          bounds.size,
          painter.engineSize,
          painter.viewport,
        );
        final step = (painter.engineSize.w - 1) / 6.5;
        final start =
            bounds.topLeft +
            viewport.origin +
            Offset(step * 1.25, step * 1.25) * viewport.scale;
        final end = start + Offset(step, step) * viewport.scale;
        final drag = await tester.startGesture(start);
        await drag.moveTo((start + end) / 2);
        await drag.moveTo(end);
        await drag.up();
        await tester.pumpAndSettle();
        final after =
            tester.widget<CustomPaint>(paint).painter! as PuzzlePainter;
        expect(
          after.frame.ops.whereType<OpRect>().any((op) => op.colour == 100),
          isTrue,
        );
        await capture.save('$id-active');
      }
      if (id == '095' || id == '099') {
        final path = id == '095'
            ? [0, 1, 2, 3, 7, 11, 10, 14, 13, 12, 8, 4]
            : [0, 1, 5, 6, 2, 3, 7, 11, 10, 9, 8, 4];
        expect(
          find.byIcon(
            id == '095' ? Icons.castle_rounded : Icons.smart_toy_rounded,
          ),
          findsNWidgets(5),
        );
        for (final (i, cell) in path.indexed) {
          await capture.tap('loop-editor-cell-$cell');
          if (i == (id == '095' ? 9 : 4)) await capture.save('$id-active');
        }
        await capture.tap('loop-editor-cell-${path.first}');
        expect(
          (await SharedLevelStore(state).readStars(
            id == '095' ? 'spatial_city_wall' : 'spatial_robot_loop',
          ))[1],
          greaterThan(0),
        );
      }
      if (id == '105') {
        final puzzle = tester
            .widget<LogicBoardView>(find.byType(LogicBoardView).hitTestable())
            .puzzle;
        final editable = puzzle.solution.indexed.where(
          (entry) => puzzle.givens[entry.$1] < 0,
        );
        for (final (index, value) in editable.where((e) => e.$2 == 1).take(4)) {
          await capture.tap('diogen-logic-cell-$index');
          await capture.tap('diogen-logic-value-$value');
        }
        expect(find.byIcon(Icons.cloud_rounded), findsWidgets);
        await capture.save('$id-active');
      }
      if (id == '117') {
        for (final (cell, card) in [
          (0, 0),
          (1, 1),
          (5, 2),
          (6, 3),
          (7, 4),
          (8, 5),
          (9, 6),
        ]) {
          await capture.tap('layout-deck-$card');
          await capture.tap('layout-cell-$cell');
          if (cell == 7) await capture.save('$id-active');
        }
        expect(
          (await SharedLevelStore(state).readStars('card_layout_poker'))[1],
          greaterThan(0),
        );
        await capture.open(
          route,
          Brightness.light,
          initialPrefs: {
            ..._prefs,
            'psygames_card_layout_poker_level___shared__': '10',
          },
          create: (state) {
            GamePreset.set({'auto': '1', ...uri.queryParameters});
            return create!(state);
          },
        );
        expect(find.byKey(const ValueKey('layout-deck-35')), findsOneWidget);
        await capture.tap('layout-deck-35');
        await capture.tap('layout-cell-0');
        await capture.save('$id-large');
      }
      if (id == '002') {
        expect(find.byKey(const ValueKey('fleet-hull-0-1')), findsOneWidget);
        await capture.tap('fleet-tool-1');
        for (final key in [
          'fleet-0-0',
          'fleet-0-2',
          'fleet-0-5',
          'fleet-1-5',
        ]) {
          await capture.tap(key);
        }
        expect(find.byKey(const ValueKey('fleet-hull-0-2')), findsOneWidget);
        expect(find.byKey(const ValueKey('fleet-hull-1-5')), findsOneWidget);
        await capture.tap('fleet-tool-2');
        await capture.tap('fleet-2-2');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('fleet-2-2')),
            matching: find.byIcon(Icons.waves_rounded),
          ),
          findsOneWidget,
        );
        await capture.save('$id-active');
        await capture.tap('fleet-erase');
        await capture.tap('fleet-2-2');
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('fleet-2-2')),
            matching: find.byIcon(Icons.waves_rounded),
          ),
          findsNothing,
        );
        await capture.tap('fleet-tool-1');
        for (final key in [
          'fleet-3-1',
          'fleet-4-1',
          'fleet-3-4',
          'fleet-5-5',
        ]) {
          await capture.tap(key);
        }
        expect(
          (await SharedLevelStore(state).readStars('logical_fleet'))[1],
          greaterThan(0),
        );
      }
      if (id == '097') {
        final water = find.byKey(const ValueKey('boarding-tool-3'));
        expect(water.hitTestable(), findsOneWidget);
        await capture.tap('boarding-tool-1');
        await capture.tap('fleet-0-0');
        await capture.tap('fleet-0-1');
        await capture.tap('boarding-tool-2');
        await capture.tap('fleet-1-2');
        await capture.tap('fleet-2-2');
        await capture.tap('boarding-tool-3');
        await capture.tap('fleet-0-6');
        expect(find.byIcon(Icons.waves_rounded), findsWidgets);
        await capture.save('$id-active');
        await capture.tap('boarding-tool-1');
        await capture.tap('fleet-3-1');
        await capture.tap('boarding-tool-2');
        for (final key in [
          'fleet-3-2',
          'fleet-4-0',
          'fleet-5-0',
          'fleet-6-6',
        ]) {
          await capture.tap(key);
        }
        expect(find.byKey(const ValueKey('boarding-tool-3')), findsNothing);
        await capture.save('$id-won');
      }
      if (id == '106') {
        await capture.tap('diogen-cell-2');
        await capture.tap('diogen-cell-3');
        await capture.tap('diogen-mark-2');
        await capture.tap('diogen-cell-2');
        await capture.tap('diogen-mark-1');
        await capture.tap('diogen-cell-3');
        expect(
          find.byKey(const ValueKey('strip-magnet-sign-2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('strip-magnet-sign-3')),
          findsOneWidget,
        );
        await capture.save('$id-active');
      }
      if (id == '109') {
        for (final (cell, card) in [(0, 0), (1, 1), (3, 2), (5, 3)]) {
          await capture.tap('layout-deck-$card');
          if (cell == 1) await capture.save('$id-active');
          await capture.tap('layout-cell-$cell');
        }
        expect(
          (await SharedLevelStore(state).readStars('card_layout_neighbors'))[1],
          greaterThan(0),
        );
      }
      if (id == '124') {
        for (final (cell, piece) in [(0, 0), (9, 1), (18, 2)]) {
          await capture.tap('diogen-logic-cell-$cell');
          await capture.tap('diogen-logic-value-$piece');
        }
        await capture.save('$id-active');
      }
      if (id == '091') {
        final first = find.byKey(const ValueKey('gallery-cell-1'));
        final sameRow = find.byKey(const ValueKey('gallery-cell-2'));
        final sameColumn = find.byKey(const ValueKey('gallery-cell-5'));
        expect(first.hitTestable(), findsOneWidget);
        await capture.tap('gallery-cell-1');
        expect(tester.widget<TextButton>(sameRow).onPressed, isNull);
        expect(tester.widget<TextButton>(sameColumn).onPressed, isNull);
        await capture.tap('gallery-cell-7');
        await capture.save('$id-active');
        await capture.tap('gallery-clear');
        expect(tester.widget<TextButton>(sameRow).onPressed, isNotNull);
        for (final index in [1, 7, 10]) {
          await capture.tap('gallery-cell-$index');
          expect(find.byKey(const ValueKey('gallery-solved')), findsNothing);
        }
        await capture.tap('gallery-cell-12');
        expect(find.byKey(const ValueKey('gallery-solved')), findsOneWidget);
        await capture.save('$id-won');
      }
      if (id == '066') {
        final zero = find.byKey(const ValueKey('number-neighbors-digit-0'));
        final erase = find.byKey(const ValueKey('number-neighbors-erase'));
        final five = find.byKey(const ValueKey('number-neighbors-digit-5'));
        expect(zero.hitTestable(), findsOneWidget);
        expect(erase.hitTestable(), findsOneWidget);
        expect(tester.getCenter(zero).dy, tester.getCenter(erase).dy);
        expect(
          tester.getCenter(zero).dy,
          greaterThan(tester.getCenter(five).dy),
        );
        await capture.tap('number_neighbors-cell-0');
        expect(find.text('1/14'), findsOneWidget);
        await capture.tap('number-neighbors-erase');
        await capture.tap('number_neighbors-cell-0');
        expect(find.text('0/14'), findsOneWidget);
        const solution = [-1, 4, 5, 3, 4, 7, 8, 5, 5, 8, 7, 4, 3, 5, 4, -1];
        for (final (i, value) in solution.indexed) {
          if (value < 0) continue;
          await capture.tap('number-neighbors-digit-$value');
          await capture.tap('number_neighbors-cell-$i');
        }
        expect(
          find.byKey(const ValueKey('number-neighbors-erase')),
          findsNothing,
        );
        await capture.save('$id-won');
      }
      if (id == '069') {
        await capture.tap('domino-balance-cell-12');
        expect(
          find.byKey(const ValueKey('domino-balance-rotate')).hitTestable(),
          findsOneWidget,
        );
        await capture.tap('domino-balance-rotate');
        await capture.tap('domino-balance-flip');
        await capture.save('$id-active');
        await capture.tap('domino-balance-rotate');
        await capture.tap('domino-balance-cell-2');
        expect(find.text('Все суммы равны'), findsOneWidget);
        await capture.save('$id-won');
      }
      if (id == '077') {
        expect(
          find.byKey(const ValueKey('digit1')).hitTestable(),
          findsOneWidget,
        );
        await capture.tap('digit1');
        final cell = find.byKey(const Key('cell_0_0'));
        expect(
          find.descendant(of: cell, matching: find.text('1')),
          findsOneWidget,
        );
        await capture.tap('erase');
        expect(
          find.descendant(of: cell, matching: find.text('1')),
          findsNothing,
        );
        final notes = find.text('Пометки').hitTestable();
        expect(notes, findsOneWidget);
        await tester.tap(notes);
        await tester.pumpAndSettle();
        await capture.tap('digit1');
        expect(find.byKey(const Key('marks_0_0')), findsOneWidget);
        await capture.save('$id-active');
        await tester.tap(notes);
        await tester.pumpAndSettle();
      }
      if (id == '047' || id == '077') {
        final puzzle = id == '047' ? minimaxTowers : multipliedTowers;
        for (final (index, given) in puzzle.givens.indexed) {
          if (given != 0) continue;
          final (r, c) = (index ~/ puzzle.n, index % puzzle.n);
          await capture.tap('cell_${r}_$c');
          await capture.tap('digit${puzzle.solution[r][c]}');
          if (index == 2) {
            expect(find.byKey(Key('tower-art-${r}_$c')), findsOneWidget);
            await capture.save('$id-object');
          }
        }
        final mode = id == '047' ? 'tower_minimax' : 'tower_product';
        expect((await SharedLevelStore(state).readStars(mode))[1], 3);
      }
      if (id == '107') {
        await capture.tap('pyramid-bead-0');
        await capture.tap('pyramid-bead-1');
        expect(find.byKey(const Key('pyramid-bead-face-0')), findsOneWidget);
        expect(tester.widget<PyramidField>(find.byType(PyramidField)).rods, {
          (0, 1),
        });
        await capture.save('$id-object');
        await capture.tap('pyramid-view');
        final side = tester.widget<PyramidField>(find.byType(PyramidField));
        expect(side.sideView, isTrue);
        expect(side.rods, {(0, 1)});
        await capture.save('$id-projection');
      }
      if (id == '119') {
        for (final (node, weight) in [
          (1, 8),
          (2, 12),
          (4, 6),
          (5, 9),
          (6, 3),
        ]) {
          await capture.tap('mobile-stock-$weight');
          await capture.tap('mobile-weight-$node');
          if (node == 2) await capture.save('$id-object');
        }
        expect(
          (await SharedLevelStore(state).readStars('mobile_balance'))[1],
          3,
        );
      }
      if (id == '121') {
        for (final (lens, label) in [
          (1, '-'),
          (6, '+'),
          (10, '3'),
          (13, 's'),
          (16, '-'),
        ]) {
          await capture.tap('optics-cell-$lens');
          await capture.tap('optics-label-$label');
        }
        await capture.tap('optics-ray-7');
        await capture.tap('optics-connect');
        for (final (a, b) in [(1, 2), (6, 10), (16, 17)]) {
          await capture.tap('optics-cell-$a');
          await capture.tap('optics-cell-$b');
          if (a == 1) await capture.save('$id-object');
        }
        expect(
          (await SharedLevelStore(state).readStars('optic_glasses'))[1],
          3,
        );
      }
      if (id == '137') {
        final board = flyBoards.first;
        const tick = .1 * math.pi / 180;
        final delta =
            flyAcross(board, board.criticalAngle - tick).distance >
                flyAcross(board, board.criticalAngle + tick).distance
            ? -.1
            : .1;
        await capture.tap('spatial-fly-limit');
        await capture.tap('spatial-fly-angle-$delta');
        await capture.save('$id-object');
        await capture.tap('spatial-fly-length-2');
        await capture.tap('spatial-fly-attained-false');
        expect(
          (await SharedLevelStore(state).readStars(polyhedronFlyKey))[1],
          3,
        );
      }
      if (id == '079' || id == '139') {
        final answer = id == '079' ? '(0+5)/(482-369)*71' : '-1997+1999+2003';
        await _enterSolution(tester, answer);
        await capture.save('$id-won');
      }
      if (id == '038') {
        await capture.tap('lamps-switch-0');
        await capture.tap('lamps-wait');
        await capture.tap('lamps-wait');
        await capture.tap('lamps-switch-0');
        await capture.tap('lamps-switch-2');
        await capture.tap('lamps-inspect');
        expect(find.byKey(const ValueKey('lamps-lit-halo')), findsOneWidget);
        await capture.save('$id-lit');
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  }
}

Future<void> _enterSolution(WidgetTester tester, String answer) async {
  final solved = find.byKey(const ValueKey('challenge-solved'));
  for (final token in answer.split('')) {
    expect(solved, findsNothing);
    final key = find.byKey(ValueKey('challenge-token-$token'));
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(solved, findsOneWidget);
}

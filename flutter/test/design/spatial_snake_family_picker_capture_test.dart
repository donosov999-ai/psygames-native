import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/shell/game_hud.dart' show GameHud;
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/level_map.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('SPATIAL_FAMILY_CAPTURE_DIR');

const _loopEntries = [
  ('loopy', '/games/puzzles?mode=Loopy', 'Замкнутая петля'),
  ('pearl', '/games/puzzles?mode=Pearl', 'Жемчужная петля'),
  ('arrows', '/games/spatial-arrow-loop', 'Маршрут по стрелкам'),
  ('honeycomb', '/games/spatial-honeycomb-loops', 'Петли в сотах'),
  ('hex', '/games/spatial-marked-hex-loop', 'Гексагональная петля'),
  ('wall', '/games/spatial-city-wall', 'Городская стена'),
  ('robots', '/games/spatial-robot-loop', 'Пять роботов'),
  ('symmetry', '/games/spatial-symmetric-line', 'Симметричная линия'),
  ('cube', '/games/spatial-cube-number-loop', 'Маршрут кубика'),
];

void main() {
  testWidgets('capture real family pickers and remaining loop games', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    t.view.physicalSize = const Size(402, 1420);
    for (final (route, title, file) in [
      (spatialSnakeFamilyRoute, 'Змеи и линии', 'snake-picker'),
      (_loopEntries.first.$2, 'Петли', 'loop-picker'),
    ]) {
      await shots.open('/games/spatial-hub', Brightness.light);
      final card = find.byKey(ValueKey('hub-card-$route'));
      await Scrollable.ensureVisible(t.element(card), alignment: .5);
      await t.pumpAndSettle();
      expect(card.hitTestable(), findsOneWidget);
      await t.tap(card.hitTestable());
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      final options = t.widget<GameModeList>(find.byType(GameModeList)).options;
      expect(options, hasLength(9));
      for (final mode in options) {
        expect(
          find.byKey(ValueKey('hub-mode-settings-${mode.route}')),
          findsOneWidget,
        );
      }
      final preview = find.byKey(const ValueKey('hub-mode-preview'));
      expect(preview, findsOneWidget);
      final list = find.byType(GameModeList);
      final trail = find.byType(LevelSetupTrail);
      expect(trail, findsOneWidget);
      expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
      expect(t.getBottomLeft(trail).dy, lessThan(t.getTopLeft(list).dy));
      expect(
        t.widget<GameShell>(find.byType(GameShell)).startAction?.key,
        const Key('hub-mode-play'),
      );
      expect(find.byKey(const Key('game-start-face')), findsOneWidget);
      final selected = t.widget<GameModeList>(list).selectedRoute;
      expect(find.byKey(ValueKey('hub-mode-field-$selected')), findsOneWidget);
      expect(
        options.map((mode) => mode.route).toSet(),
        route == spatialSnakeFamilyRoute
            ? spatialSnakeFamilyOrder.toSet()
            : _loopEntries.map((entry) => entry.$2).toSet(),
      );
      await shots.save(file);
    }

    t.view.physicalSize = const Size(402, 874);
    final library = File('build/tatham/libtatham.dylib').absolute;
    expect(
      library.existsSync(),
      isTrue,
      reason: 'build the Tatham engine first',
    );
    for (final (file, route, title) in _loopEntries) {
      final mode = Uri.parse(route).queryParameters['mode'];
      await shots.open(
        route,
        Brightness.light,
        create: mode == null
            ? null
            : (state) => PuzzlesScreen(
                state: state,
                mode: mode,
                libraryPath: library.path,
                seed: 20261129,
              ),
      );
      expect(find.text(title), findsWidgets, reason: route);
      if (mode != null) {
        expect(find.byKey(const ValueKey('board')), findsOneWidget);
      }
      if (const {'arrows', 'honeycomb', 'hex', 'symmetry'}.contains(file)) {
        final hud = t.widget<GameHud>(find.byType(GameHud));
        expect(
          hud.items.where((item) => item.meaning == HudMeaning.level),
          hasLength(1),
          reason: route,
        );
      }
      await shots.save(file);
    }
    t.view.physicalSize = const Size(312, 690);
    for (final (route, file) in [
      (spatialSnakeFamilyRoute, 'snake-picker-dark-312'),
      (_loopEntries.first.$2, 'loop-picker-dark-312'),
    ]) {
      await shots.open('/games/spatial-hub', Brightness.dark);
      final card = find.byKey(ValueKey('hub-card-$route'));
      await Scrollable.ensureVisible(t.element(card), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(card.hitTestable());
      await t.pumpAndSettle();
      final preview = find.byKey(const Key('hub-mode-preview'));
      final trail = find.byType(LevelSetupTrail);
      expect(preview.hitTestable(), findsOneWidget);
      expect(trail.hitTestable(), findsOneWidget);
      expect(
        find.byKey(const Key('game-start-face')).hitTestable(),
        findsOneWidget,
      );
      expect(t.getBottomLeft(preview).dy, lessThan(t.getTopLeft(trail).dy));
      await shots.save(file);
    }
  }, skip: _out.isEmpty);
}

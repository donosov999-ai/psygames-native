import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/one_line/board.dart';
import 'package:psygames_flutter/games/one_line/model.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  });
  expect(finder, findsOneWidget);
}

void main() {
  setUp(() {
    rootBundle.clear();
    GamePreset.clear();
    LevelLadder.newScreen();
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() {
      LevelResult.effects = oldEffects;
      GamePreset.clear();
    });
  });

  for (final (id, route, level, mode, board) in [
    (
      'dots-connect/flutter-pilot:1',
      '/games/dots-connect',
      '1',
      null,
      find.byType(DotsBoard),
    ),
    (
      'traffic-jam/tj-001',
      '/games/traffic-jam',
      '1',
      null,
      find.byKey(const Key('tj-board')),
    ),
    (
      'trail-making/A/1',
      '/games/trail-making',
      '1',
      'A',
      find.byKey(const Key('trail-canvas')),
    ),
    (
      'spatial-lab/net/1',
      '/games/spatial-lab',
      '1',
      'net',
      find.byKey(const Key('клетка0')),
    ),
    (
      'navigator/route-recall/1',
      '/games/navigator',
      '1',
      'route-recall',
      find.byKey(const Key('nav-pause')),
    ),
  ]) {
    testWidgets('$id opens a native active board; leaving is not a win', (
      tester,
    ) async {
      const profile = 'spatial-guest';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
      });
      final previous = LevelTransition.resolve;
      addTearDown(() => LevelTransition.resolve = previous);
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      final state = await SharedState.open();
      await tester.runAsync(() => L.load('ru'));
      await tester.pumpWidget(
        MaterialApp(
          home: SpatialRotationTrail(state: state, includeTatham: true),
        ),
      );
      final resume = find.byKey(const Key('rotation-trail-resume'));
      await _waitFor(tester, resume);
      await tester.tap(resume);
      await _waitFor(tester, board);
      expect(GamePreset.isTransit, isTrue);
      expect(GamePreset.str('level'), level);
      if (mode != null) expect(GamePreset.str('mode'), mode);
      expect(HybridApp.routeOf(route), route);
      Navigator.of(tester.element(board)).pop();
      await tester.pumpAndSettle();
      expect(SpatialTrailProgress.read(state, profile).current, id);
      expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
      expect(GamePreset.isTransit, isFalse);
    });
  }

  testWidgets('One Line opens the exact map board and wins through the shell', (
    tester,
  ) async {
    const id = 'one-line/one-line:authored:kite';
    const profile = 'spatial-returning';
    const earlier = 'mental-rotation/rotation-00';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      SpatialTrailProgress.key(profile): jsonEncode({
        'current': id,
        'done': [earlier],
      }),
      'psygames_one_line_level_$profile': '7',
      'psygames_one_line_stars_$profile': '{"1":2}',
    });
    final previous = LevelTransition.resolve;
    final delay = LevelTransition.closeDelay;
    addTearDown(() {
      LevelTransition.resolve = previous;
      LevelTransition.closeDelay = delay;
    });
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    LevelTransition.closeDelay = const Duration(milliseconds: 1600);
    final state = await SharedState.open();
    final board = (await tester.runAsync(() async {
      await L.load('ru');
      final raw = await rootBundle.loadString('assets/levels/one_line.json');
      return OneLineLevelSet.fromJsonString(raw).byLevel(1);
    }))!;

    await tester.pumpWidget(
      MaterialApp(
        home: SpatialRotationTrail(state: state, includeTatham: true),
      ),
    );
    final resume = find.byKey(const Key('rotation-trail-resume'));
    await _waitFor(tester, resume);
    await tester.tap(resume);
    final field = find.byType(OneLineBoard);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    final rect = tester.getRect(field);
    final side = math.min(rect.height, rect.width) - 40;
    final origin = rect.center - Offset(side / 2, side / 2);
    for (final vertex in board.solutionVertexIds) {
      final point = board.vertexById(vertex);
      await tester.tapAt(origin + Offset(point.x * side, point.y * side));
      await tester.pump();
    }

    expect(find.byType(LevelResult), findsWidgets);
    final journey = find.byKey(const Key('level-advance-trail'));
    for (var i = 0; i < 65 && journey.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(
      journey,
      findsOneWidget,
      reason:
          'progress=${SpatialTrailProgress.read(state, profile)}; '
          'guest visible=${field.evaluate().isNotEmpty}',
    );
    for (var i = 0; i < 140 && journey.evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    final saved = SpatialTrailProgress.read(state, profile);
    expect(saved.stars.keys, containsAll([earlier, id]));
    expect(saved.stars[earlier], 3);
    expect(state.get('psygames_one_line_level_$profile'), '7');
    expect(state.get('psygames_one_line_stars_$profile'), '{"1":2}');
  });
}

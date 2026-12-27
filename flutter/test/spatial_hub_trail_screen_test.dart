import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/mental_rotation/screen.dart';
import 'package:psygames_flutter/games/navigator/generator.dart';
import 'package:psygames_flutter/games/navigator/geometry.dart';
import 'package:psygames_flutter/games/navigator/types.dart';
import 'package:psygames_flutter/games/one_line/board.dart';
import 'package:psygames_flutter/games/one_line/model.dart';
import 'package:psygames_flutter/games/spatial_hub/trail.dart';
import 'package:psygames_flutter/games/spatial_hub/groups.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart' show spatialDiogenGames;
import 'package:psygames_flutter/games/spatial_hub/trail_progress.dart';
import 'package:psygames_flutter/games/spatial_lab/deal.dart';
import 'package:psygames_flutter/games/traffic_jam/model.dart';
import 'package:psygames_flutter/games/traffic_jam/parking_art.dart';
import 'package:psygames_flutter/games/traffic_jam/screen.dart';
import 'package:psygames_flutter/games/trail_making/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/trail/hub_roster.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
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

  testWidgets(
    'Spatial shows numbered steps without a mode filter and cannot jump ahead',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await tester.runAsync(() => L.load('ru'));
      await tester.pumpWidget(
        MaterialApp(
          home: SpatialRotationTrail(state: state, includeTatham: true),
        ),
      );
      final later = find.byKey(const Key('level-node-2'));
      await _waitFor(tester, later);
      expect(find.byKey(const Key('level-node-1')), findsOneWidget);
      expect(tester.widget<GestureDetector>(later).onTap, isNull);
      expect(find.byType(ListTile), findsNothing);
      expect(find.byKey(const Key('rotation-trail-mode')), findsNothing);
      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(GamePreset.isTransit, isFalse);

      await tester.tap(find.byKey(const Key('rotation-trail-resume')));
      await _waitFor(tester, find.byType(MentalRotationScreen));
      expect(
        tester
            .widget<MentalRotationScreen>(find.byType(MentalRotationScreen))
            .fixedTask
            ?.id,
        'mental-rotation/rotation-00',
      );
    },
  );

  testWidgets(
    'Spatial settings use all playable modes and the real next board',
    (t) async {
      const host = 'spatial_rotation_trail';
      const first = 'mental-rotation/rotation-00';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_mental_rotation_level___shared__': '8',
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await t.runAsync(() => L.load('ru'));
      final resolver = LevelTransition.resolve;
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      addTearDown(() => LevelTransition.resolve = resolver);
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native['/games/spatial-trail']!(state)),
      );
      final gear = find.byKey(const Key('hub-trail-settings'));
      await _waitFor(t, gear);
      await t.pumpAndSettle();
      HubTrailSetup setup() =>
          t.widget<HubTrailSetup>(find.byType(HubTrailSetup));
      expect(setup().previewAt!(1)!.taskId, first);
      expect(setup().previewAt!(2)!.route, startsWith('/games/dots-connect'));
      await t.tap(gear);
      await t.pumpAndSettle();
      final cadence = find.byKey(const Key('trail-settings-cadence'));
      final list = t.widget<ListView>(
        find.ancestor(of: cadence, matching: find.byType(ListView)),
      );
      final games = (list.childrenDelegate as SliverChildListDelegate).children
          .whereType<CheckboxListTile>()
          .toList();
      final roster = await t.runAsync(() => HubTrailRoster.forHub(
        state: state,
        hubRoute: '/games/spatial-hub',
        trailRoute: '/games/spatial-trail',
        additional: spatialDiogenGames,
        modeGroups: spatialModeGroups,
      ));
      expect(games.map((game) => game.key).toSet(), {
        for (final game in roster!.games) ValueKey('trail-settings-game-${game.id}'),
      });
      expect(games.every((game) => game.value == true), isTrue);
      expect(
        games.map((game) => game.key),
        containsAll(const [
          ValueKey('trail-settings-game-/games/spatial-lab?mode=netslide'),
          ValueKey('trail-settings-game-/games/spatial-lab?mode=sixteen'),
          ValueKey('trail-settings-game-/games/spatial-prime-snakes'),
          ValueKey('trail-settings-game-/games/spatial-four-lamps'),
          ValueKey('trail-settings-game-/games/spatial-pinball'),
          ValueKey('trail-settings-game-/games/program-robot'),
          ValueKey('trail-settings-game-/games/rolling-maze'),
        ]),
      );
      await t.enterText(cadence, '2');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('trail-settings-apply')));
      await t.pumpAndSettle();
      final next = setup().previewAt!(2)!.taskId;
      expect(next, isNot(first));
      expect(setup().previewAt!(2)!.route, '/games/mental-rotation');
      await t.tap(find.byKey(const Key('rotation-trail-resume')));
      final round = find.byType(MentalRotationScreen);
      await _waitFor(t, round);
      await t.pumpAndSettle();
      final task = t.widget<MentalRotationScreen>(round).fixedTask!;
      expect(task.id, first);
      final answer = find.byKey(Key('вариант${task.build().correctIdx}'));
      await _waitFor(t, answer);
      await t.tap(answer);
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      await t.pump();
      expect(find.byType(LevelResult), findsOneWidget);
      await t.pump(LevelTransition.closeDelay);
      final cat = find.byKey(const Key('level-map-synapse'));
      await _waitFor(t, cat);
      for (var i = 0; i < 90 && GamePreset.str('trailTask') != next; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(GamePreset.str('trailTask'), next);
      expect(SpatialTrailProgress.read(state, 'nzt48').stars[first], 3);
      expect(state.get('psygames_mental_rotation_level___shared__'), '8');
      final schedule = TrailProfileScheduleStore(
        state,
        hub: host,
      ).read('nzt48')!;
      expect(schedule.protectedPrefix, [first, next]);
    },
  );

  test(
    'Spatial saves and animates the same next unplayed task across a gap',
    () async {
      const profile = 'nzt48';
      SharedPreferences.setMockInitialValues({
        SpatialTrailProgress.key(profile): jsonEncode({
          'current': 'first',
          'stars': {'already-won': 2},
        }),
      });
      final state = await SharedState.open();
      const ids = ['first', 'already-won', 'next'];
      final progress = SpatialTrailProgress(
        state: state,
        profile: profile,
        taskIds: ids,
        playedLevel: 1,
        scored: true,
      );
      final host = LevelLadder(
        gameId: 'spatial_rotation_trail',
        store: progress,
        maxLevel: 4,
        lastLevel: 3,
      );
      await host.load();
      await host.win(report: false);
      expect(host.lastUnlock, (from: 1, to: 3, stars: 3));
      expect(SpatialTrailProgress.read(state, profile).current, 'next');

      final replay = SpatialTrailProgress(
        state: state,
        profile: profile,
        taskIds: ids,
        playedLevel: 2,
        scored: true,
        replay: true,
      );
      await replay.markCurrent();
      await replay.writeStars('spatial_rotation_trail', {2: 1});
      expect(SpatialTrailProgress.read(state, profile).current, 'next');
      expect(SpatialTrailProgress.read(state, profile).stars['already-won'], 2);
    },
  );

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

  testWidgets('Spatial Lab restores the selected pipe and both undo stacks', (
    tester,
  ) async {
    const id = 'spatial-lab/net/1';
    const profile = 'spatial-lab-return';
    const levelKey = 'psygames_spatial_lab_net_level___shared__';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      levelKey: '8',
      SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
    });
    final previous = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = previous);
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    final state = await SharedState.open();
    final seed = (await tester.runAsync(() async {
      await L.load('ru');
      final rows = jsonDecode(
        await rootBundle.loadString('assets/levels/spatial-trail.json'),
      ) as List;
      return rows.firstWhere((row) => row['id'] == id)['seed'] as int;
    }))!;
    final board = createDeal(LabMode.net, seed, level: 1);
    final answer = board.task!.solution;
    final pipe = answer.first.index;
    final direction = answer.first.amount == 1 ? -1 : 1;
    await tester.pumpWidget(
      MaterialApp(
        home: SpatialRotationTrail(state: state, includeTatham: true),
      ),
    );
    final resume = find.byKey(const Key('rotation-trail-resume'));
    final field = find.byKey(Key('клетка$pipe'));
    final undo = find.byIcon(Icons.undo);
    final redo = find.byIcon(Icons.redo);
    Future<void> turn(int amount) async {
      final button = find.byKey(Key(amount < 0 ? 'влево' : 'вправо'));
      for (var i = 0; i < amount.abs(); i++) {
        await tester.tap(button);
        await tester.pump();
      }
    }

    await _waitFor(tester, resume);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pump();
    await turn(direction);
    await tester.tap(undo);
    await tester.pump();
    Navigator.of(tester.element(field)).pop();
    await tester.pumpAndSettle();
    final values = state.snapshot().entries.singleWhere(
      (entry) => entry.key.startsWith('psygames_resume_spatial_guest_'),
    );
    final snapshot = (jsonDecode(values.value) as Map)['state'] as Map;
    expect(snapshot['selection'], pipe);
    expect((snapshot['history'] as Map)['future'], hasLength(1));
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    await tester.tap(redo);
    await tester.pump();
    final redone = (jsonDecode(state.get(values.key)!) as Map)['state'] as Map;
    expect((redone['history'] as Map)['past'], hasLength(1));
    await tester.tap(undo);
    await tester.pump();
    for (final move in answer) {
      await tester.tap(find.byKey(Key('клетка${move.index}')));
      await tester.pump();
      await turn(move.amount);
    }
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, contains(id));
    expect(state.get(levelKey), '8');
    expect(state.get(values.key), isNull);
  });

  testWidgets('Navigator reopens a paused route with the same step and clock', (
    tester,
  ) async {
    const id = 'navigator/route-recall/1';
    const profile = 'spatial-nav-return';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'psygames_navigator_level___shared__': '5',
      SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
    });
    final previous = LevelTransition.resolve;
    final oldWall = gameWallMs;
    addTearDown(() {
      LevelTransition.resolve = previous;
      gameWallMs = oldWall;
    });
    var ms = gameWallMs();
    gameWallMs = () => ms;
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    final state = await SharedState.open();
    await tester.runAsync(() => L.load('ru'));
    final round = generateNavigatorRound(
      'navigator-1',
      1,
      NavigatorMode.routeRecall,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SpatialRotationTrail(state: state, includeTatham: true),
      ),
    );
    final resume = find.byKey(const Key('rotation-trail-resume'));
    final study = find.byKey(const Key('nav-ready'));
    final progress = find.byKey(const Key('nav-progress'));
    final pause = find.byKey(const Key('nav-pause'));
    final paused = find.byKey(const Key('nav-resume'));
    Future<void> answer(Cardinal direction) async {
      final key = switch (rotateCardinal(direction, round.mapRotation)) {
        Cardinal.north => LogicalKeyboardKey.arrowUp,
        Cardinal.east => LogicalKeyboardKey.arrowRight,
        Cardinal.south => LogicalKeyboardKey.arrowDown,
        Cardinal.west => LogicalKeyboardKey.arrowLeft,
      };
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    await _waitFor(tester, resume);
    await tester.tap(resume);
    await _waitFor(tester, study);
    await tester.pumpAndSettle();
    ms += 2000;
    await tester.tap(study);
    await _waitFor(tester, progress);
    await answer(round.routeDirections.first);
    final completed = tester.widget<Text>(progress).data;
    await tester.tap(pause);
    await _waitFor(tester, paused);
    Navigator.of(tester.element(paused)).pop();
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
    ms += 60000;
    await tester.tap(resume);
    await _waitFor(tester, paused);
    await tester.pumpAndSettle();
    await tester.tap(paused);
    await _waitFor(tester, progress);
    expect(tester.widget<Text>(progress).data, completed);
    final checkpoint = state.snapshot().entries.singleWhere(
      (entry) => entry.key.startsWith('psygames_resume_spatial_guest_'),
    );
    final saved = (jsonDecode(checkpoint.value) as Map)['state'] as Map;
    expect(saved['route'], 1);
    expect(saved['elapsed'], 2000);
    for (final direction in round.routeDirections.skip(1)) {
      ms += 500;
      await answer(direction);
    }
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, contains(id));
    expect(state.get('psygames_navigator_level___shared__'), '5');
    expect(state.get(checkpoint.key), isNull);
  });

  testWidgets(
    'Trail Making restores the same layout, progress and play clock',
    (tester) async {
      const id = 'trail-making/A/1';
      const profile = 'spatial-trailmaking-return';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_trail_making_level___shared__': '5',
        SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
      });
      final previous = LevelTransition.resolve;
      final oldWall = gameWallMs;
      addTearDown(() {
        LevelTransition.resolve = previous;
        gameWallMs = oldWall;
      });
      var ms = gameWallMs();
      gameWallMs = () => ms;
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
      final field = find.byKey(const Key('trail-canvas'));
      Finder node(int index) => find.byKey(ValueKey('trail-node-$index'));
      await _waitFor(tester, resume);
      await tester.tap(resume);
      await _waitFor(tester, field);
      await tester.pumpAndSettle();
      final count = find.byType(TrailNodeDot).evaluate().length;
      final positions = [
        for (var i = 0; i < count; i++) tester.getCenter(node(i)),
      ];
      ms += 2000;
      await tester.tap(node(0));
      await tester.tap(node(3)); // Wrong node: must also survive reopening.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<TrailNodeDot>(node(0)).done, isTrue);
      Navigator.of(tester.element(field)).pop();
      await tester.pumpAndSettle();
      expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
      final checkpoint = state.snapshot().entries.singleWhere(
        (entry) => entry.key.startsWith('psygames_resume_spatial_guest_'),
      );
      final saved = (jsonDecode(checkpoint.value) as Map)['state'] as Map;
      expect(saved['current'], 1);
      expect(saved['errors'], 1);
      expect(saved['played'], closeTo(2, 0.001));
      ms += 60000; // Time away is not charged to the attempt.
      await tester.tap(resume);
      await _waitFor(tester, field);
      await tester.pumpAndSettle();
      expect(tester.widget<TrailNodeDot>(node(0)).done, isTrue);
      expect(tester.widget<TrailNodeDot>(node(1)).done, isFalse);
      expect([
        for (var i = 0; i < count; i++) tester.getCenter(node(i)),
      ], positions);
      for (var i = 1; i < count; i++) {
        ms += 100;
        await tester.tap(node(i));
        await tester.pump();
      }
      for (var i = 0; i < 160; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(SpatialTrailProgress.read(state, profile).stars, contains(id));
      expect(state.get('psygames_trail_making_level___shared__'), '5');
      expect(state.get(checkpoint.key), isNull);
    },
  );

  testWidgets('Traffic Jam preserves position, undo and effort on the map', (
    tester,
  ) async {
    const id = 'traffic-jam/tj-001';
    const profile = 'spatial-traffic-return';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'psygames_traffic_jam_level___shared__': '5',
      SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
    });
    final previous = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = previous);
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    final state = await SharedState.open();
    final task = (await tester.runAsync(() async {
      await L.load('ru');
      return (await loadTrafficJamBank()).first;
    }))!;
    final solution = tjSolve(task.board);
    expect(solution.length, greaterThan(1));
    await tester.pumpWidget(
      MaterialApp(
        home: SpatialRotationTrail(state: state, includeTatham: true),
      ),
    );
    final resume = find.byKey(const Key('rotation-trail-resume'));
    final field = find.byKey(const Key('tj-board'));
    Finder car(int index) => find.byKey(ValueKey('tj-car-$index'));
    await _waitFor(tester, resume);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    Future<void> move(TjBoard board, TjMove move) async {
      final geometry = ParkingGeometry(tester.getSize(field).width);
      final distance = (move.to - board.positions[move.car]) * geometry.cell;
      final drag = distance + distance.sign * 16;
      await tester.drag(
        car(move.car),
        board.cars[move.car].horizontal ? Offset(drag, 0) : Offset(0, drag),
      );
      await tester.pump();
    }

    final first = solution.first;
    final before = tester.getCenter(car(first.car));
    await move(task.board, first);
    final after = tester.getCenter(car(first.car));
    expect(after, isNot(before));
    expect(find.text('1/${task.minMoves}'), findsOneWidget);
    Navigator.of(tester.element(field)).pop();
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    expect(tester.getCenter(car(first.car)), after);
    expect(find.text('1/${task.minMoves}'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(tester.getCenter(car(first.car)), before);
    expect(find.text('2/${task.minMoves}'), findsOneWidget);
    var board = task.board;
    for (final step in solution) {
      await move(board, step);
      board = board.apply(step)!;
    }
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, contains(id));
    expect(state.get('psygames_traffic_jam_level___shared__'), '5');
  });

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
      'psygames_one_line_level___shared__': '7',
      'psygames_one_line_stars___shared__': '{"1":2}',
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
    Future<void> tapVertex(String vertex) async {
      final rect = tester.getRect(field);
      final side = math.min(rect.height, rect.width) - 40;
      final origin = rect.center - Offset(side / 2, side / 2);
      final point = board.vertexById(vertex);
      await tester.tapAt(origin + Offset(point.x * side, point.y * side));
      await tester.pump();
    }

    for (final vertex in board.solutionVertexIds.take(3)) {
      await tapVertex(vertex);
    }
    final oldLine = tester.widget<OneLineBoard>(field).game;
    expect(oldLine.trail, board.solutionEdgeIds.take(2));
    Navigator.of(tester.element(field)).pop();
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars.keys, [earlier]);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    final newLine = tester.widget<OneLineBoard>(field).game;
    expect(newLine.trail, oldLine.trail);
    expect(newLine.current, oldLine.current);
    expect(newLine.used, oldLine.used);
    for (final vertex in board.solutionVertexIds.skip(3)) {
      await tapVertex(vertex);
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
    expect(state.get('psygames_one_line_level___shared__'), '7');
    expect(state.get('psygames_one_line_stars___shared__'), '{"1":2}');
    expect(
      state.snapshot().keys.where(
        (k) => k.startsWith('psygames_resume_spatial_guest_'),
      ),
      isEmpty,
    );
  });

  testWidgets('Dots restores a hand-drawn path and completes the same board', (
    tester,
  ) async {
    const id = 'dots-connect/flutter-pilot:1';
    const profile = 'spatial-dots-return';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      'psygames_dots_connect_level___shared__': '4',
      SpatialTrailProgress.key(profile): jsonEncode({'current': id}),
    });
    final previous = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = previous);
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    final state = await SharedState.open();
    await tester.runAsync(() => L.load('ru'));
    await tester.pumpWidget(
      MaterialApp(
        home: SpatialRotationTrail(state: state, includeTatham: true),
      ),
    );
    final resume = find.byKey(const Key('rotation-trail-resume'));
    final field = find.byType(DotsBoard);
    await _waitFor(tester, resume);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    final solution = tester.widget<DotsBoard>(field).level.solution;
    expect(solution.length, greaterThan(1));
    Future<void> draw(String pair) async {
      final view = tester.widget<DotsBoard>(field);
      final rect = tester.getRect(field);
      final size = math.min(rect.width, rect.height) - 16;
      final cell = size / view.level.size;
      final origin = rect.center - Offset(size / 2, size / 2);
      final points = [
        for (final step in solution[pair]!)
          origin + Offset((step.col + 0.5) * cell, (step.row + 0.5) * cell),
      ];
      final gesture = await tester.startGesture(points.first);
      await gesture.moveBy(Offset(cell * 0.3, 0));
      for (final point in points.skip(1)) {
        await gesture.moveTo(point);
      }
      await gesture.up();
      await tester.pump();
    }

    await draw(solution.keys.first);
    expect(tester.widget<DotsBoard>(field).game.paths, {
      solution.keys.first: solution.values.first,
    });
    Navigator.of(tester.element(field)).pop();
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars, isEmpty);
    await tester.tap(resume);
    await _waitFor(tester, field);
    await tester.pumpAndSettle();
    expect(tester.widget<DotsBoard>(field).game.paths, {
      solution.keys.first: solution.values.first,
    });
    for (final pair in solution.keys.skip(1)) {
      await draw(pair);
    }
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(SpatialTrailProgress.read(state, profile).stars[id], 3);
    expect(state.get('psygames_dots_connect_level___shared__'), '4');
  });
}

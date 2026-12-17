import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/deep/levels.dart';
import 'package:psygames_flutter/games/deep/tree.dart';
import 'package:psygames_flutter/games/fractal/screen.dart';
import 'package:psygames_flutter/games/samurai/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const deep = '/games/sudoku-fractal-deep';
  const deepSlot = 'psygames_resume_sudoku_fractal_deep___shared__';
  const deepFreeSlot = 'psygames_resume_sudoku_fractal_deep_free_trek_2___shared__';
  const deepStart = Key('deep-start');
  const trail = Key('setup-level-trail');
  const cell = Key('cell_0_0');

  setUpAll(() => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
  });
  tearDown(GamePreset.clear);

  Future<void> waitFor(WidgetTester t, Key key) async {
    await t.runAsync(() async {
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 25));
        if (find.byKey(key).evaluate().isNotEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 12));
      }
    });
    expect(find.byKey(key), findsOneWidget);
  }

  Future<void> open(
    WidgetTester t,
    SharedState state,
    String url,
    Key ready,
  ) async {
    await t.pumpWidget(const SizedBox());
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    LevelLadder.newScreen();
    GamePreset.set(HybridApp.queryOf(url));
    final route = HybridApp.routeOf(url)!;
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
      await t.pump();
    });
    await waitFor(t, ready);
  }

  Future<void> tap(WidgetTester t, Key key) async {
    final f = find.byKey(key);
    await t.ensureVisible(f);
    await t.pump();
    expect(f.hitTestable(), findsOneWidget);
    await t.tap(f);
    await t.pump();
  }

  Map snapshot(SharedState state, String key) =>
      (jsonDecode(state.get(key)!) as Map)['state'] as Map;

  for (final (slug, gameId, entry, board) in [
    ('sudoku-samurai', 'sudoku_samurai', 'samurai-home-start', 'cell_0_0'),
    ('sudoku-fractal', 'sudoku_fractal', 'fractal-home-start', 'tile0'),
  ]) {
    testWidgets('$slug: personal entry, replay, and direct resume', (t) async {
      final state = await SharedState.open();
      final url = '/games/$slug';
      final slot = 'psygames_resume_${gameId}___shared__';
      final progress = 'psygames_${gameId}_level___shared__';
      final stars = 'psygames_${gameId}_stars___shared__';
      await state.set(progress, '3');
      await state.set(stars, '{"1":2}');

      await open(t, state, url, Key(entry));
      final fieldId = slug == 'sudoku-samurai' ? 'samurai' : 'fractal';
      expect(find.byKey(Key(board)), findsNothing);
      expect(find.byType(GameSetupPreview), findsOneWidget);
      expect(t.widget<GameSetupPreview>(find.byType(GameSetupPreview)).art, isNull);
      expect(find.byKey(Key('$fieldId-setup-sample')), findsOneWidget);
      await waitFor(t, const Key('setup-level-stars-1'));
      expect(
        t.getBottomLeft(find.byType(GameSetupPreview)).dy,
        lessThan(t.getTopLeft(find.byKey(trail)).dy),
      );
      expect(find.byKey(Key(entry)).hitTestable(), findsOneWidget);
      expect(state.get(slot), isNull);
      await tap(t, Key(entry));
      await waitFor(t, Key(board));
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final before = state.get(slot);
      expect(snapshot(state, slot)['level'], 3);

      await open(t, state, url, Key(entry));
      expect(find.byKey(Key('$fieldId-setup-resume')), findsOneWidget);
      if (fieldId == 'samurai') {
        final preview = t.widget<SamuraiField>(find.byType(SamuraiField));
        expect(preview.grid, snapshot(state, slot)['grid']);
        expect(preview.onTap, isNull);
      } else {
        final preview = t.widget<FractalGridView>(find.byType(FractalGridView));
        expect(preview.values, (snapshot(state, slot)['play'] as Map)['rootGrid']);
        expect(preview.onTap, isNull);
        expect(t.widget<InkWell>(find.byKey(const Key('setup-tile0'))).onTap, isNull);
      }
      await t.pump(const Duration(seconds: 20));
      expect(state.get(slot), before);
      await tap(t, const Key('level-node-1'));
      expect(find.byKey(Key('$fieldId-setup-sample')), findsOneWidget);
      expect(
        t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
        1,
      );
      expect(state.get(progress), '3');
      await tap(t, Key(entry));
      await waitFor(t, Key(board));
      expect(LevelLadder.current!.level, 1);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(
        state.get(slot),
        before,
        reason: 'a replay may not replace the live board',
      );

      await open(t, state, '$url?resume=1', Key(board));
      expect(find.byKey(Key(entry)), findsNothing);
      expect(LevelLadder.current!.level, 3);
      expect(state.get(slot), before);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final afterResume = state.get(slot);

      await open(t, state, '$url?ladderGame=sudoku&lvl=1', Key(board));
      expect(find.byKey(Key(entry)), findsNothing);
      expect(LevelLadder.current!.level, 1);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(
        state.get(slot),
        afterResume,
        reason: 'a transit owns no personal save',
      );
    });
  }

  testWidgets('Fractal opens the native Abyss from its home', (t) async {
    final state = await SharedState.open();
    final routes = <String>[];
    await t.runAsync(() async {
      await t.pumpWidget(
        MaterialApp(
          home: FractalScreen(
            state: state,
            showLevelSetup: true,
            onOpen: routes.add,
          ),
        ),
      );
    });
    const door = Key('fractal-deep-link');
    await waitFor(t, door);
    await tap(t, door);
    expect(routes, [deep]);
    expect(find.byKey(const Key('tile0')), findsNothing);
  });

  testWidgets('Abyss level and free games have separate resumable boards', (
    t,
  ) async {
    final state = await SharedState.open();
    await state.set('psygames_sudoku_fractal_deep_level___shared__', '3');
    await state.set('psygames_sudoku_fractal_deep_stars___shared__', '{"1":2}');
    await open(t, state, deep, deepStart);
    expect(find.byKey(trail), findsOneWidget);
    expect(find.byKey(const Key('deep-setup-sample')), findsOneWidget);
    await waitFor(t, const Key('setup-level-stars-1'));
    expect(find.byKey(cell), findsNothing);
    expect(find.byKey(const Key('deep-new')), findsNothing);
    await tap(t, deepStart);
    await waitFor(t, cell);
    final first = state.get(deepSlot);
    expect(snapshot(state, deepSlot)['level'], 3);

    await open(t, state, deep, deepStart);
    await tap(t, const Key('deep-mode-free'));
    expect(find.byKey(trail), findsNothing);
    await tap(t, const Key('deep-preset-trek'));
    await tap(t, const Key('deep-band-2'));
    expect(state.get(deepSlot), first);
    expect(state.get(deepFreeSlot), isNull);
    expect(find.byKey(deepStart).hitTestable(), findsOneWidget);
    await tap(t, deepStart);
    await waitFor(t, cell);
    final feed = t.widgetList<CustomPaint>(find.byType(CustomPaint)).firstWhere(
      (paint) => paint.key is ValueKey<String> &&
          (paint.key as ValueKey<String>).value.startsWith('feed_ring_'),
    );
    final coords = (feed.key as ValueKey<String>).value.substring('feed_ring_'.length);
    await tap(t, Key('cell_$coords'));
    final path = coords.replaceAll('_', ',');
    List<List<String?>> boardText(String prefix) => [
      for (var r = 0; r < deepN; r++)
        for (var c = 0; c < deepN; c++)
          t.widgetList<Text>(find.descendant(
            of: find.byKey(Key('${prefix}cell_${r}_$c')),
            matching: find.byType(Text),
          )).map((text) => text.data).toList(),
    ];
    final child = boardText('');
    final free = state.get(deepFreeSlot);
    final saved = snapshot(state, deepFreeSlot);
    expect(saved['preset'], 'trek');
    expect(saved['band'], 2);
    expect(saved['level'], isNull);
    expect(saved['path'], path);
    expect(state.get(deepSlot), first);

    await open(t, state, deep, deepStart);
    await tap(t, const Key('deep-mode-free'));
    await tap(t, const Key('deep-preset-trek'));
    await tap(t, const Key('deep-band-2'));
    expect(find.byKey(const Key('deep-setup-resume')), findsOneWidget);
    expect(boardText('setup-'), child);
    expect(t.widget<InkWell>(find.byKey(const Key('setup-cell_0_0'))).onTap, isNull);
    await t.pump(const Duration(seconds: 20));
    expect(state.get(deepFreeSlot), free);
    await tap(t, deepStart);
    await waitFor(t, cell);
    expect(
      state.get(deepFreeSlot),
      free,
      reason: 'Start restored the same free board',
    );
    await open(t, state, '$deep?resume=1', cell);
    expect(find.byKey(deepStart), findsNothing);
    expect(state.get(deepSlot), first);

    await open(t, state, '$deep?ladderGame=sudoku&lvl=2', cell);
    expect(find.byKey(deepStart), findsNothing);
    expect(LevelLadder.current!.level, 2);
    expect(state.get(deepSlot), first);
    expect(state.get(deepFreeSlot), free);
  });

  for (final usedLesson in [false, true]) {
    testWidgets('Abyss final digit after resume: lesson=$usedLesson', (
      t,
    ) async {
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = false);
      final state = await SharedState.open();
      const seed = 'deep-one-move-before-victory';
      final bank = (await t.runAsync(DeepBank.load))!;
      final step = deepLevel(1);
      final cfg = DeepCfg(
        depth: 2,
        rating: deepBands[step.band],
        feedCount: 9,
        unlockShare: step.unlockShare,
        portalPairs: step.portalPairs,
      );
      DeepNode at(String path) => materializeChain(bank, seed, path, cfg).last;
      final root = at('');
      final (r, c) = [
        for (var r = 0; r < deepN; r++)
          for (var c = 0; c < deepN; c++)
            if (root.puzzle[r][c] == 0 &&
                !root.feedCells.any((f) => f[0] == r && f[1] == c))
              (r, c),
      ].first;
      final grids = <String, List<List<int>>>{
        '': [
          for (final row in root.solution) [...row],
        ],
        for (final f in root.feedCells)
          childPath('', f[0], f[1]): at(childPath('', f[0], f[1])).solution,
      };
      grids['']![r][c] = 0;
      expect(deepRootComplete(at, grids), isFalse);
      await state.set(
        deepSlot,
        jsonEncode({
          'v': 1,
          'savedAt': DateTime.now().millisecondsSinceEpoch,
          'state': {
            'preset': 'scout',
            'band': 0,
            'level': 1,
            'seed': seed,
            'path': '',
            'grids': grids,
            if (usedLesson) 'lessonUsed': true,
          },
        }),
      );
      await open(t, state, '$deep?resume=1', cell);
      await tap(t, Key('cell_${r}_$c'));
      await tap(t, Key('digit${root.solution[r][c]}'));
      const overlay = Key('level-victory-overlay');
      const levelKey = 'psygames_sudoku_fractal_deep_level___shared__';
      const starsKey = 'psygames_sudoku_fractal_deep_stars___shared__';
      if (usedLesson) {
        await waitFor(t, const Key('game-outcome-inline'));
        expect(find.byKey(overlay), findsNothing);
        expect(state.get(levelKey), isNull);
        expect(state.get(starsKey), isNull);
      } else {
        await waitFor(t, overlay);
        expect(state.get(levelKey), '2');
        expect(jsonDecode(state.get(starsKey)!), {'1': 3});
        await t.pump(VictoryTrailTiming.result);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
      }
      expect(state.get(deepSlot), isNull);
    });
  }
}

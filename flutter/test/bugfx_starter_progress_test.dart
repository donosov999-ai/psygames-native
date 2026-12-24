import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/one_map.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Keep the migration gate separate from regular regressions: the existing
// Tatham screen may not yet be able to resume an unfinished board at all.
const _requireResume = bool.fromEnvironment('BUGFX_REQUIRE_PUZZLE_RESUME');
const _board = Key('board');
const _levelMap = Key('level-map');
const _legacyParams = {
  'Mosaic': ['3x3', '5x5', '10x10'],
  'Magnets': ['6x5de', '6x5dt', '6x5dtS'],
  'Pattern': ['10x10', '15x15', '20x20'],
};

// The bridge appends status-line instructions only when they were refreshed
// in this draw call. Compare the board and game-specific move state instead.
String _boardSignature(TathamEngine engine) => engine
    .draw()
    .where((line) => !line.startsWith('T -1 -1 0 0 -1 '))
    .join('\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = 'build/tatham/${TathamEngine.libraryName}';
  const seed = 20261202;
  if (!_requireResume && !File(library).existsSync()) {
    test(
      'needs the host Tatham engine (tool/build_tatham.sh)',
      () {},
      skip: 'native test library was not built',
    );
    return;
  }

  setUpAll(() async {
    expect(
      File(library).existsSync(),
      isTrue,
      reason: 'run flutter/tool/build_tatham.sh before the native board probes',
    );
    await L.load('ru');
    await PuzzleModes.load();
  });

  for (final MapEntry(key: mode, value: legacyParams)
      in _legacyParams.entries) {
    final id = 'puzzles_${mode.toLowerCase()}';
    const profile = 'nzt48';
    final legacy = <String, Object>{
      'psygames_active_profile': profile,
      'psygames_${id}_level_$profile': '3',
      'psygames_${id}_best_$profile': '3',
      'psygames_${id}_stars_$profile': '{"1":2,"2":3}',
    };

    Future<void> initialise(WidgetTester t) async {
      SharedPreferences.setMockInitialValues(legacy);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      GamePreset.clear();
      addTearDown(GamePreset.clear);
    }

    Future<void> waitForBoard(WidgetTester t) async {
      await t.runAsync(() async {
        for (var i = 0; i < 80 && find.byKey(_board).evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 35));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      expect(find.byKey(_board), findsOneWidget);
    }

    Future<SharedState> open(WidgetTester t, int seed) async {
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          home: RestartScope(
            builder: (_) => PuzzlesScreen(
              state: state,
              mode: mode,
              seed: seed,
              libraryPath: library,
            ),
          ),
        ),
      );
      await waitForBoard(t);
      return state;
    }

    void expectProgress(SharedState state) {
      for (final entry in legacy.entries) {
        expect(
          state.get(entry.key),
          entry.value,
          reason: 'legacy key ${entry.key}',
        );
      }
    }

    testWidgets('$mode: old map and stars open the same historical stage', (
      t,
    ) async {
      await initialise(t);
      final state = await open(t, seed);
      final before = PuzzlesScreen.debugEngine!;
      final rules = PuzzleModes.all[mode]!;
      final stages = resolveSteps(rules, before, before.indexOf(mode));
      expect(
        stages.take(3).map((s) => s.params),
        legacyParams,
        reason: 'stored ordinal keys must keep the original authored boards',
      );
      // Номер на единой карте сдвинут лёгкими полями, доска и звёзды — прежние.
      final map = puzzleOneMap(mode, stages);
      final store = PuzzleMapStore(state, rules, map);
      int at(int level) => store.positionOf(size: false, level: level);
      expect(at(3), greaterThanOrEqualTo(3));
      expect(map[at(3) - 1].step.params, legacyParams[2]);
      expect(LevelLadder.current!.level, at(3));
      expect(LevelLadder.current!.best, at(3));
      expect(await LevelLadder.current!.stars(), {at(1): 2, at(2): 3});
      expect(
        t.widget<GameShell>(find.byType(GameShell)).hud.first.value,
        '${at(3)}/${map.length}',
      );

      await t.tap(find.byTooltip(L.t('teachPause')));
      await t.pumpAndSettle();
      await t.tap(find.text(L.t('levelMap')));
      await t.pumpAndSettle();
      expect(find.byKey(_levelMap), findsOneWidget);
      expect(find.byKey(Key('level-stars-${at(1)}')), findsOneWidget);
      expect(find.byKey(Key('level-stars-${at(2)}')), findsOneWidget);
      final node = find.byKey(Key('level-node-${at(2)}'));
      await t.ensureVisible(node);
      await t.pumpAndSettle();
      await t.tap(node);
      await t.pump();
      await waitForBoard(t);
      await t.pumpAndSettle();
      expect(LevelLadder.current!.level, at(2));
      final replay = PuzzlesScreen.debugEngine!;
      final replayImage = _boardSignature(replay);
      expect(
        t.widget<GameShell>(find.byType(GameShell)).hud.first.value,
        '${at(2)}/${map.length}',
      );
      // The visible replay is the actual old preset, not just a label.
      expect(replay.start(replay.indexOf(mode), legacyParams[1], seed), isTrue);
      expect(
        _boardSignature(replay) == replayImage,
        isTrue,
        reason: 'stage 2 should render the same deterministic old board',
      );
      expectProgress(state);
      await t.pumpWidget(const SizedBox());
      final reopened = await open(t, seed + 1);
      expect(LevelLadder.current!.level, at(3));
      expectProgress(reopened);
      debugPrint(
        'BUGFX_STARTER_PROGRESS $mode firstThree=${stages.take(3).map((s) => s.params).join(",")} replay=2 savedLevel=3 stars=2,3',
      );
      await t.pumpWidget(const SizedBox());
    });

    testWidgets(
      '$mode: acceptance gate restores an unfinished board with its moves on reopen',
      (t) async {
        await initialise(t);
        await open(t, seed);
        final engine = PuzzlesScreen.debugEngine!;
        final startPos = engine.statePos;
        final rect = t.getRect(find.byKey(_board));
        for (final (x, y) in [(.50, .50), (.31, .40), (.41, .61), (.61, .47)]) {
          if (engine.statePos > startPos) break;
          await t.tapAt(rect.topLeft + Offset(rect.width * x, rect.height * y));
          await t.pump();
        }
        expect(
          engine.statePos,
          greaterThan(startPos),
          reason: 'one real player move before leaving',
        );
        final movePos = engine.statePos;
        final played = _boardSignature(engine);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        final reopened = await open(t, seed + 1);
        final reopenedEngine = PuzzlesScreen.debugEngine!;
        final reopenedPos = reopenedEngine.statePos;
        final reopenedImage = _boardSignature(reopenedEngine);
        expectProgress(reopened);
        debugPrint(
          'BUGFX_STARTER_RESUME $mode beforeMove=$startPos beforeExit=$movePos afterReopen=$reopenedPos sameBoard=${played == reopenedImage}',
        );
        await t.pumpWidget(const SizedBox());
        expect(
          (reopenedPos, reopenedImage == played),
          (movePos, true),
          reason: 'the same unfinished board and moves must survive reopen',
        );
      },
      skip: !_requireResume,
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lastOriginalLevel = {
  'Slide': 3,
  'Sokoban': 5,
  'Net': 10,
  'Netslide': 9,
  'Bridges': 9,
  'Train Tracks': 12,
  'Pearl': 8,
  'Loopy': 5,
  'Slant': 6,
  'Galaxies': 6,
  'Flip': 6,
  'Cube': 4,
  'Twiddle': 7,
  'Sixteen': 5,
  'Fifteen': 5,
  'Untangle': 5,
  'Black Box': 5,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
  });

  for (final entry in _lastOriginalLevel.entries) {
    final mode = entry.key;
    final level = entry.value;
    testWidgets('$mode shows the saved level, old stars and all 20 map nodes', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 730);
      addTearDown(tester.view.reset);
      GamePreset.clear();
      LevelLadder.newScreen();
      final progressKey = PuzzleModes.all[mode]!.levelKey;
      final levelKey = 'psygames_${progressKey}_level_returning';
      final bestKey = 'psygames_${progressKey}_best_returning';
      final starsKey = 'psygames_${progressKey}_stars_returning';
      final stars = {'1': 2, '${level - 1}': 3};
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'returning',
        levelKey: '$level',
        bestKey: '$level',
        starsKey: jsonEncode(stars),
      });
      final state = await SharedState.open();
      final board = find.byKey(const Key('board'));
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appShellTheme(
              state,
              templateOverride: UiTemplate.classic,
              brightness: Brightness.light,
            ),
            home: RestartScope(
              builder: (_) => PuzzlesScreen(
                state: state,
                mode: mode,
                libraryPath: library.path,
                seed: 1,
              ),
            ),
          ),
        );
        for (var i = 0; i < 50 && board.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 60));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      expect(board, findsOneWidget);
      final shell = tester.widget<GameShell>(find.byType(GameShell));
      expect(shell.hud.first.value, '$level/20');
      final engine = PuzzlesScreen.debugEngine!;
      final start = engine.statePos;
      final mapButton = find.byKey(const Key('game-level-map')).hitTestable();
      expect(mapButton, findsOneWidget);
      await tester.tap(mapButton);
      await tester.pumpAndSettle();
      final map = find.byKey(const Key('level-map'));
      expect(map, findsOneWidget);
      expect(find.byKey(const Key('level-node-20')), findsOneWidget);
      expect(find.byKey(Key('level-node-$level')), findsOneWidget);
      expect(find.byKey(Key('level-stars-${level - 1}')), findsOneWidget);

      Navigator.of(tester.element(map)).pop();
      await tester.pumpAndSettle();
      expect(map, findsNothing);
      expect(board, findsOneWidget);
      expect(identical(PuzzlesScreen.debugEngine, engine), isTrue);
      expect(engine.statePos, start);
      final reopened = await SharedState.open();
      expect(reopened.get(levelKey), '$level');
      expect(reopened.get(bestKey), '$level');
      expect(jsonDecode(reopened.get(starsKey)!), stars);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

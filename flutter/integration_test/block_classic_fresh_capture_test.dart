import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('starts a real 8×8 round and plays three pieces in both themes', (
    t,
  ) async {
    await L.load('ru');
    const out = String.fromEnvironment('CLASSIC_CAPTURE_OUTPUT');
    const mode = BlockMode.classic;

    Future<void> capture(String name) async {
      await t.pump(const Duration(milliseconds: 450));
      final bytes = await binding.takeScreenshot(name);
      if (out.isNotEmpty) {
        await File('$out/$name.png').writeAsBytes(bytes);
      }
    }

    Future<void> tap(String name) async {
      final finder = key(name);
      await t.ensureVisible(finder);
      await t.tap(finder.hitTestable());
      await t.pumpAndSettle();
    }

    for (final brightness in Brightness.values) {
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      await SharedLevelStore(state).writeInt('${mode.gameId}.level', 5);
      final draft = ResumeStore(state, mode.gameId, 1);
      expect(draft.peek(), isNull);
      LevelLadder.newScreen();
      GamePreset.set({'auto': '1'});
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appShellTheme(
            state,
            brightness: brightness,
            templateOverride: UiTemplate.aurora,
          ),
          home: AuroraGameScope(
            route: mode.route,
            child: HybridApp.native[mode.route]!(state),
          ),
        ),
      );
      await t.pumpAndSettle();
      final field = t.getSize(key('block-playfield'));
      expect(field.height, closeTo(field.width, .01));
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          expect(t.widget<Container>(key('block-tile-$x-$y')).child, isNull);
        }
      }
      await capture('classic-${brightness.name}-start');
      await tap('block-piece-0');
      await tap('block-cell-2-3');
      for (final slot in [1, 2]) {
        final board = BlockBoard.restore(mode, draft.peek()?['board'])!;
        final onRight = slot == 1;
        final positions = [
          for (var y = board.size - 1; y >= 0; y--)
            for (var x = 0; x < board.size; x++)
              Point(onRight ? board.size - 1 - x : x, y),
        ];
        final anchor = positions.firstWhere(
          (point) => board.footprint(slot, point) != null,
        );
        await tap('block-piece-$slot');
        await tap('block-cell-${anchor.x}-${anchor.y}');
      }
      final board = BlockBoard.restore(mode, draft.peek()?['board'])!;
      expect(board.moves, 3);
      expect(board.occupied, isNotEmpty);
      expect(board.painted.keys.toSet(), board.occupied);
      expect(board.painted.values.toSet(), hasLength(3));
      await capture('classic-${brightness.name}-three-moves');
    }
    GamePreset.clear();
  });
}

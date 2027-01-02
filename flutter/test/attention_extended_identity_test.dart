import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final modes = <(String, String, String)>[
    ('/games/stroop-extended', 'stroop', 'stroop_extended'),
    ('/games/flanker-extended', 'flanker', 'flanker_extended'),
    ('/games/simon-extended', 'simon', 'simon_extended'),
    ('/games/switching-extended', 'switching_task', 'switching_task_extended'),
  ];
  for (final (route, oldId, newId) in modes) {
    testWidgets('$route awards its own progress and preserves old stars', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      GamePreset.clear();
      LevelLadder.newScreen();
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeInt('$oldId.level', 25);
      await store.writeInt('$oldId.best', 25);
      await store.writeStars(oldId, {16: 3, 20: 2});
      addTearDown(() {
        GamePreset.clear();
        LevelLadder.newScreen();
      });
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[route]!(state)),
      );
      await tester.pumpAndSettle();
      final ladder = LevelLadder.current!;
      expect(ladder.gameId, newId);
      expect(
        await ladder.win(stars: 2, report: false, emitOutcome: false),
        isTrue,
      );
      expect(await store.readInt('$newId.level'), 2);
      expect(await store.readStars(newId), {1: 2});
      expect(await store.readInt('$oldId.level'), 25);
      expect(await store.readStars(oldId), {16: 3, 20: 2});
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'diogen_variants_test.dart' show tap, until;

void main() {
  testWidgets('Robot playback waits for the game clock while paused', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await t.pumpWidget(
      MaterialApp(
        home: DiogenScreen(state: state, game: DiogenGame.robot),
      ),
    );
    await until(t, find.byKey(const Key('game-start')));
    await tap(t, 'game-start');
    await until(t, find.byKey(const Key('diogen-command-1')));
    await tap(t, 'diogen-command-1');
    final robot = find.byIcon(Icons.smart_toy_outlined);
    final start = t.getCenter(robot);
    await tap(t, 'diogen-robot-run');
    final release = holdGame();
    try {
      await t.pump(const Duration(milliseconds: 900));
      expect(t.getCenter(robot), start);
    } finally {
      release();
    }
    await t.pump(const Duration(milliseconds: 220));
    expect(t.getCenter(robot), isNot(start));
    await t.pumpWidget(const SizedBox.shrink());
  });
}

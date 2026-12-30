import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/linesweeper/deals.dart';
import 'package:psygames_flutter/games/linesweeper/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('visits are counted diagonally, with no given path length', () {
    final board = linesweeperCourse.first;
    const loop = [0, 1, 2, 6, 5, 4];
    expect(board.clueCount(7, loop.toSet()), 2);
    expect(board.won(loop), isTrue);
    expect(board.won([0, 1, 5, 4]), isFalse);
    expect(board.won([1, 6, 5, 4]), isFalse);
    expect(board.won([0, 1, 2, 6, 7, 6, 5, 4]), isFalse);
  });

  testWidgets('the exact trail level reports only after closing the loop', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(GamePreset.clear);
    addTearDown(() => LevelLadder.onOutcome = null);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeStars(linesweeperGameId, {1: 2});
    final resume = ResumeStore(state, linesweeperGameId, 1);
    await resume.save({
      'level': 1,
      'path': [0, 1],
    });
    final before = resume.peek();
    final outcomes = <bool>[];
    LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
    GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
    await t.pumpWidget(MaterialApp(home: LinesweeperScreen(state: state)));
    await t.pumpAndSettle();

    Future<void> tap(int cell) async {
      await t.tap(find.byKey(ValueKey('linesweeper-cell-$cell')).hitTestable());
      await t.pumpAndSettle();
    }

    for (final cell in [
      1,
      2,
      3,
      4,
      9,
      14,
      19,
      18,
      17,
      22,
      21,
      20,
      15,
      10,
      11,
      12,
      7,
      6,
    ]) {
      await tap(cell);
    }
    expect(outcomes, isEmpty);
    await tap(1);
    expect(outcomes, [true]);
    expect(await store.readStars(linesweeperGameId), {1: 2});
    expect(resume.peek(), before);
  });
}

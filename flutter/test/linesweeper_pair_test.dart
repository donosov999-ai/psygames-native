import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/linesweeper_pair/deals.dart';
import 'package:psygames_flutter/games/linesweeper_pair/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'overlay is fixed, cannot cross the edge, and does not alter loop clues',
    () {
      final board = linesweeperPairCourse.first;
      const loop = [2, 3, 7, 11, 10, 9, 5, 6];
      const mines = {0, 2, 5, 11, 13, 14};
      expect(board.overlayAt(3), isNull);
      expect(board.overlayAt(1), isNull);
      expect(board.overlayAt(6), {6: 3, 7: 2, 10: 4});
      expect(board.won(loop: loop, mines: mines, origin: 6), isTrue);
      expect(board.won(loop: loop, mines: mines, origin: 5), isFalse);
      expect(
        board.won(loop: loop, mines: {0, 2, 6, 11, 13, 14}, origin: 6),
        isFalse,
      );
      expect(
        board.won(loop: loop.skip(1).toList(), mines: mines, origin: 6),
        isFalse,
      );
    },
  );

  testWidgets('trail level 10 wins once only after both parts', (t) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(GamePreset.clear);
    addTearDown(() => LevelLadder.onOutcome = null);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeStars(linesweeperPairGameId, {1: 2});
    final resume = ResumeStore(state, linesweeperPairGameId, 1);
    await resume.save({
      'level': 1,
      'path': [2, 3],
      'mines': [0],
    });
    final before = resume.peek();
    final reports = <bool>[];
    LevelLadder.onOutcome = (won, lesson) => reports.add(won && !lesson);
    GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
    await t.pumpWidget(MaterialApp(home: LinesweeperPairScreen(state: state)));
    await t.pumpAndSettle();

    Future<void> tap(String key) async {
      await t.tap(find.byKey(ValueKey(key)).hitTestable());
      await t.pumpAndSettle();
    }

    await tap('linesweeper-pair-mines');
    await tap('linesweeper-pair-place');
    await tap('linesweeper-cell-2');
    for (final cell in [12, 13, 14, 17, 18, 23]) {
      await tap('linesweeper-cell-$cell');
    }
    expect(reports, isEmpty);
    await tap('linesweeper-pair-loop');
    for (final cell in [12, 13, 14, 19, 24, 23, 18, 17, 12]) {
      await tap('linesweeper-cell-$cell');
    }

    expect(reports, [true]);
    expect(await store.readStars(linesweeperPairGameId), {1: 2});
    expect(resume.peek(), before);
  });
}

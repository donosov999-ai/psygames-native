import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/domino_hitori/deals.dart';
import 'package:psygames_flutter/games/domino_hitori/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('corner contact is legal; a larger orthogonal shaded block is not', () {
    final board = dominoHitoriCourse.first;
    const solved = {2, 3, 5, 9, 11, 15};
    expect(board.won(solved), isTrue);
    expect(board.dominoComponents(solved).map((part) => part.length), [
      2,
      2,
      2,
    ]);
    expect(board.won({...solved, 7}), isFalse);
    expect(board.won({...solved}..remove(5)), isFalse);
  });

  testWidgets(
    'level ten reports a single trail win and preserves personal progress',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(dominoHitoriGameId, {1: 2});
      final resume = ResumeStore(state, dominoHitoriGameId, 1);
      await resume.save({
        'level': 1,
        'shaded': [2],
      });
      final before = resume.peek();
      final reports = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => reports.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
      await t.pumpWidget(MaterialApp(home: DominoHitoriScreen(state: state)));
      await t.pumpAndSettle();

      for (final cell in [7, 8, 10, 16, 19, 21, 25, 27, 29, 35]) {
        await t.tap(
          find.byKey(ValueKey('domino-hitori-cell-$cell')).hitTestable(),
        );
        await t.pumpAndSettle();
        if (cell != 35) expect(reports, isEmpty);
      }
      expect(reports, [true]);
      expect(await store.readStars(dominoHitoriGameId), {1: 2});
      expect(resume.peek(), before);
    },
  );
}

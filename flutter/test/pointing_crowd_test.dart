import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pointing_crowd/deals.dart';
import 'package:psygames_flutter/games/pointing_crowd/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'an arrow needs one unique positive maximum; its own cell stays empty',
    () {
      final puzzle = pointingCrowdCourse.first;
      const tied = {0, 5};
      const solution = {5, 6, 10, 11};
      expect(puzzle.maximaAt(1, tied).length, greaterThan(1));
      expect(puzzle.satisfied(1, tied), isFalse);
      expect(puzzle.tiesAtArrow(1, tied), isTrue);
      expect(puzzle.won(tied), isFalse);
      expect(puzzle.won(solution), isTrue);
      expect(puzzle.won({...solution, 1}), isFalse);
    },
  );

  testWidgets(
    'the exact trail board awards once and preserves the personal draft',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(pointingCrowdGameId, {1: 2});
      final resume = ResumeStore(state, pointingCrowdGameId, 1);
      await resume.save({
        'level': 1,
        'marked': [5],
      });
      final before = resume.peek();
      final reports = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => reports.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'search'});
      await t.pumpWidget(MaterialApp(home: PointingCrowdScreen(state: state)));
      await t.pumpAndSettle();

      for (final cell in [3, 7, 16, 19, 21, 25, 33]) {
        await t.tap(find.byKey(ValueKey('crowd-cell-$cell')).hitTestable());
        await t.pumpAndSettle();
        if (cell != 33) expect(reports, isEmpty);
      }

      expect(reports, [true]);
      expect(await store.readStars(pointingCrowdGameId), {1: 2});
      expect(resume.peek(), before);
    },
  );
}

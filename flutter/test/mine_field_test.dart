import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mine_field/deals.dart';
import 'package:psygames_flutter/games/mine_field/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'clues include diagonals and the path need not cover all safe cells',
    () {
      final board = mineFieldCourse.first;
      const mines = {3, 4, 10};
      const path = [0, 1, 2, 6];
      expect(board.nearbyMines(5, mines), 2);
      expect(board.won(mines, path), isTrue);
      expect(board.won({3, 4}, path), isFalse);
      expect(board.won(mines, [0, 1, 6]), isFalse);
      expect(board.won(mines, [0, 1, 5, 6]), isFalse);
      expect(board.won(mines, [0, 1, 0, 1, 2, 6]), isFalse);
      expect(board.won(mines, [0, 4, 8, 9, 10, 6]), isFalse);
    },
  );

  testWidgets(
    'trail launches level 10 and wins once without changing the draft',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(GamePreset.clear);
      addTearDown(() => LevelLadder.onOutcome = null);
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      await store.writeStars(mineFieldGameId, {1: 2});
      final resume = ResumeStore(state, mineFieldGameId, 1);
      await resume.save({
        'level': 1,
        'mines': [3],
        'path': [0, 1],
      });
      final before = resume.peek();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
      await t.pumpWidget(MaterialApp(home: MineFieldScreen(state: state)));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('mine-field-24')), findsOneWidget);

      Future<void> tap(String key) async {
        await t.tap(find.byKey(ValueKey(key)).hitTestable());
        await t.pumpAndSettle();
      }

      for (final cell in [5, 12]) {
        await tap('mine-field-$cell');
      }
      await tap('mine-field-tool-path');
      for (final cell in [19, 24, 23, 22, 17, 16, 15]) {
        await tap('mine-field-$cell');
      }
      expect(outcomes, isEmpty);
      await tap('mine-field-tool-mine');
      await tap('mine-field-20');

      expect(outcomes, [true]);
      expect(await store.readStars(mineFieldGameId), {1: 2});
      expect(resume.peek(), before);
    },
  );
  testWidgets('returning to a personal board restores mines and the path', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    GamePreset.set({'auto': '1'});
    addTearDown(GamePreset.clear);
    final state = await SharedState.open();
    final resume = ResumeStore(state, mineFieldGameId, 1);

    Future<void> open() async {
      await t.pumpWidget(MaterialApp(home: MineFieldScreen(state: state)));
      await t.pumpAndSettle();
    }

    Future<void> tap(String key) async {
      await t.tap(find.byKey(ValueKey(key)).hitTestable());
      await t.pumpAndSettle();
    }

    await open();
    await tap('mine-field-3');
    await tap('mine-field-4');
    await tap('mine-field-tool-path');
    await tap('mine-field-1');
    expect(resume.peek()?['mines'], [3, 4]);
    expect(resume.peek()?['path'], [0, 1]);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
    await open();
    await tap('mine-field-tool-path');
    await tap('mine-field-2');
    await tap('mine-field-6');
    await tap('mine-field-tool-mine');
    await tap('mine-field-10');

    expect(await SharedLevelStore(state).readStars(mineFieldGameId), {1: 3});
    expect(resume.peek(), isNull);
  });
}

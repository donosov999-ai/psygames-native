import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final game in [
    productsGame,
    kakuroGame,
    largestNumberGame,
    summonGame,
    tomTomGame,
    dicePokerGame,
    balancedParityGame,
    numericPyramidGame,
  ]) {
    testWidgets(
      'exact level 10 in a trail preserves the personal ${game.gameId} draft',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        addTearDown(GamePreset.clear);
        addTearDown(() => LevelLadder.onOutcome = null);
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        await store.writeStars(game.gameId, {1: 1});
        final resume = ResumeStore(state, game.gameId, 1);
        await resume.save({'level': 1, 'keep': true});
        final before = resume.peek();
        final outcomes = <bool>[];
        LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
        const level = 10;
        GamePreset.set({'lvl': '$level', 'ladderGame': 'counting'});
        await t.pumpWidget(
          MaterialApp(home: HybridApp.native[game.route]!(state)),
        );
        await t.pumpAndSettle();
        expect(find.byKey(const Key('game-start')), findsNothing);
        final puzzle = game.puzzleAt(level);
        final tile = game == kakuroGame ? 'kakuro-cell' : 'diogen-logic-cell';

        Future<void> tap(String key) async {
          await t.tap(find.byKey(ValueKey(key)).hitTestable());
          await t.pump();
        }

        for (final (index, digit) in puzzle.solution.indexed) {
          if (digit > 0 && puzzle.givens[index] == unentered) {
            await tap('$tile-$index');
            for (final key in '$digit'.split('')) {
              await tap('diogen-logic-value-$key');
            }
          }
        }
        await t.pumpAndSettle();
        expect(outcomes, [true]);
        expect(await store.readStars(game.gameId), {1: 1});
        expect(resume.peek(), before);
      },
    );
  }
}

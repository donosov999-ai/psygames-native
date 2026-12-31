import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/vowel_pairs/bank.dart';
import 'package:psygames_flutter/games/vowel_pairs/model.dart';
import 'package:psygames_flutter/games/vowel_pairs/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (locale, bank) in vowelPairsBanks.entries.map(
    (e) => (e.key, e.value),
  )) {
    test(
      'WW-287 $locale requires each marked pair and excludes equal unmarked cells',
      () {
        for (final board in bank) {
          final answer = board.solutions().single;
          expect(board.accepts(answer), isTrue);
          final edge = board.dots.keys.first;
          expect(board.compatible({...answer}..remove(edge.first)), isTrue);
          expect(board.accepts({...answer}..remove(edge.first)), isFalse);
          VowelPairsBoard withDots(Map<PairEdge, bool> dots) => VowelPairsBoard(
            width: board.width,
            height: board.height,
            words: board.words,
            vowels: board.vowels,
            dots: dots,
            givens: board.givens,
          );
          expect(
            withDots({...board.dots}..remove(edge)).accepts(answer),
            isFalse,
          );
          expect(
            withDots({...board.dots, edge: !board.dots[edge]!}).accepts(answer),
            isFalse,
          );
        }
      },
    );
  }

  testWidgets('WW-287 a valid placement advances the ladder after resuming', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await t.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    final board = vowelPairsBanks['en']!.first;
    final solution = board.solutions().single;

    Future<void> tap(String key) async {
      final target = find.byKey(ValueKey(key));
      await t.ensureVisible(target);
      await t.tap(target);
      await t.pumpAndSettle();
    }

    Future<void> open() async {
      LevelLadder.newScreen();
      await t.pumpWidget(MaterialApp(home: VowelPairsScreen(state: state)));
      await t.pumpAndSettle();
      await tap('game-start');
    }

    final used = <PairCell>{};
    await open();
    for (final (i, word) in board.words.indexed) {
      final choice =
          [
            for (final start in board.cells)
              for (var direction = 0; direction < pairSteps.length; direction++)
                (start: start, direction: direction),
          ].firstWhere(
            (move) => board
                .placement(word, move.start, move.direction)
                .entries
                .every(
                  (tile) =>
                      solution[tile.key] == tile.value &&
                      !used.contains(tile.key),
                ),
          );
      await tap('vowel-pair-word-$word');
      await tap('vowel-pair-direction-${choice.direction}');
      await tap('vowel-pair-cell-${choice.start.q}-${choice.start.r}');
      used.addAll(board.placement(word, choice.start, choice.direction).keys);
      if (i == 0) {
        await t.pumpWidget(const SizedBox());
        await open();
      }
    }
    final key = SharedState.levelKey('vowel_letter_pairs', state.activeProfile);
    expect(state.get(key), '2');
  });
}

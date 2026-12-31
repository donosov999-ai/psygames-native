import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/hexa_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/double_crossword/bank.dart';
import 'package:psygames_flutter/games/jump_crossword/bank.dart';
import 'package:psygames_flutter/games/letter_walk/screen.dart';
import 'package:psygames_flutter/games/vowel_pairs/bank.dart';
import 'package:psygames_flutter/games/vowel_pairs/model.dart';
import 'package:psygames_flutter/games/vowel_pairs/screen.dart';
import 'package:psygames_flutter/games/word_crossword/screen.dart';
import 'package:psygames_flutter/games/word_crossword/shaded.dart';
import 'package:psygames_flutter/games/word_fill/screen.dart';
import 'package:psygames_flutter/games/word_labyrinth/bank.dart';
import 'package:psygames_flutter/games/word_snakes/bank.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

import 'support/diogen_words_answers.dart';
import 'support/spatial_frame_capture.dart';

void main() {
  final directory = Platform.environment['WW_WORDS_FRAMES'];
  if (directory == null) {
    test('capture runs only with WW_WORDS_FRAMES', () {});
    return;
  }
  final width = double.tryParse(Platform.environment['WW_WIDTH'] ?? '') ?? 402;
  final selected = Platform.environment['WW_CAPTURE_IDS']?.split(',').toSet();
  const ids = {
    '075': '/games/word-crossword?mode=diagramless',
    '243': '/games/word-crossword?mode=scrabble',
    '133': hexaWordsRoute,
    '270': '/games/letter-walk?mode=tangled',
    '162': '/games/word-crossword?mode=kropki',
    '296': '/games/word-crossword?mode=x',
    '168': '/games/word-crossword?mode=fragments',
    '151': '/games/word-crossword?mode=jumping',
    '092': '/games/word-crossword?mode=double',
    '294': '/games/word-labyrinth',
    '244': '/games/word-crossword?mode=snakes',
    '287': vowelPairsRoute,
  };

  for (final brightness in Brightness.values) {
    for (final entry in ids.entries) {
      if (selected != null && !selected.contains(entry.key)) continue;
      testWidgets('WW-${entry.key} ${brightness.name} entry, board and result', (
        t,
      ) async {
        final locale = brightness == Brightness.dark ? 'en' : 'ru';
        final capture = SpatialFrameCapture(t, directory);
        await capture.prepare();
        await t.runAsync(() => L.load(locale));
        t.view.physicalSize = Size(width, width == 312 ? 730 : 874);
        LevelLadder.newScreen();
        final state = await capture.open(
          entry.value,
          brightness,
          initialPrefs: {'language': locale},
          autoStart: false,
        );
        Future<void> save(String phase) =>
            capture.save('ww${entry.key}-${brightness.name}-$phase');
        await save('entry');
        await capture.tap('game-start');
        await save('game');

        final crossword = WordCrosswordMode.values
            .where((mode) => mode.route == entry.value)
            .firstOrNull;
        final fill = WordFillMode.values
            .where((mode) => mode.route == entry.value)
            .firstOrNull;
        late final String id;
        if (crossword != null) {
          id = crossword.progressId(locale);
          final board = crossword.bank(locale)!.first;
          final answer = board.solutions().single;
          final placements = board.runs(answer).toList();
          await capture.tap('word-crossword-word-${placements.first.text}');
          await capture.tap(
            'word-crossword-cell-${board.height - 1}-${board.width - 1}',
          );
          await save('invalid');
          var down = false;
          for (final run in placements) {
            await capture.tap('word-crossword-word-${run.text}');
            if (run.down != down) {
              await capture.tap('word-crossword-direction');
              down = !down;
            }
            await capture.tap(
              'word-crossword-cell-${run.start.row}-${run.start.column}',
            );
          }
          if (board is ShadedCrosswordBoard) {
            await capture.tap('word-crossword-shade');
            for (final cell in board.blanks(answer)) {
              await capture.tap(
                'word-crossword-cell-${cell.row}-${cell.column}',
              );
            }
          }
        } else if (fill != null) {
          id = fill.progressId(locale);
          final (answer, givens) = switch (fill) {
            WordFillMode.jumping => (
              jumpingCrosswordBanks[locale]!.first.solutions().single,
              jumpingCrosswordBanks[locale]!.first.givens,
            ),
            WordFillMode.doubleCrossword => (
              doubleCrosswordBanks[locale]!.first.solutions().single,
              doubleCrosswordBanks[locale]!.first.givens,
            ),
            WordFillMode.scrabbleSnakes => (
              scrabbleSnakesBanks[locale]!.first.solutions().single,
              scrabbleSnakesBanks[locale]!.first.starts,
            ),
            WordFillMode.labyrinth => (
              wordLabyrinthBanks[locale]!.first.solutions().single,
              wordLabyrinthBanks[locale]!.first.givens,
            ),
          };
          final edits = answer.entries
              .where((tile) => !givens.containsKey(tile.key))
              .toList();
          for (final (i, tile) in edits.indexed) {
            final cell = 'word-fill-cell-${tile.key.row}-${tile.key.column}';
            await capture.tap(cell);
            if (i == edits.length - 1) {
              final wrong = answer.values.firstWhere(
                (letter) => letter != tile.value,
              );
              await capture.tap('word-fill-letter-$wrong');
              await save('invalid');
            }
            await capture.tap('word-fill-letter-${tile.value}');
          }
        } else if (entry.value == hexaWordsRoute) {
          id = locale == 'ru' ? '${hexaWordsGameId}_ru' : hexaWordsGameId;
          final board = hexaWordBanks[locale]!.first;
          final answer = solutions(
            board,
            LetterGridMode.hexa,
            0,
            board.givens,
            board.words,
          ).single;
          final edits = answer.entries
              .where((tile) => !board.givens.containsKey(tile.key))
              .toList();
          for (final (i, tile) in edits.indexed) {
            await capture.tap('letter-grid-${tile.key.x}-${tile.key.y}');
            if (i == edits.length - 1) {
              final wrong = answer.values.firstWhere(
                (letter) => letter != tile.value,
              );
              final chip = find.widgetWithText(ActionChip, wrong);
              await t.ensureVisible(chip);
              await t.tap(chip);
              await t.pumpAndSettle();
              await save('invalid');
            }
            final chip = find.widgetWithText(ActionChip, tile.value);
            await t.ensureVisible(chip);
            await t.tap(chip);
            await t.pumpAndSettle();
          }
        } else if (entry.value == vowelPairsRoute) {
          id = locale == 'ru' ? 'vowel_letter_pairs_ru' : 'vowel_letter_pairs';
          final board = vowelPairsBanks[locale]!.first;
          final answer = board.solutions().single;
          final used = <PairCell>{};
          await capture.tap(
            'vowel-pair-cell-${board.width - 1}-${board.height - 1}',
          );
          await save('invalid');
          for (final word in board.words) {
            final move =
                [
                  for (final start in board.cells)
                    for (
                      var direction = 0;
                      direction < pairSteps.length;
                      direction++
                    )
                      (start: start, direction: direction),
                ].firstWhere(
                  (move) => board
                      .placement(word, move.start, move.direction)
                      .entries
                      .every(
                        (tile) =>
                            answer[tile.key] == tile.value &&
                            !used.contains(tile.key),
                      ),
                );
            await capture.tap('vowel-pair-word-$word');
            await capture.tap('vowel-pair-direction-${move.direction}');
            await capture.tap(
              'vowel-pair-cell-${move.start.q}-${move.start.r}',
            );
            used.addAll(board.placement(word, move.start, move.direction).keys);
          }
        } else {
          const mode = LetterWalkMode.tangled;
          id = mode.progressId(locale);
          final board = mode.bank(locale)!.first;
          final answer = board.solutions().single.entries.single;
          await capture.tap('letter-walk-cell-${answer.key}');
          await capture.tap(
            'letter-walk-letter-${board.options.firstWhere((letter) => letter != answer.value)}',
          );
          await save('invalid');
          await capture.tap('letter-walk-cell-${answer.key}');
          await capture.tap('letter-walk-letter-${answer.value}');
        }
        expect(state.get(SharedState.levelKey(id, state.activeProfile)), '2');
        await save('win');
      });
    }
  }
}

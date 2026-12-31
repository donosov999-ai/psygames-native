import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/kropki_word_pair/bank.dart';
import 'package:psygames_flutter/games/kropki_word_pair/model.dart';
import 'package:psygames_flutter/games/kropki_word_pair/screen.dart';
import 'package:psygames_flutter/games/word_snakes/bank.dart';
import 'package:psygames_flutter/games/word_snakes/model.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

import 'support/spatial_frame_capture.dart';

Iterable<GarlandPlacement> solvedGarlands(KropkiWordPair board) sync* {
  final a = board.loops(null).take(2).length;
  final b = board.crossword(null).solutions().take(2).length;
  for (final place in board.placements()) {
    if (place.side == KropkiSide.loop ? a != 2 : b != 2) continue;
    if (board.loops(place).take(2).length == 1 &&
        board.crossword(place).solutions().take(2).length == 1) {
      yield place;
    }
  }
}

void main() {
  for (final locale in ['ru', 'en']) {
    test(
      'WW-160 $locale has one joint solution and only adds clues to one side',
      () {
        for (final board in kropkiWordPairBanks[locale]!) {
          final place = solvedGarlands(board).single;
          final loop = board.loops(place).single;
          final letters = board.crossword(place).solutions().single;
          expect(
            board.accepts(placement: place, loop: loop, filled: letters),
            isTrue,
          );
          expect(
            board.accepts(
              placement: place,
              loop: {...loop}..remove(loop.first),
              filled: letters,
            ),
            isFalse,
          );
          final wrong = board.dots.first.before;
          expect(board.validAnchor(wrong), isFalse);
          expect(
            board.accepts(
              placement: (side: place.side, start: wrong),
              loop: loop,
              filled: letters,
            ),
            isFalse,
          );
          expect(
            board.clues(place.side, place).length,
            board.dots.length + board.garlandDots.length,
          );
        }
      },
    );

    test(
      'WW-244 $locale partitions all words, with an actual black-cell boundary',
      () {
        for (final board in scrabbleSnakesBanks[locale]!) {
          final answer = board.solutions().single;
          expect(board.accepts(answer), isTrue);
          final blank = answer.entries
              .firstWhere((cell) => cell.value == ScrabbleSnakesBoard.empty)
              .key;
          final shade = answer.entries
              .firstWhere((cell) => cell.value == ScrabbleSnakesBoard.shade)
              .key;
          expect(
            board.accepts({...answer, blank: ScrabbleSnakesBoard.shade}),
            isFalse,
          );
          expect(
            board.accepts({...answer, shade: ScrabbleSnakesBoard.empty}),
            isFalse,
          );
        }
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'WW-160 ${brightness.name} restores loop and credits after both puzzles',
      (t) async {
        final directory = Platform.environment['WW_HYBRID_FRAMES'];
        final locale = brightness == Brightness.light ? 'ru' : 'en';
        final frame = SpatialFrameCapture(t, directory ?? '');
        if (directory != null) {
          await frame.prepare();
          if (Platform.environment['WW_HYBRID_WIDTH'] == '312') {
            t.view.physicalSize = const Size(312, 730);
          }
        }
        await t.runAsync(() => L.load(locale));
        final board = kropkiWordPairBanks[locale]!.first;
        final placement = solvedGarlands(board).single;

        Future<void> save(String phase) async {
          if (directory != null) {
            await frame.save('ww160-${brightness.name}-$phase');
          }
        }

        Future<SharedState> open({Map<String, Object> prefs = const {}}) async {
          LevelLadder.newScreen();
          return frame.open(
            kropkiWordPairRoute,
            brightness,
            autoStart: false,
            initialPrefs: {'language': locale, ...prefs},
          );
        }

        final state = await open();
        final key = SharedState.levelKey(
          locale == 'ru' ? 'kropki_loop_crossword_ru' : 'kropki_loop_crossword',
          state.activeProfile,
        );
        await save('entry');
        await frame.tap('game-start');
        await save('game-loop');
        await save('game');
        await frame.tap('kropki-pair-side-words');
        await frame.tap('kropki-pair-garland');
        await save('garland');
        await frame.tap('kropki-pair-cell-${board.index(placement.start)}');
        await frame.tap('kropki-pair-side-loop');
        final loop = board.loops(placement).single;
        for (final edge in loop) {
          await frame.tap('kropki-pair-edge-${edge.first}-${edge.second}');
        }
        expect(state.get(key), isNull);
        await save('loop-complete');

        final prefs = state.snapshot();
        await open(prefs: prefs.cast<String, Object>());
        await frame.tap('game-start');
        await frame.tap('kropki-pair-side-words');
        final crossword = board.crossword(placement);
        final filled = crossword.solutions().single;
        var down = false;
        for (final word in crossword.runs(filled)) {
          await frame.tap('kropki-pair-word-${word.text}');
          if (down != word.down) {
            await frame.tap('kropki-pair-direction');
            down = !down;
          }
          await frame.tap('kropki-pair-cell-${board.index(word.start)}');
        }
        final current = await SharedState.open();
        expect(current.get(key), '2');
        await save('win');
      },
    );
  }
}

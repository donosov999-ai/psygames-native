import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/alphabet_link/bank.dart';
import 'package:psygames_flutter/games/alphabet_link/screen.dart';
import 'package:psygames_flutter/games/common_letters/model.dart';
import 'package:psygames_flutter/games/common_letters/screen.dart';
import 'package:psygames_flutter/games/dots_connect/board.dart';
import 'package:psygames_flutter/games/dots_connect/model.dart';
import 'package:psygames_flutter/games/letter_walk/screen.dart';
import 'package:psygames_flutter/games/letter_weights/model.dart';
import 'package:psygames_flutter/games/letter_weights/screen.dart';
import 'package:psygames_flutter/games/word_search/restore_word_search.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

import 'support/spatial_frame_capture.dart';

void main() {
  final directory = Platform.environment['WW_EARLY_FRAMES'];
  if (directory == null) {
    test('capture runs only with WW_EARLY_FRAMES', () {});
    return;
  }
  final width =
      double.tryParse(Platform.environment['WW_EARLY_WIDTH'] ?? '') ?? 312;
  for (final brightness in Brightness.values) {
    for (final (id, route, progress) in [
      ('036', alphabetLinkRoute, 'alphabet_link_ru'),
      (
        '054',
        LetterWalkMode.boggle.route,
        LetterWalkMode.boggle.progressId('ru'),
      ),
      (
        '167',
        LetterWalkMode.cocktail.route,
        LetterWalkMode.cocktail.progressId('ru'),
      ),
      ('169', letterWeightsRoute, 'letter_weights_ru'),
      ('064', commonLettersRoute, 'common_letters_ru'),
      ('295', restoreWordSearchRoute, WordSearchMode.restore.progressId('ru')),
    ]) {
      testWidgets('WW-$id ${brightness.name} at ${width.toInt()} px', (
        t,
      ) async {
        final frame = SpatialFrameCapture(t, directory);
        await frame.prepare();
        t.view.physicalSize = Size(width, width == 312 ? 730 : 874);
        LevelLadder.newScreen();
        final state = await frame.open(
          route,
          brightness,
          initialPrefs: {'language': 'ru'},
          autoStart: false,
        );
        Future<void> save(String phase) =>
            frame.save('ww$id-${brightness.name}-$phase');
        final key = SharedState.levelKey(progress, state.activeProfile);
        await save('entry');
        await frame.tap('game-start');
        await save('game');

        switch (id) {
          case '036':
            final board = alphabetLinkBanks['ru']!.first;
            Future<void> draw(List<Cell> path) async {
              final rect = t.getRect(find.byType(DotsBoard));
              final step = (math.min(rect.width, rect.height) - 8) / board.size;
              final origin =
                  rect.center -
                  Offset(step * board.size / 2, step * board.size / 2);
              Offset at(Cell point) =>
                  origin +
                  Offset((point.col + .5) * step, (point.row + .5) * step);
              final gesture = await t.startGesture(at(path.first));
              for (final point in path.skip(1)) {
                await gesture.moveTo(at(point));
                await t.pump();
              }
              await gesture.up();
              await t.pumpAndSettle();
            }
            await draw([const Cell(0, 0), const Cell(1, 0), const Cell(2, 0)]);
            expect(find.text('0/2'), findsOneWidget);
            await save('invalid');
            for (final path in board.solution.values) {
              await draw(path);
            }
          case '169':
            final board = letterWeightBanks['ru']!.first;
            final solution = board.solutions().single;
            final letters = solution.keys.toList();
            Future<void> assign(String letter, int value) async {
              await frame.tap('letter-weights-cell-$letter');
              await frame.tap('letter-weights-digit-$value');
            }
            await assign(letters[0], solution[letters[1]]!);
            await assign(letters[1], solution[letters[0]]!);
            await assign(letters[2], solution[letters[2]]!);
            expect(state.get(key), isNull);
            await save('invalid');
            await assign(letters[0], solution[letters[0]]!);
            await assign(letters[1], solution[letters[1]]!);
          case '295':
            await frame.tap('restore-word-cell-0');
            await frame.tap('restore-word-cell-1');
            expect(find.byKey(const Key('restore-word-error')), findsOneWidget);
            await save('invalid');
            final board = restoreWordSearchBanks['ru']!.first;
            final solution = board.solutions().single;
            for (final entry in solution.entries) {
              await frame.tap('restore-word-cell-${entry.key}');
              await frame.tap('word-search-letter-${entry.value}');
            }
            for (final word in board.words) {
              final path = board.pathsWith(word, solution).single;
              await frame.tap('restore-word-cell-${path.first}');
              await frame.tap('restore-word-cell-${path.last}');
            }
          case '064':
            final board = commonLettersBanks['ru']!.first;
            final solution = board.solutions().single;
            Future<void> place(int node, String word) async {
              await frame.tap('common-letters-node-$node');
              await frame.tap('common-letters-word-$word');
            }
            await place(0, solution[1]!);
            await place(1, solution[0]!);
            await place(2, solution[2]!);
            expect(state.get(key), isNull);
            await save('invalid');
            await place(0, solution[0]!);
            await place(1, solution[1]!);
          default:
            final mode = id == '054'
                ? LetterWalkMode.boggle
                : LetterWalkMode.cocktail;
            final board = mode.bank('ru')!.first;
            final answer = board.solutions().single.values.single;
            final wrong = board.options.firstWhere(
              (letter) => letter != answer,
            );
            await frame.tap('letter-walk-letter-$wrong');
            expect(state.get(key), isNull);
            await save('invalid');
            await frame.tap('letter-walk-letter-$answer');
        }
        expect(state.get(key), '2');
        await save('win');
      });
    }
  }
}

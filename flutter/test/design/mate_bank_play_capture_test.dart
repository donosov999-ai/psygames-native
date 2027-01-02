import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_common/board.dart';
import 'package:psygames_flutter/games/chess_mate_bank/mate_attempt.dart';
import 'package:psygames_flutter/games/chess_mate_bank/positions.dart';
import 'package:psygames_flutter/games/chess_mate_bank/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../support/game_clock_fake.dart';
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('MATE_BANK_CAPTURE_DIR');

void main() {
  for (final (bank, level, position) in [
    (MateBank.beginner, 5, beginnerMates[4]),
    (MateBank.advanced, 1, advancedMates.first),
    (MateBank.advanced, 3, advancedMates[2]),
  ]) {
    for (final viewport in [const Size(312, 680), const Size(402, 874)]) {
      for (final brightness in Brightness.values) {
        final layout =
            '${viewport.width.toInt()}x${viewport.height.toInt()}-${brightness.name}';
        testWidgets('${bank.name} mate in ${position.moves} $layout', (
          t,
        ) async {
          useFakeGameClock(t);
          LevelLadder.newScreen();
          addTearDown(LevelLadder.newScreen);
          final capture = SpatialFrameCapture(t, '$_out/$layout');
          await capture.prepare();
          t.view.physicalSize = viewport;
          final state = await capture.open(
            bank.route,
            brightness,
            autoStart: false,
            initialPrefs: {
              'psygames_${bank.gameId}_level___shared__': '$level',
              'psygames_${bank.gameId}_best___shared__': '$level',
            },
          );
          final board = find.byType(ChessBoardView);
          final footer = find.byKey(const Key('game-bar-aurora'));
          final next = find.byKey(const Key('mate-bank-next'));
          final bounds = (t.getRect(board), t.getRect(footer));
          final model = MateAttempt(position);
          final store = SharedLevelStore(state);
          final mainGame = bank == MateBank.beginner
              ? 'scholars_mate'
              : 'find_move';
          final mainLevel = await store.readInt('$mainGame.level');

          Future<void> photo(String stage) async {
            if (_out.isNotEmpty) {
              await capture.save(
                '${bank.name}-mate-${position.moves}-$stage',
                settleArt: false,
                pixelRatio: 1,
              );
            }
          }

          int index(String square) =>
              (8 - int.parse(square[1])) * 8 + square.codeUnitAt(0) - 97;
          Future<void> tapSquare(String square) async {
            final cell = find.byKey(
              ValueKey('mate-bank-square-${index(square)}'),
            );
            expect(cell.hitTestable(), findsOneWidget);
            await t.tap(cell);
            await t.pump();
          }

          final initial = t.widget<ChessBoardView>(board).pieces;
          List<(int, String, bool)> pieces(Map<int, BoardPiece> map) => [
            for (final e in map.entries) (e.key, e.value.type, e.value.white),
          ];
          final wrong = [
            for (final rank in '12345678'.split(''))
              for (final file in 'abcdefgh'.split(''))
                ...model.legalMovesFrom('$file$rank'),
          ].firstWhere((move) => !position.tree.containsKey(move));
          await photo('entry');
          for (var i = 0; i < 3; i++) {
            await tapSquare(wrong.substring(0, 2));
            await tapSquare(wrong.substring(2, 4));
            expect(t.widget<ChessBoardView>(board).outlines.keys, [
              index(wrong.substring(2, 4)),
            ]);
            expect(
              pieces(t.widget<ChessBoardView>(board).pieces),
              pieces(initial),
            );
            expect(find.text(L.t('incorrect')), findsOneWidget);
            expect(
              find.byKey(const Key('answer-feedback-center-bad')),
              findsNothing,
            );
            expect((t.getRect(board), t.getRect(footer)), bounds);
            expect(next, findsNothing);
            if (i == 0) await photo('incorrect');
            await t.pump(const Duration(milliseconds: 650));
          }

          var tree = position.tree;
          for (var turn = 0; turn < position.moves; turn++) {
            final move = tree.keys.first;
            final child = tree[move]! as MateTree;
            await tapSquare(move.substring(0, 2));
            final selected = t.widget<ChessBoardView>(board);
            expect(selected.selected, index(move.substring(0, 2)));
            expect(selected.targets, contains(index(move.substring(2, 4))));
            if (turn == 0) await photo('selected');
            await tapSquare(move.substring(2, 4));
            final outcome = model.play(move);
            expect((t.getRect(board), t.getRect(footer)), bounds);
            if (outcome == MateMove.solved) break;
            expect(outcome, MateMove.continued);
            expect(next, findsNothing);
            expect(await store.readStars(bank.gameId), isEmpty);
            final reply = model.lastMove!;
            expect(
              t.widget<ChessBoardView>(board).outlines.keys,
              unorderedEquals([
                index(reply.substring(0, 2)),
                index(reply.substring(2, 4)),
              ]),
            );
            if (turn == 0) await photo('defended');
            tree = child[reply]! as MateTree;
          }
          expect(model.solved, isTrue);
          await t.pumpAndSettle();
          expect(next, findsOneWidget);
          expect(await store.readStars(bank.gameId), {level: 1});
          expect(
            t.widget<LevelResult>(find.byType(LevelResult)).report?.awardStars,
            1,
          );
          expect(await store.readInt('$mainGame.level'), mainLevel);
          expect(await store.readStars(mainGame), isEmpty);
          await photo('checkmate');
        });
      }
    }
  }
}

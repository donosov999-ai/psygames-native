import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/animal_queue/model.dart';
import 'package:psygames_flutter/games/animal_queue/screen.dart';
import 'package:psygames_flutter/games/sorting_pilot/boards.dart';
import 'package:psygames_flutter/games/sorting_pilot/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'free'});
    await L.load('ru');
    GamePreset.set(const {});
  });

  test(
    'каждая очередь имеет единственное решение, подсказки не требуют соседства',
    () {
      for (var board in beforeQueues) {
        expect(countOrders(board.animals.length, board.clues), 1);
        for (final move in queueSteps(board)) {
          expect(board.legal(), [move]);
          board = board.play(move)!;
        }
        expect(board.done, isTrue);
      }
      expect(const QueueClue(ClueKind.before, 0, 1).holds([0, 2, 1]), isTrue);
    },
  );

  test('все наборы шариков выдаются строго последовательно', () {
    expect(flipTubeBoards.first.move(1), isNull);
    expect(flipTubeBoards.first.move(2), isNull);
    expect(
      FlipTubes([
        [2, 1, 3],
      ]).move(1),
      isNull,
    );
    expect(
      FlipTubes([
        [1],
      ]).move(-1),
      isNull,
    );
    for (var board in flipTubeBoards) {
      final contents = board.tubes.expand((tube) => tube).toList()..sort();
      expect(contents, List.generate(contents.length, (i) => i + 1));
      for (final move in flipTubeSteps(board)) {
        final next = board.move(move)!;
        expect(next.next, board.next + (move > 0 ? 1 : 0));
        board = next;
      }
      expect(board.solved, isTrue);
    }
  });

  test('в цепочках учтены оба края и решение единственно', () {
    int countWays(TraitChain board) {
      if (board.solved) return 1;
      var total = 0;
      for (var i = 0; i < board.strips.length; i++) {
        final next = board.place(i);
        if (next != null) total += countWays(next);
      }
      return total;
    }

    expect(TraitChain.oneChange('012', '012'), isFalse);
    expect(TraitChain.oneChange('012', '002'), isTrue);
    expect(TraitChain.oneChange('012', '102'), isFalse);
    expect(traitChainBoards.first.place(1), isNull);
    final stranded = TraitChain('000', '222', ['100']);
    expect(stranded.place(0), isNull);
    for (var board in traitChainBoards) {
      expect(countWays(board), 1);
      for (final move in traitChainSteps(board)) {
        board = board.place(move)!;
      }
      expect(board.solved, isTrue);
    }
  });

  for (final (route, id) in [
    (beforeQueueRoute, beforeQueueId),
    (flipTubesRoute, flipTubesId),
    (traitChainRoute, traitChainId),
  ]) {
    testWidgets('$id: отказ, отмена, восстановление и один зачёт', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(312, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await SharedState.open();
      final outcomes = <bool>[];
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      LevelLadder.onOutcome = (passed, _) => outcomes.add(passed);
      addTearDown(() {
        LevelResult.effects = effects;
        LevelLadder.onOutcome = null;
      });

      final isQueue = route == beforeQueueRoute;
      final isFlip = route == flipTubesRoute;
      Finder target(int move) => find.byKey(
        ValueKey(switch (route) {
          beforeQueueRoute => 'aq-animal-$move',
          traitChainRoute => 'trait-strip-$move',
          _ => move < 0 ? 'flip-turn-${-move - 1}' : 'flip-take-${move - 1}',
        }),
      );
      Future<void> tapMove(int move) async {
        await tester.tap(target(move));
        await tester.pumpAndSettle();
      }

      Future<void> open() async {
        final screen = switch (route) {
          beforeQueueRoute => beforeQueueScreen(state),
          traitChainRoute => traitChainScreen(state),
          _ => flipTubesScreen(state),
        };
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sorting-ranked-start')));
        await tester.pumpAndSettle();
      }

      final moves = switch (route) {
        beforeQueueRoute => queueSteps(beforeQueues.first),
        traitChainRoute => traitChainSteps(traitChainBoards.first),
        _ => flipTubeSteps(flipTubeBoards.first),
      };
      final undo = find.byIcon(Icons.undo);
      List<int> queue() => tester
          .widget<AnimalQueueBoard>(find.byType(AnimalQueueBoard))
          .game
          .queue;
      await open();
      final undoCenter = tester.getCenter(undo);
      await tapMove(isQueue ? 0 : 1);
      expect(find.text(L.t('incorrect')), findsOneWidget);
      expect(tester.getCenter(undo), undoCenter);
      expect(outcomes, isEmpty);
      await tapMove(moves.first);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      if (isQueue) {
        expect(queue(), isEmpty);
      } else if (isFlip) {
        expect(find.text(L.f('sortingFlipNext', {'n': '1'})), findsOneWidget);
        await tapMove(1);
        expect(find.text(L.t('incorrect')), findsOneWidget);
      } else {
        expect(tester.widget<InkWell>(target(moves.first)).onTap, isNotNull);
      }

      // Reopen after a partial attempt, then complete from the restored board.
      final partial = isFlip ? 2 : 1;
      for (final move in moves.take(partial)) {
        await tapMove(move);
      }
      await tester.pumpWidget(const SizedBox());
      await open();
      if (isQueue) {
        expect(queue(), [moves.first]);
      } else if (isFlip) {
        expect(find.text(L.f('sortingFlipNext', {'n': '2'})), findsOneWidget);
      } else {
        expect(tester.widget<InkWell>(target(moves.first)).onTap, isNull);
      }
      for (final move in moves.skip(partial)) {
        await tapMove(move);
      }
      expect(outcomes, [true]);
      expect(state.get('psygames_${id}_best___shared__'), '2');
      expect(tester.takeException(), isNull);
    });
  }
}

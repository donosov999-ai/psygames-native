import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sorting_workshop/model.dart';
import 'package:psygames_flutter/games/sorting_workshop/registry.dart';
import 'package:psygames_flutter/games/sorting_workshop/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('all 72 layouts can be won through legal moves', () {
    expect(WorkshopMode.values, hasLength(20));
    for (final mode in WorkshopMode.values) {
      expect(
        mode.levels,
        hasLength(
          mode == WorkshopMode.queueMerge ||
                  mode == WorkshopMode.subsequence ||
                  mode == WorkshopMode.intersections ||
                  mode == WorkshopMode.crewSchedule
              ? 6
              : 3,
        ),
      );
      for (final (level, initial) in mode.levels.indexed) {
        expect(initial.won, isFalse);
        final solution = initial.solve();
        expect(solution, isNotEmpty, reason: '${mode.id}, level ${level + 1}');
        var board = initial;
        for (final action in solution!) {
          final next = board.play(action);
          expect(next, isNotNull);
          board = next!;
        }
        expect(board.won, isTrue);
      }
    }
  });

  test('adjacent swap counts pointer steps and forbids ordered exchanges', () {
    final initial = neighborBoards.first;
    expect(initial.play(0), isNull);
    expect(initial.play(1), isNull);
    expect(initial.play(2)!.cursor, 1);
    expect(initial.solve(), [2, 1, 0, 1]);
  });

  test('a full tube ejects from the opposite side', () {
    final initial = twoEndsBoards.first;
    expect(initial.play(0)!.tube, [4, 1, 2]);
    expect(initial.play(1)!.tube, [2, 3, 4]);
    expect(initial.tube, [1, 2, 3]);
    expect(initial.play(0)!.play(1)!.won, isTrue);
    expect(initial.play(1)!.play(0)!.won, isFalse);
  });

  test('second criterion breaks ties, equal cards can use either order', () {
    const board = TwoCriteria([(1, 1), (1, 1), (1, 2), (2, 1)]);
    expect(board.play(0), isNotNull);
    expect(board.play(1), isNotNull);
    expect(board.play(2), isNull);
    expect(board.play(3), isNull);
    expect(board.play(1)!.play(0)!.play(2)!.play(3)!.won, isTrue);
  });

  test('membership requires exactly the given traits, including no traits', () {
    const board = Intersections(3, [5, 0]);
    expect(board.actionCount, 8);
    expect(board.play(1), isNull);
    expect(board.play(7), isNull);
    expect(board.play(5)!.play(0)!.won, isTrue);
  });

  test('seating closes the cycle and admits either orientation', () {
    const openPath = Seating(4, [(0, 1), (1, 2), (2, 3)]);
    expect(openPath.play(1)!.play(2)!.play(3), isNull);
    final square = seatingBoards.first;
    expect(square.play(2)!.play(1)!.play(3)!.won, isTrue);
    expect(square.play(3)!.play(1)!.play(2)!.won, isTrue);
  });

  test('kits consume the shared stock once and goals match the maximum', () {
    final board = kitBoards.first;
    expect(board.play(0)!.remaining, [0, 0]);
    expect(board.play(0)!.play(1), isNull);
    expect(board.play(1)!.play(1), isNull);
    for (final level in kitBoards) {
      expect(
        Kits(level.stock, level.recipes, level.target + 1).solve(),
        isNull,
      );
    }
  });

  test('parking respects arrival capacity and only releases the top car', () {
    final parked = parkingBoards.first.play(0)!.play(0)!;
    expect(parked.play(0), isNull);
    final departure = parked.play(1)!;
    expect(departure.next, 1);
    expect(departure.play(1), isNull);
    expect(departure.play(0)!.play(1)!.play(0)!.won, isTrue);
  });

  test('weight limit accepts equality, rejects overload and permits equivalent bins', () {
    const exact = WeightBins(8, [5, 3], 1, [0, 0]);
    expect(exact.play(0)!.play(0)!.won, isTrue);
    expect(exact.play(1)!.play(1)!.won, isTrue);
    expect(weightBoards.first.play(0)!.play(0), isNull);
    for (final level in weightBoards) {
      expect(
        WeightBins(
          level.capacity,
          level.weights,
          level.limit - 1,
          level.loads,
        ).solve(),
        isNull,
      );
    }
  });

  test(
    'assignments distinguish forbidden choices and several winning orders',
    () {
      final board = preferenceBoards[1];
      expect(board.play(3), isNull);
      expect(board.play(2), isNotNull);
      expect(board.play(0)!.play(1)!.play(3)!.play(2)!.won, isTrue);
      expect(board.play(1)!.play(0)!.play(3)!.play(2)!.won, isTrue);
    },
  );

  test('the first fitting gap is used and a poor order can block a piece', () {
    final board = firstFitBoards.first;
    expect(board.play(0)!.slots, [
      [0],
      [],
    ]);
    expect(board.play(0)!.play(1)!.play(2), isNull);
    expect(board.play(2)!.play(0)!.play(1)!.won, isTrue);
  });

  test('work queues use the left tie-break and reroute at the threshold', () {
    const tied = Dispatch([(2, 2)], [0], 3, 1);
    expect(tied.play(0)!.lanes, [
      [0],
      [],
    ]);
    final board = dispatchBoards.first;
    final saturated = board.play(0)!.play(1)!;
    expect(saturated.loads, [4, 0]);
    expect(saturated.play(2)!.loads, [4, 5]);
    expect(saturated.play(2)!.play(3)!.won, isTrue);
    expect(saturated.play(3)!.play(2)!.won, isFalse);
  });

  test('coin cycle opens a buffer only at the first wrong slot', () {
    final initial = coinBoards.first;
    expect(initial.play(1), isNull);
    final open = initial.play(0)!;
    expect(open.buffer, 2);
    expect(open.slots, [null, 3, 1, 4]);
    expect(open.play(4), isNull);
    expect(open.play(2)!.play(1)!.play(4)!.won, isTrue);
  });

  test(
    'equal queue heads admit both choices and the convoy still respects FIFO',
    () {
      final ties = queueMergeBoards[1];
      expect(ties.play(0), isNotNull);
      expect(ties.play(1), isNotNull);
      final convoy = queueMergeBoards[3];
      expect(convoy.play(0), isNull);
      expect(convoy.play(1)!.play(0)!.play(1)!.play(0)!.won, isTrue);
    },
  );

  test('card scores count each card once and reject overwriting twice', () {
    final first = runScoreBoards.first;
    expect(first.play(1)!.score, 3);
    final longer = runScoreBoards[1].play(1)!;
    expect(longer.play(1), isNull);
    expect(longer.play(3)!.score, 4);
  });

  test('rail siding uses opposite ends of the depot and main line', () {
    final board = railBoards.first;
    expect(board.play(1), isNull);
    final main = board.play(0)!.play(2)!;
    expect(main.rail, [1, 3]);
    expect(main.play(1)!.depots.first, [1]);
    final full = main.play(2)!;
    expect(full.rail.length, full.capacity);
    expect(full.play(0), isNull);
  });

  test('domino flips are allowed and open chains do not require a cycle', () {
    final first = dominoChainBoards.first;
    expect(first.play(1)!.order, [1]);
    expect(first.play(0)!.play(2), isNull);
    expect(first.play(0)!.play(3), isNotNull);
    expect(first.play(7), isNull);
  });

  test('crew scheduling respects dependencies and daily crew totals', () {
    final initial = scheduleBoards.first;
    final after = initial.play(0)!.play(0)!;
    expect(after.play(1), isNull);
    expect(after.play(2)!.won, isTrue);
    expect(scheduleBoards[1].play(0)!.play(0)!.play(2), isNull);
  });

  test('decision branches can ignore unused traits', () {
    final tree = decisionBoards.first.rules;
    expect(tree.destination(1), 0);
    expect(tree.destination(7), 0);
    expect(tree.destination(2), 1);
    expect(tree.destination(4), 2);
  });

  test('both bouquet recipes work when the stock allows them', () {
    final first = bouquetBoards.first;
    expect(first.play(2), isNull);
    expect(first.play(0)!.play(2), isNull);
    expect(first.play(0)!.play(0)!.play(2)!.play(2)!.won, isTrue);
    expect(first.play(1)!.play(2)!.play(2)!.play(2)!.won, isTrue);
  });

  test('bead order is strict and the second bank scores the sum', () {
    final ascending = subsequenceBoards.first.play(1)!;
    expect(ascending.play(1), isNull);
    expect(ascending.play(0), isNotNull);
    final descending = subsequenceBoards[3].play(0)!.play(1)!.play(1)!;
    expect(descending.score, 14);
    expect(descending.selected, [9, 5]);
    expect(descending.play(1)!.play(0)!.won, isTrue);
  });

  for (final enabled in [true, false]) {
    testWidgets('sorting moves use the platform haptics switch: $enabled', (
      tester,
    ) async {
      final events = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          events.add(call.arguments as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final originalEffects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = originalEffects);
      SharedPreferences.setMockInitialValues({hapticKey: '$enabled'});
      await L.load('ru');
      GamePreset.set(const {'auto': '1'});
      addTearDown(GamePreset.clear);
      final state = await SharedState.open();

      await tester.pumpWidget(
        MaterialApp(home: workshopScreen(state, WorkshopMode.neighbors)),
      );
      await tester.pumpAndSettle();
      events.clear();
      for (final action in [0, ...neighborBoards.first.solve()!]) {
        await tester.tap(find.byKey(ValueKey('workshop-action-$action')));
        await tester.pumpAndSettle();
      }
      expect(
        events,
        enabled
            ? [
                'HapticFeedbackType.heavyImpact',
                'HapticFeedbackType.selectionClick',
                'HapticFeedbackType.selectionClick',
                'HapticFeedbackType.selectionClick',
                'HapticFeedbackType.mediumImpact',
              ]
            : isEmpty,
      );
    });
  }

  for (final mode in WorkshopMode.values) {
    testWidgets('${mode.id}: play, undo, reopen and complete once', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(312, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // A one-move tutorial cannot contain both a partial draft and a win.
      final level = mode.levels.indexWhere((board) => (board.solve()?.length ?? 0) > 1) + 1;
      expect(level, greaterThan(0), reason: mode.id);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'free',
        'psygames_${mode.id}_level___shared__': '$level',
        'psygames_${mode.id}_best___shared__': '$level',
      });
      await L.load('ru');
      GamePreset.set(const {});

      final state = await SharedState.open();
      final originalEffects = LevelResult.effects;
      final outcomes = <bool>[];
      LevelResult.effects = false;
      LevelLadder.onOutcome = (passed, _) => outcomes.add(passed);
      addTearDown(() {
        LevelResult.effects = originalEffects;
        LevelLadder.onOutcome = null;
      });

      Future<void> open() async {
        await tester.pumpWidget(MaterialApp(home: workshopScreen(state, mode)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sorting-ranked-start')));
        await tester.pumpAndSettle();
      }

      Future<void> act(int move) async {
        final choice = find.byKey(ValueKey('workshop-action-$move'));
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice.hitTestable());
        await tester.pumpAndSettle();
      }

      final solution = mode.levels[level - 1].solve()!;
      await open();
      final undo = find.byKey(const Key('sorting-order-undo'));
      final footer = tester.getCenter(undo);
      await act(solution.first);
      expect(tester.getCenter(undo), footer);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      await act(solution.first);
      expect(outcomes, isEmpty);

      await tester.pumpWidget(const SizedBox());
      await open();
      for (final action in solution.skip(1)) {
        await act(action);
      }
      expect(outcomes, [true]);
      expect(state.get('psygames_${mode.id}_best___shared__'), '${level + 1}');
      expect(tester.takeException(), isNull);
    });
  }
}

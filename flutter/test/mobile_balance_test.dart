import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mobile_balance/model.dart';
import 'package:psygames_flutter/games/mobile_balance/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/victory_probe.dart';

void main() {
  const answers = [
    [20, 8, 12, 2, 6, 9, 3],
    [26, 18, 8, 6, 12, 2, 4, 3, 9],
    [20, 12, 8, 7, 5, 2, 6],
    [26, 18, 8, 4, 14, 5, 3],
    [39, 15, 24, 7, 8, 14, 10],
    [32, 20, 12, 6, 14, 4, 8],
    [34, 18, 16, 8, 10, 2, 14],
    [36, 12, 24, 4, 8, 9, 15],
    [48, 30, 18, 20, 10, 5, 15, 4, 6],
    [45, 30, 15, 18, 12, 16, 2, 9, 3],
    [56, 49, 7, 21, 28, 15, 6, 18, 10],
    [42, 36, 6, 24, 12, 9, 15, 4, 8],
    [54, 45, 9, 27, 18, 12, 15, 16, 2],
    [56, 42, 14, 27, 15, 9, 18, 3, 12],
  ];

  test('each mobile accepts the known solution and conserves weights', () {
    for (final (i, board) in MobileBalance.levels().indexed) {
      for (final (node, weight) in answers[i].indexed) {
        if (!board.given.containsKey(node)) {
          expect(board.setWeight(node, weight), isTrue);
        }
      }
      expect(board.solved, isTrue);
      expect(board.setWeight(0, null), isFalse);
      expect(board.setWeight(1, answers[i].last), isFalse);
      expect(board.setWeight(1, null), isTrue);
      expect(board.solved, isFalse);
    }
  });

  test('a correct total with incorrect torque is rejected', () {
    final board = MobileBalance.levels().first;
    expect(board.setWeight(1, 12), isTrue);
    expect(board.setWeight(2, 8), isTrue);
    expect(board.leverCorrect(0), isFalse);
  });

  test('an exhaustive search finds one solution on each mobile', () {
    for (final (index, board) in MobileBalance.levels().indexed) {
      final assignment = Map<int, int>.of(board.given);
      final solutions = <List<int>>[];
      void search(int slot) {
        for (final MapEntry(key: node, value: lever) in board.levers.entries) {
          final total = assignment[node];
          final left = assignment[lever.left];
          final right = assignment[lever.right];
          if (total != null &&
              left != null &&
              right != null &&
              (total != left + right ||
                  left * lever.leftArm != right * lever.rightArm)) {
            return;
          }
        }
        if (slot == board.weights.length) {
          solutions.add(List.generate(slot, (i) => assignment[i]!));
          return;
        }
        if (board.given.containsKey(slot)) {
          search(slot + 1);
        } else {
          for (final weight in board.weights) {
            if (assignment.containsValue(weight)) continue;
            assignment[slot] = weight;
            search(slot + 1);
            assignment.remove(slot);
          }
        }
      }

      search(0);
      expect(solutions, [answers[index]]);
    }
  });

  Future<SharedState> open(WidgetTester tester, {bool oldCap = false}) async {
    L.useForTest('en', {'mobileBalance': 'Balance Mobile'});
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    if (oldCap) {
      final store = SharedLevelStore(state);
      await store.writeInt('mobile_balance.level', 2);
      await store.writeInt('mobile_balance.best', 2);
      await store.writeStars('mobile_balance', {1: 2, 2: 3});
    }
    await tester.pumpWidget(
      MaterialApp(home: MobileBalanceScreen(state: state)),
    );
    await tester.pumpAndSettle();
    return state;
  }

  Future<void> place(WidgetTester tester, int node, int weight) async {
    final chip = find.widgetWithText(ChoiceChip, '$weight');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();
    final target = find.byKey(ValueKey('mobile-weight-$node'));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets('normal entry restores the board and victory awards stars once', (
    tester,
  ) async {
    GamePreset.clear();
    LevelLadder.newScreen();
    final effects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = effects);
    final state = await open(tester);
    final start = find.byKey(const Key('mobile-balance-start'));
    expect(find.byKey(const Key('mobile-weight-0')), findsNothing);
    await tester.tap(start);
    await tester.pumpAndSettle();
    await place(tester, 1, 8);
    final resume = ResumeStore(state, 'mobile_balance', 1);
    expect(resume.peek()?['board'], [20, 8, null, 2, null, null, null]);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(home: MobileBalanceScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    final restored = find.byKey(const Key('mobile-weight-1'));
    expect(
      find.descendant(of: restored, matching: find.text('8')),
      findsOneWidget,
    );
    for (final node in [2, 4, 5, 6]) {
      await place(tester, node, answers.first[node]);
      expect(
        find.descendant(
          of: find.byKey(ValueKey('mobile-weight-$node')),
          matching: find.text('${answers.first[node]}'),
        ),
        findsOneWidget,
        reason: 'weight at $node',
      );
    }
    for (var i = 0; i < 6 && find.byType(LevelResult).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(resume.peek(), isNull);
    expect(await SharedLevelStore(state).readInt('mobile_balance.best'), 2);
    expect(await SharedLevelStore(state).readStars('mobile_balance'), {1: 3});
    expect(find.byType(LevelResult), findsOneWidget);
  });

  testWidgets(
    'trail opens board two and returns one guest win without personal credit',
    (tester) async {
      GamePreset.set(const {'auto': '1', 'ladderGame': 'counting', 'lvl': '2'});
      addTearDown(() {
        GamePreset.set(const {});
        LevelLadder.onOutcome = null;
      });
      final state = await open(tester);
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
      final boardRoot = find.byKey(const Key('mobile-weight-0'));
      expect(
        find.descendant(of: boardRoot, matching: find.text('26')),
        findsOneWidget,
      );
      for (final node in [1, 3, 4, 5, 6, 7, 8]) {
        await place(tester, node, answers[1][node]);
      }
      await tester.pump();
      expect(outcomes, [true]);
      expect(
        await SharedLevelStore(state).readInt('mobile_balance.best'),
        isNull,
      );
      expect(ResumeStore(state, 'mobile_balance', 1).peek(), isNull);
    },
  );

  testWidgets('old final board still opens and leads to the first new board', (
    tester,
  ) async {
    GamePreset.clear();
    LevelLadder.newScreen();
    final effects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = effects);
    final state = await open(tester, oldCap: true);
    final store = SharedLevelStore(state);
    await tester.tap(find.byKey(const Key('mobile-balance-start')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('mobile-weight-0')),
        matching: find.text('26'),
      ),
      findsOneWidget,
    );
    for (final node in [1, 3, 4, 5, 6, 7, 8]) {
      await place(tester, node, answers[1][node]);
    }
    await finishVictoryCelebration(tester);
    expect(await store.readStars('mobile_balance'), {1: 2, 2: 3});
    expect(await store.readInt('mobile_balance.level'), 3);
    await tester.tap(find.byKey(const Key('level-result-next')));
    // Карта уровней проигрывает переход сама; «назад» на ней значило бы остаться на месте.
    final next = find.descendant(
      of: find.byKey(const Key('mobile-weight-0')),
      matching: find.text('20'),
    );
    for (var i = 0; i < 160 && next.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('mobile-weight-0')),
        matching: find.text('20'),
      ),
      findsOneWidget,
    );
    await place(tester, 1, answers[2][1]);
    expect(await store.readStars('mobile_balance'), {1: 2, 2: 3});
  });
}

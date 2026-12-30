import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/long_division/deals.dart';
import 'package:psygames_flutter/games/long_division/model.dart';
import 'package:psygames_flutter/games/long_division/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const longDivisionSolutions = <Map<String, int>>[
  {'A': 2, 'B': 0, 'C': 8, 'E': 1, 'F': 4, 'H': 3, 'J': 6},
  {
    'A': 3,
    'B': 6,
    'C': 4,
    'D': 2,
    'E': 0,
    'F': 1,
    'G': 9,
    'H': 5,
    'I': 7,
    'J': 8,
  },
  {'B': 7, 'C': 9, 'D': 1, 'E': 2, 'F': 3, 'H': 4, 'I': 6, 'J': 8},
  {'A': 9, 'B': 4, 'C': 0, 'D': 1, 'E': 7, 'F': 2, 'G': 3, 'H': 6},
  {'A': 4, 'B': 1, 'C': 6, 'D': 0, 'E': 9, 'F': 2, 'H': 5, 'I': 8, 'J': 7},
  {'A': 9, 'C': 1, 'E': 7, 'F': 6, 'H': 2, 'I': 4, 'J': 3},
  {'A': 0, 'B': 2, 'C': 6, 'D': 1, 'E': 3, 'F': 4, 'G': 8, 'H': 7, 'J': 9},
  {'B': 9, 'D': 5, 'E': 1, 'G': 2, 'H': 8, 'I': 3, 'J': 0},
  {'A': 9, 'B': 5, 'C': 2, 'D': 3, 'F': 6, 'G': 4, 'H': 1, 'I': 8, 'J': 0},
  {'A': 2, 'C': 8, 'D': 3, 'F': 4, 'G': 1, 'H': 0, 'I': 6, 'J': 9},
];

void main() {
  test(
    'every authored tableau validates all steps and a one-to-one mapping',
    () {
      expect(longDivisionCourse, hasLength(10));
      for (final (i, deal) in longDivisionCourse.indexed) {
        final answer = longDivisionSolutions[i];
        expect(deal.solved(answer), isTrue, reason: 'level ${i + 1}');
        final swapped = Map<String, int>.of(answer);
        final a = deal.dividend[0];
        final b = answer.keys.firstWhere((k) => k != a && answer[k] != 0);
        swapped[a] = answer[b]!;
        swapped[b] = answer[a]!;
        expect(deal.solved(swapped), isFalse);
        expect(deal.solved({...answer, b: answer[a]!}), isFalse);
        expect(deal.solved({...answer}..remove(a)), isFalse);
      }
    },
  );

  test(
    'the correct quotient and remainder cannot hide a wrong printed row',
    () {
      final deal = longDivisionCourse.first;
      final replaced = LongDivisionDeal(
        dividend: deal.dividend,
        divisor: deal.divisor,
        quotient: deal.quotient,
        steps: [
          LongDivisionStep(
            deal.steps.first.endColumn,
            deal.steps.first.partial,
            deal.steps.first.partial,
          ),
          ...deal.steps.skip(1),
        ],
        remainder: deal.remainder,
      );
      expect(replaced.solved(longDivisionSolutions.first), isFalse);
    },
  );

  testWidgets('exact trail level awards once without replacing personal data', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(GamePreset.clear);
    addTearDown(() => LevelLadder.onOutcome = null);
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final resume = ResumeStore(state, longDivisionGameId, 1);
    await store.writeStars(longDivisionGameId, {1: 2});
    await resume.save({
      'level': 1,
      'letters': {'F': 4},
    });
    final draft = resume.peek();
    final outcomes = <bool>[];
    LevelLadder.onOutcome = (won, lesson) => outcomes.add(won && !lesson);
    GamePreset.set({'lvl': '10', 'ladderGame': 'counting'});
    await t.pumpWidget(
      MaterialApp(home: HybridApp.native[longDivisionRoute]!(state)),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-start')), findsNothing);
    for (final letter in longDivisionCourse.last.letters) {
      final digit = longDivisionSolutions.last[letter];
      final button = find
          .byKey(ValueKey('long-division-key-digit-$digit'))
          .hitTestable();
      expect(button, findsOneWidget);
      await t.tap(button);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(outcomes, [true]);
    expect(await store.readStars(longDivisionGameId), {1: 2});
    expect(resume.peek(), draft);
  });
}

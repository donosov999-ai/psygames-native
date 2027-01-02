import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/attention_haptic_probe.dart';

void main() {
  for (final game in ConflictGame.values) {
    for (final haptics in [true, false]) {
      testWidgets(
        '$game restores progress and awards one win (haptics: $haptics)',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          SharedPreferences.setMockInitialValues({});
          GamePreset.clear();
          LevelLadder.newScreen();
          final state = await SharedState.open();
          await state.set(hapticKey, '$haptics');
          final pulses = recordAttentionHaptics();
          List<String> enabled(String pulse) => haptics ? [pulse] : [];
          addTearDown(() {
            tester.view.reset();
            LevelLadder.newScreen();
            GamePreset.clear();
          });

          Future<void> open() async {
            LevelLadder.newScreen();
            await tester.pumpWidget(
              MaterialApp(
                home: ConflictNewScreen(state: state, game: game, seed: 0),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('conflict-start')));
            await tester.pumpAndSettle();
          }

          await open();
          expect(find.text('1/8'), findsOneWidget);
          if (game == ConflictGame.opposite) {
            final left = find.byKey(const Key('conflict-answer-left'));
            final right = find.byKey(const Key('conflict-answer-right'));
            expect(tester.getCenter(left).dy, tester.getCenter(right).dy);
            expect(
              tester.getCenter(left).dx,
              lessThan(tester.getCenter(right).dx),
            );
            expect(find.byKey(const Key('conflict-answer-up')), findsNothing);
            expect(find.byKey(const Key('conflict-answer-down')), findsNothing);
            expect(
              find.byKey(const Key('conflict-empty-direction')),
              findsNWidgets(2),
            );
          }
          final first = conflictTrial(game, 1, 1);
          final wrong = first.options.firstWhere(
            (answer) => answer != first.correct,
          );
          pulses.clear();
          await tester.tap(find.byKey(ValueKey('conflict-answer-$wrong')));
          await tester.pump();
          expect(pulses, enabled('HapticFeedbackType.heavyImpact'));
          expect(find.byKey(const Key('answer-mark-bad')), findsOneWidget);
          expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 650));
          expect(find.text('1/8'), findsOneWidget);
          pulses.clear();
          await tester.tap(
            find.byKey(ValueKey('conflict-answer-${first.correct}')),
          );
          await tester.pumpAndSettle();
          expect(find.text('2/8'), findsOneWidget);
          expect(pulses, enabled('HapticFeedbackType.selectionClick'));

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
          await open();
          expect(find.text('2/8'), findsOneWidget);
          for (var index = 2; index <= 8; index++) {
            final answer = conflictTrial(game, 1, index).correct;
            pulses.clear();
            await tester.tap(find.byKey(ValueKey('conflict-answer-$answer')));
            await tester.pump();
            expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
            if (index == 8) expect(pulses, isEmpty);
            await tester.pump(const Duration(milliseconds: 650));
            if (index < 8) {
              expect(pulses, enabled('HapticFeedbackType.selectionClick'));
            }
          }
          await tester.pump(const Duration(seconds: 1));
          final store = SharedLevelStore(state);
          expect(await store.readStars('conflict_${game.name}'), {1: 3});
          expect(pulses, enabled('HapticFeedbackType.mediumImpact'));
        },
      );
    }
  }
  testWidgets('five digits fit on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(312, 680);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    GamePreset.clear();
    LevelLadder.newScreen();
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await store.writeInt('conflict_oddDigit.level', 4);
    await store.writeInt('conflict_oddDigit.best', 4);
    addTearDown(() {
      tester.view.reset();
      LevelLadder.newScreen();
      GamePreset.clear();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ConflictNewScreen(
          state: state,
          game: ConflictGame.oddDigit,
          seed: 0,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('conflict-start')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('conflict-answer-1')), findsOneWidget);
  });
}

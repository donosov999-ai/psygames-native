import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/matchstick_math/model.dart';
import 'package:psygames_flutter/games/matchstick_math/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> typeRoman(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    final key = find.byKey(Key('digit$digit'));
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
  }
}

void main() {
  test(
    'each match equation has exactly one target within three relocations',
    () {
      for (final init in MatchEquation.deals) {
        final start = init.map((n) => digitSegments[n]).toList();
        final answers = <List<int>>[];
        for (var a = 0; a < 10; a++) {
          for (var b = 0; a + b < 10; b++) {
            final target = [a, b, a + b].map((n) => digitSegments[n]).toList();
            final take = <MatchSlot>[];
            final add = <MatchSlot>[];
            for (var digit = 0; digit < start.length; digit++) {
              for (var segment = 0; segment < 7; segment++) {
                final mask = 1 << segment;
                if (start[digit] & mask != 0 && target[digit] & mask == 0) {
                  take.add((digit: digit, segment: segment));
                }
                if (start[digit] & mask == 0 && target[digit] & mask != 0) {
                  add.add((digit: digit, segment: segment));
                }
              }
            }
            if (take.length != add.length || take.length > 3) continue;
            expect(take.length, 3);
            final equation = MatchEquation(init);
            for (var i = 0; i < take.length; i++) {
              expect(equation.move(take[i], add[i]), isTrue);
              expect(equation.solved, i == take.length - 1);
            }
            equation.reset();
            expect(equation.solved, isFalse);
            answers.add([a, b, a + b]);
          }
        }
        expect(answers, hasLength(1));
      }
    },
  );

  test(
    'the drawn signs give the unique four-digit solution without extra clues',
    () {
      expect(romanMatchStrokes.values.map((strokes) => strokes.length), [
        2,
        4,
        4,
        3,
        4,
        5,
        8,
      ]);
      expect(List.generate(10, (digit) => arabicMatchStrokes(digit).length), [
        6,
        2,
        5,
        5,
        4,
        5,
        6,
        3,
        7,
        6,
      ]);
      expect(romanNumber(2003), 'MMIII');
      expect(Iterable<int>.generate(4000).where(solvesTwentyTwo), [2003]);
      expect(solvesTwentyTwo(2390), isFalse);
      expect(solvesTwentyTwo(4003), isFalse);
    },
  );

  testWidgets('the new game switches to 22 matches and accepts an answer', (
    tester,
  ) async {
    GamePreset.clear();
    LevelLadder.newScreen();
    final effects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = effects);
    SharedPreferences.setMockInitialValues({});
    L.useForTest('en', {
      'matchstickMath': 'Matchstick math',
      'matchstickRomanTitle': '22 matches',
    });
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: MatchstickMathScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('22 matches'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('matchstick-start')));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    await typeRoman(tester, '2390');
    await tester.pumpAndSettle();
    expect(find.text('Both forms need 22 matches'), findsNothing);
    expect(
      ResumeStore(state, 'matchstick_math_roman', 1).peek()?['board'],
      '2390',
    );
    final erase = find.byKey(const Key('erase'));
    await tester.ensureVisible(erase);
    for (var i = 0; i < 4; i++) {
      await tester.tap(erase);
      await tester.pump();
    }
    await typeRoman(tester, '2003');
    for (var i = 0; i < 6 && find.byType(LevelResult).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LevelResult), findsOneWidget);
    final store = SharedLevelStore(state);
    expect(await store.readStars('matchstick_math_roman'), {1: 3});
    expect(await store.readStars('matchstick_math'), isEmpty);
    expect(ResumeStore(state, 'matchstick_math_roman', 1).peek(), isNull);
  });

  testWidgets('the roman mode opens its German lesson on a separate example', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await L.load('de');
    GamePreset.set(const {'auto': '1', 'mode': 'roman'});
    addTearDown(GamePreset.clear);
    await tester.pumpWidget(
      MaterialApp(home: MatchstickMathScreen(state: state, roman: true)),
    );
    await tester.pumpAndSettle();
    final cap = find.byKey(const Key('game-help-menu')).hitTestable();
    if (cap.evaluate().isNotEmpty) {
      await tester.tap(cap.first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('game-lesson')).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.byType(LessonPlayerScreen), findsOneWidget);
    expect(find.textContaining('vierstellige Zahl'), findsOneWidget);
    expect(find.text('XII · 8'), findsOneWidget);
    expect(find.text('12 · 7'), findsOneWidget);
    expect(
      await SharedLevelStore(state).readStars('matchstick_math_roman'),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the roman route plays inside a trail without personal credit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    GamePreset.set(const {
      'mode': 'roman',
      'auto': '1',
      'lvl': '1',
      'ladderGame': 'counting',
    });
    addTearDown(() {
      GamePreset.set(const {});
      LevelLadder.onOutcome = null;
    });
    final route = HybridApp.routeOf('$matchstickRomanRoute&auto=1&lvl=1');
    expect(route, matchstickRomanRoute);
    await tester.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('matchstick-start')), findsNothing);
    final outcomes = <bool>[];
    LevelLadder.onOutcome = (won, tutorial) => outcomes.add(won && !tutorial);
    await typeRoman(tester, '2003');
    await tester.pump();
    expect(outcomes, [true]);
    expect(
      await SharedLevelStore(state).readStars('matchstick_math_roman'),
      isEmpty,
    );
    expect(ResumeStore(state, 'matchstick_math_roman', 1).peek(), isNull);
  });
}

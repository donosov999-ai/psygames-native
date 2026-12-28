import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/number_triplets/screen.dart';
import 'package:psygames_flutter/games/spatial_prime_snakes/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 70 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
}

void main() {
  testWidgets(
    'Triplets: shared level map, unfinished board, one victory and auto-next',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(390, 844);
      SharedPreferences.setMockInitialValues({});
      GamePreset.clear();
      LevelLadder.newScreen();
      final state = await SharedState.open();
      final store = SharedLevelStore(state);
      final effects = LevelResult.effects;
      final auto = LevelResult.autoAdvance;
      final sink = SessionReport.sink;
      var reports = 0;
      LevelResult.effects = LevelResult.autoAdvance = true;
      SessionReport.sink = (_) async {
        reports++;
      };
      addTearDown(() {
        tester.view.reset();
        SessionReport.sink = sink;
        LevelResult.effects = effects;
        LevelResult.autoAdvance = auto;
        LevelLadder.newScreen();
        GamePreset.clear();
      });

      Future<void> touch(Key key) async {
        await tester.tap(find.byKey(key));
        await tester.pump(const Duration(milliseconds: 50));
      }

      Future<void> open() async {
        LevelLadder.newScreen();
        await tester.pumpWidget(
          MaterialApp(home: NumberTripletsScreen(state: state)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
        expect(find.byType(ChoiceChip), findsNothing);
        expect(find.byKey(const Key('triplets-cell-0')), findsNothing);
        await touch(const Key('triplets-start'));
        await tester.pumpAndSettle();
      }

      await open();
      await touch(const Key('triplets-cell-0'));
      await touch(const Key('triplets-cell-2'));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await open();
      expect(
        find.descendant(
          of: find.byKey(const Key('triplets-cell-0')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      for (final cell in [17, 19, 20, 10]) {
        await touch(ValueKey('triplets-cell-$cell'));
      }
      expect(await store.readStars(numberTripletsLevelKey), {1: 3});
      expect(await store.readInt('$numberTripletsLevelKey.level'), 2);
      expect(reports, 1);
      expect(find.byType(LevelResult), findsOneWidget);
      expect(find.byKey(const Key('warmup-skip-step')), findsNothing);
      await _waitFor(
        tester,
        find.byKey(const Key('triplets-cell-48')).hitTestable(),
      );
      expect(find.byType(LevelResult), findsNothing);
      expect(find.byKey(const Key('triplets-cell-48')), findsOneWidget);
      expect(reports, 1);
    },
  );

  testWidgets('Triplets: a trail guest starts at level 2 and reports once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    LevelLadder.newScreen();
    GamePreset.set({
      'ladderGame': 'counting_hub_trail',
      'ladderLevel': '3',
      'ladderRun': 'diogen-triplets-test',
      'lvl': '2',
    });
    final outcomes = <bool>[];
    final oldOutcome = LevelLadder.onOutcome;
    LevelLadder.onOutcome = (passed, lesson) => outcomes.add(passed && !lesson);
    addTearDown(() {
      LevelLadder.onOutcome = oldOutcome;
      LevelLadder.newScreen();
      GamePreset.clear();
    });
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    await tester.pumpWidget(
      MaterialApp(home: NumberTripletsScreen(state: state)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('triplets-start')), findsNothing);
    expect(find.byKey(const Key('triplets-cell-48')), findsOneWidget);
    for (final cell in [33, 47, 16, 14, 31, 45, 5, 19, 28, 42]) {
      await tester.tap(find.byKey(ValueKey('triplets-cell-$cell')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(outcomes, [true]);
    expect(LevelLadder.current?.lastGuestWin?.level, 2);
    expect(await store.readStars(numberTripletsLevelKey), isEmpty);
    expect(await store.readInt('$numberTripletsLevelKey.level'), isNull);
  });

  testWidgets(
    'Prime Snakes: incomplete edits stay neutral, a full board is judged automatically',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      GamePreset.clear();
      LevelLadder.newScreen();
      final state = await SharedState.open();
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments.toString());
          }
          return null;
        },
      );
      final reports = <Map<String, Object?>>[];
      final observer = SessionReport.observer;
      final sink = SessionReport.sink;
      final effects = LevelResult.effects;
      LevelResult.effects = true;
      SessionReport.observer = reports.add;
      SessionReport.sink = (_) async {};
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        LevelResult.effects = effects;
        SessionReport.observer = observer;
        SessionReport.sink = sink;
        LevelLadder.newScreen();
        GamePreset.clear();
      });

      final store = SharedLevelStore(state);
      await tester.pumpWidget(
        MaterialApp(home: PrimeSnakesScreen(state: state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();

      Future<void> touch(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Finder cell(int index) =>
          find.byKey(ValueKey('spatial-prime-snake-$index'));
      final error = find.text(L.t('spatialPuzzleIncorrect'));
      final board = find.byKey(const Key('prime-snakes-board'));
      final field = find.byKey(const Key('game-field'));
      expect(find.text(L.t('check')), findsNothing);
      expect(
        tester.getCenter(board).dy,
        closeTo(tester.getCenter(field).dy, .5),
      );

      await touch(cell(0));
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      expect(error.hitTestable(), findsNothing);
      for (var i = 1; i < 10; i++) {
        await touch(cell(i));
      }
      expect(haptics.last, 'HapticFeedbackType.heavyImpact');
      expect(error.hitTestable(), findsOneWidget);
      expect(
        tester.getCenter(board).dy,
        closeTo(tester.getCenter(field).dy, .5),
      );
      expect(reports, isEmpty);
      expect(await store.readStars(primeSnakesKey), isEmpty);

      await state.set(hapticKey, 'false');
      haptics.clear();
      const solution = [5, 5, 5, 5, 3, 5, 2, 2, 3, 3];
      for (final prime in solution.toSet().where((prime) => prime != 2)) {
        await touch(find.widgetWithText(ChoiceChip, '$prime'));
        for (final (index, number) in solution.indexed) {
          if (number == prime && index != 9) await touch(cell(index));
        }
      }
      expect(reports, isEmpty);
      expect(await store.readStars(primeSnakesKey), isEmpty);
      // The last edit is the only action needed; a second tap cannot record a second win.
      await tester.tap(cell(9));
      await tester.tap(cell(9), warnIfMissed: false);
      await tester.pump();
      final next = find.byKey(const Key('level-result-next'));
      await _waitFor(tester, next.hitTestable());
      expect(reports.map((r) => r['game_type']), [primeSnakesKey]);
      expect(await store.readStars(primeSnakesKey), {1: 3});
      expect(await store.readInt('$primeSnakesKey.level'), 2);
      expect(find.byType(LevelResult), findsOneWidget);
      await tester.tap(next);
      await tester.pump();
      await _waitFor(tester, cell(0).hitTestable());
      expect(find.byType(LevelResult), findsNothing);
      expect(
        find.descendant(of: cell(0), matching: find.text('5')),
        findsNothing,
      );
      expect(find.text(L.t('check')), findsNothing);
      expect(error.hitTestable(), findsNothing);
      expect(haptics, isEmpty);
    },
  );
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/championship_count/archive_exercises.dart';
import 'package:psygames_flutter/games/championship_count/model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/games/championship_count/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('en'));

  test('the original banks have distinct exercises and exact answers', () {
    for (final mode in ChampionshipCountMode.values.where(
      (mode) => mode.exercise == null,
    )) {
      final prompts = [
        for (var level = 1; level <= championshipCountLevels; level++)
          championshipPrompt(mode, level),
      ];
      if (mode != ChampionshipCountMode.flash) {
        expect(prompts.toSet().length, championshipCountLevels);
      }
      expect(mode.route, startsWith('/games/'));
    }
    expect(flashRounds.map((r) => r.length), [
      3,
      3,
      3,
      3,
      4,
      4,
      4,
      4,
      5,
      5,
      5,
      5,
    ]);
    expect(championshipDate(9), DateTime.utc(2028, 2, 29));
    expect(championshipDate(11).weekday, DateTime.thursday);
    expect(championshipDate(12).weekday, DateTime.monday);
    for (var level = 1; level <= championshipCountLevels; level++) {
      final root = int.parse(
        championshipPrompt(ChampionshipCountMode.roots, level).substring(1),
      );
      expect(
        championshipAnswer(ChampionshipCountMode.roots, level),
        (100 * math.sqrt(root)).round(),
      );
    }
    expect(parseChampionshipAnswer(ChampionshipCountMode.roots, '1.4'), isNull);
    expect(parseChampionshipAnswer(ChampionshipCountMode.roots, '1.41'), 141);
    expect(championshipAnswer(ChampionshipCountMode.signed, 1), -4);
    expect(matchesDigitFilter(22, 4), isFalse);
    expect(matchesDigitFilter(13, 4), isTrue);
  });

  test(
    'roots and digit filters append 12 rounds after the original levels',
    () {
      const roots = ChampionshipCountMode.roots;
      const filters = ChampionshipCountMode.digits;
      expect((roots.levelCount, filters.levelCount), (24, 24));
      const expectedCounts = [1, 4, 2, 2, 2, 3, 6, 6, 5, 4, 16, 3];
      for (var level = 13; level <= 24; level++) {
        final radicand = int.parse(
          championshipPrompt(roots, level).split('√').last,
        );
        final independent = (1000 / math.sqrt(radicand)).toStringAsFixed(2);
        expect(
          championshipAnswer(roots, level),
          int.parse(independent.replaceAll('.', '')),
        );
        expect(championshipAnswer(filters, level), expectedCounts[level - 13]);
      }
      expect(matchesDigitPairFilter(1033, 7), isTrue);
      expect(matchesDigitPairFilter(1122, 6), isFalse);
      expect(matchesDigitPairFilter(1333, 10), isFalse);
    },
  );

  test(
    'archive exercises have exact answers and unique prompts or choices',
    () {
      Iterable<int> digits(String text) =>
          RegExp(r'\d+').allMatches(text).map((m) => int.parse(m[0]!));
      num expression(String text) {
        final values = digits(text).toList();
        if (text.startsWith('√')) return math.sqrt(values.single);
        if (text.contains('/')) return values[0] / values[1];
        final base = double.parse(text.substring(0, text.length - 1));
        return math.pow(
          base,
          const {'²': 2, '³': 3, '⁴': 4}[text[text.length - 1]]!,
        );
      }

      for (final kind in ArchiveExerciseKind.values) {
        final seen = <String>{};
        for (var level = 1; level <= archiveExerciseLevels; level++) {
          final item = archiveExercise(kind, level);
          final (prompt: prompt, answer: answer, choices: choices) = item;
          final n = digits(prompt).toList();
          expect(seen.add('$prompt|${choices.join('|')}'), isTrue);
          switch (kind) {
            case ArchiveExerciseKind.fractions:
              final (left, right) = (n[0] / n[1], n[2] / n[3]);
              expect(left, isNot(right));
              expect(choices[answer], left < right ? '<' : '>');
            case ArchiveExerciseKind.largest:
              final values = choices.map(expression).toList();
              expect(values[answer], values.reduce(math.max));
              expect(values.where((v) => v == values[answer]), hasLength(1));
            case ArchiveExerciseKind.denominator:
              final target = math.sqrt(n[0]);
              double error(int d) => (n[1] / d - target).abs();
              for (var d = 1; d <= n[1]; d++) {
                if (d != answer) expect(error(answer), lessThan(error(d)));
              }
            case ArchiveExerciseKind.numerator:
              expect(
                n[0] / n[1] + n[2] / n[3] + n[4] / n[5],
                closeTo(answer / n[6], 1e-12),
              );
            case ArchiveExerciseKind.factorRoot:
              expect(n.reduce((a, b) => a * b), answer * answer);
            case ArchiveExerciseKind.remainder:
              expect(n[0], n[0] ~/ n[1] * n[1] + answer);
              expect(answer, inInclusiveRange(0, n[1] - 1));
            case ArchiveExerciseKind.verify:
              expect(
                choices.indexed
                    .where((option) {
                      final parts = digits(option.$2).toList();
                      return parts[0] * parts[1] != parts[2];
                    })
                    .map((option) => option.$1),
                [answer],
              );
          }
        }
      }
    },
  );

  Future<SharedState> open(
    WidgetTester tester,
    ChampionshipCountMode mode,
  ) async {
    GamePreset.clear();
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() {
      LevelResult.effects = effects;
      LevelLadder.newScreen();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(312, 680);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ChampionshipCountScreen(state: state, mode: mode),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')).hitTestable());
    await tester.pump();
    return state;
  }

  Future<void> tap(WidgetTester tester, String name) async {
    final button = find.byKey(Key(name));
    await tester.ensureVisible(button);
    await tester.tap(button.hitTestable());
    await tester.pump();
  }

  testWidgets(
    'flash reveals one addend at a time and scores on the last correct digit',
    (tester) async {
      final state = await open(tester, ChampionshipCountMode.flash);
      final store = SharedLevelStore(state);
      final stimulus = find.byKey(const Key('champ-flash-stimulus'));
      final done = find.byKey(const Key('champ-done'));
      await tap(tester, 'champ-show');
      expect(tester.widget<Text>(stimulus).data, '3');
      expect(tester.widget<FilledButton>(done).onPressed, isNull);
      for (final text in ['7', '2', L.t('champEnterSum')]) {
        await tester.pump(const Duration(milliseconds: 950));
        expect(tester.widget<Text>(stimulus).data, text);
      }
      await tap(tester, 'champ-digit-1');
      expect(await store.readStars('flash_sum'), isEmpty);
      expect(find.text(L.t('diogenTryAgain')), findsNothing);
      await tap(tester, 'champ-digit-2');
      await tester.pumpAndSettle();
      expect(await store.readStars('flash_sum'), {1: 3});
      expect(await store.readInt('flash_sum.level'), 2);
      expect(await store.readStars('math_sprint'), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a root only checks once there are two decimal digits', (
    tester,
  ) async {
    final state = await open(tester, ChampionshipCountMode.roots);
    final store = SharedLevelStore(state);
    for (final key in ['champ-digit-1', 'champ-point', 'champ-digit-4']) {
      await tap(tester, key);
    }
    expect(await store.readStars('decimal_roots'), isEmpty);
    expect(find.text(L.t('diogenTryAgain')), findsNothing);
    await tap(tester, 'champ-digit-0');
    expect(find.text(L.t('diogenTryAgain')), findsOneWidget);
    expect(await store.readStars('decimal_roots'), isEmpty);
    await tap(tester, 'champ-erase');
    await tap(tester, 'champ-digit-1');
    await tester.pumpAndSettle();
    expect(await store.readStars('decimal_roots'), {1: 2});
    expect(tester.takeException(), isNull);
  });

  for (final enabled in [true, false]) {
    testWidgets('signed keypad honours the haptics setting: $enabled', (
      tester,
    ) async {
      final state = await open(tester, ChampionshipCountMode.signed);
      await state.set(hapticKey, '$enabled');
      final vibrations = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          vibrations.add(call.arguments as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tap(tester, 'champ-sign');
      await tap(tester, 'champ-digit-4');
      await tester.pumpAndSettle();
      expect(await SharedLevelStore(state).readStars('signed_expressions'), {
        1: 3,
      });
      expect(
        vibrations,
        enabled
            ? [
                'HapticFeedbackType.selectionClick',
                'HapticFeedbackType.mediumImpact',
              ]
            : isEmpty,
      );
    });
  }

  testWidgets('calendar handles a wrong day and then awards its own ladder', (
    tester,
  ) async {
    final state = await open(tester, ChampionshipCountMode.weekday);
    final store = SharedLevelStore(state);
    await tap(tester, 'champ-day-5');
    expect(find.text(L.t('diogenTryAgain')), findsOneWidget);
    expect(await store.readStars('calendar_weekday'), isEmpty);
    await tap(tester, 'champ-day-6');
    await tester.pumpAndSettle();
    expect(await store.readStars('calendar_weekday'), {1: 2});
    expect(tester.takeException(), isNull);
  });
  for (final (mode, keys) in [
    (
      ChampionshipCountMode.roots,
      ['champ-digit-1', 'champ-point', 'champ-digit-4', 'champ-digit-1'],
    ),
    (ChampionshipCountMode.signed, ['champ-sign', 'champ-digit-4']),
    (ChampionshipCountMode.digits, ['champ-digit-1']),
  ]) {
    testWidgets('${mode.name}: its own answer controls and win store', (
      tester,
    ) async {
      final state = await open(tester, mode);
      final store = SharedLevelStore(state);
      final rows = {
        for (var digit = 0; digit <= 9; digit++)
          tester.getCenter(find.byKey(Key('champ-digit-$digit'))).dy,
      };
      expect(rows, hasLength(2));
      expect(find.byKey(const Key('champ-submit')), findsNothing);
      for (final key in keys.take(keys.length - 1)) {
        await tap(tester, key);
      }
      expect(await store.readStars(mode.gameId), isEmpty);
      await tap(tester, keys.last);
      await tester.pumpAndSettle();
      expect(await store.readStars(mode.gameId), {1: 3});
      expect(await store.readStars('math_sprint'), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
  for (final mode in ChampionshipCountMode.values.where(
    (mode) => mode.exercise != null,
  )) {
    testWidgets('${mode.name}: wrong input and one independent victory', (
      tester,
    ) async {
      final state = await open(tester, mode);
      final store = SharedLevelStore(state);
      final exercise = archiveExercise(mode.exercise!, 1);
      if (exercise.choices.isEmpty) {
        for (final digit in '${exercise.answer + 1}'.split('')) {
          await tap(tester, 'champ-digit-$digit');
        }
        await tap(tester, 'champ-done');
        expect(await store.readStars(mode.gameId), isEmpty);
        for (final _ in '${exercise.answer + 1}'.split('')) {
          await tap(tester, 'champ-erase');
        }
        for (final digit in '${exercise.answer}'.split('')) {
          await tap(tester, 'champ-digit-$digit');
        }
      } else {
        await tap(
          tester,
          'champ-choice-${(exercise.answer + 1) % exercise.choices.length}',
        );
        expect(await store.readStars(mode.gameId), isEmpty);
        await tap(tester, 'champ-choice-${exercise.answer}');
      }
      await tester.pumpAndSettle();
      expect(await store.readStars(mode.gameId), {1: 2});
      expect(await store.readInt('${mode.gameId}.level'), 2);
      expect(await store.readStars('math_sprint'), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}

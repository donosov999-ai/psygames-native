import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/guess/model.dart';
import 'package:psygames_flutter/games/anagrams/guess/screen.dart';
import 'package:psygames_flutter/games/anagrams/mode_switch.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «Угадай слово» на экране: партия дня до победы и до поражения, продолжение после выхода.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 12, 19, 12);
  final pack = GuessPack.fromJson(
    jsonDecode(File('assets/guess/en.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final answer = guessWordOfDay(pack.answers, guessDayIndex(day));
  final miss = pack.answers.firstWhere(
    (w) => w != answer && !w.split('').any(answer.contains),
    orElse: () => pack.answers.firstWhere((w) => w != answer),
  );

  setUp(() async {
    GamePreset.clear();
    await L.load('en');
  });
  tearDown(GamePreset.clear);

  // Свой профиль на каждую пробу: сохранение партии не должно перетекать между пробами.
  var n = 0;
  late String profile;
  Future<SharedState> fresh([
    Map<String, Object> Function(String profile)? extra,
  ]) async {
    profile = 'guess${n++}';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      ...?extra?.call(profile),
    });
    return SharedState.open();
  }

  Future<void> open(
    WidgetTester tester,
    SharedState state, {
    bool start = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GuessWordScreen(state: state, locale: 'en', now: () => day),
      ),
    );
    // Набор грузится из ассетов: первый раз — настоящим вводом-выводом, дальше — из кэша.
    for (
      var i = 0;
      i < 40 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final startButton = find.byKey(const Key('game-start'));
    if (start && startButton.evaluate().isNotEmpty) {
      await tester.tap(startButton);
      await tester.pump();
    }
  }

  Future<void> type(WidgetTester tester, String word) async {
    await tester.enterText(find.byKey(const Key('guess-system-input')), word);
    await tester.tap(find.byKey(const Key('guess-enter')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('маршрут режима заведён и режим стоит в переключателе', (
    tester,
  ) async {
    expect(
      HybridApp.native.containsKey(anagramModeRoute(AnagramMode.guess)),
      isTrue,
    );
    expect(anagramSwitchModes, contains(AnagramMode.guess));
    expect(
      anagramModesInOrder,
      isNot(contains(AnagramMode.guess)),
      reason: 'у слова дня нет лестницы для карточки раздела',
    );
    expect(anagramLangsOf(AnagramMode.guess), containsAll(['ru', 'en']));
    expect(anagramLangsOf(AnagramMode.guess), isNot(contains('ko')));
  });

  testWidgets('ввод использует системную клавиатуру', (tester) async {
    final state = await fresh();
    await open(tester, state);
    final input = tester.widget<TextField>(
      find.byKey(const Key('guess-system-input')),
    );
    expect(input.keyboardType, TextInputType.text);
    expect(input.autofocus, isTrue);
    expect(
      find.byWidgetPredicate(
        (widget) => widget.key.toString().contains('guess-key-'),
      ),
      findsNothing,
    );
  });

  testWidgets('незнакомое слово не тратит попытку, загадка дня угадывается', (
    tester,
  ) async {
    final state = await fresh();
    await open(tester, state);
    await type(tester, 'QQQQQ');
    expect(find.text(L.t('anagramGuessUnknown')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('guess-system-input')), '');
    await tester.pump();
    await type(tester, miss);
    await type(tester, answer);
    expect(find.text(L.f('anagramGuessWin', {'n': '2'})), findsOneWidget);
    final saved = jsonDecode(
      state.get(guessSaveKey(profile, 'en'))!,
    ) as Map<String, dynamic>;
    expect(saved['guesses'], [miss, answer]);
    expect(saved['streak'], 1);
    expect(find.byType(LevelResult), findsOneWidget);
    expect(tester.widget<LevelResult>(find.byType(LevelResult)).passed, isTrue);
    expect(find.byKey(const Key('guess-practice')), findsOneWidget);
    await tester.tap(find.byKey(const Key('guess-practice')));
    await tester.pump();
    expect(find.byType(LevelResult), findsNothing);
    expect(find.byKey(const Key('guess-system-input')), findsOneWidget);
  });

  testWidgets('отсутствующие буквы сохраняют видимый контур клетки', (
    tester,
  ) async {
    final state = await fresh();
    await open(tester, state);
    await type(tester, miss);
    for (var c = 0; c < 5; c++) {
      final tile = tester.widget<AnimatedContainer>(
        find.byKey(Key('guess-tile-0-$c')),
      );
      final decoration = tile.decoration as BoxDecoration;
      expect(
        (decoration.border as Border).top.color,
        isNot(Colors.transparent),
      );
    }
  });

  testWidgets('шесть промахов — показано загаданное слово', (tester) async {
    final state = await fresh();
    await open(tester, state);
    for (var i = 0; i < 6; i++) {
      await type(tester, miss);
    }
    expect(find.text(L.f('anagramGuessLose', {'w': answer})), findsOneWidget);
    expect(find.byType(LevelResult), findsOneWidget);
    expect(
      tester.widget<LevelResult>(find.byType(LevelResult)).passed,
      isFalse,
    );
  });

  testWidgets('партия дня продолжается после выхода: попытки на месте', (
    tester,
  ) async {
    final state = await fresh(
      (p) => {
        guessSaveKey(p, 'en'): jsonEncode({
          'day': guessDayIndex(day),
          'guesses': [miss],
          'streak': 3,
          'winDay': guessDayIndex(day) - 1,
        }),
      },
    );
    await open(tester, state);
    expect(find.text('1/6'), findsOneWidget);
    await type(tester, answer);
    final saved = jsonDecode(
      state.get(guessSaveKey(profile, 'en'))!,
    ) as Map<String, dynamic>;
    expect(saved['streak'], 4, reason: 'вчера решено — серия растёт');
  });

  testWidgets('учебка: «шапочка» на настройке открывает разбор отгадывания', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await fresh();
    await open(tester, state, start: false);
    final lesson = find.byKey(const Key('game-lesson'));
    expect(lesson, findsWidgets);
    await tester.tap(lesson.first);
    await tester.pumpAndSettle();
    expect(find.byType(LessonPlayerScreen), findsOneWidget);
    expect(find.textContaining('Words still possible'), findsWidgets);
    // Партия дня после учебки — не учебная: учебка разбирала другое слово.
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(LessonUsed.inRound, isFalse);
  });
}

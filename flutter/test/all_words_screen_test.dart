import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/all_words_screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/session_log.dart';

/// Пробы экрана «Все слова» — партия играется НАЖАТИЯМИ по буквам.
///
/// Правила сверены отдельно с эталонами живого TS (`allwords_test.dart`). Здесь
/// проверяется, что до них доходит палец: в этом проекте уже бывало «правила ок,
/// продукт не работает» — кнопка нарисована и объявлена, а нажатие до неё не идёт.
Future<void> _boot(WidgetTester tester, SharedState state) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        home: AllWordsScreen(state: state, locale: 'ru'),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(SetupScroll).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
  await tester.tap(find.text(L.t('start')));
  await tester.pumpAndSettle();
}

AllWordsBoard _board(WidgetTester t) =>
    t.widget<AllWordsBoard>(find.byType(AllWordsBoard));

/// Набрать слово, нажимая буквы колеса в нужном порядке.
Future<void> _spell(WidgetTester tester, String word) async {
  final letters = _board(tester).letters;
  final used = <int>{};
  for (final ch in word.toUpperCase().runes.map(String.fromCharCode)) {
    var idx = -1;
    for (var k = 0; k < letters.length; k++) {
      if (!used.contains(k) && letters[k].toUpperCase() == ch) {
        idx = k;
        break;
      }
    }
    expect(idx, isNot(-1), reason: 'буквы «$ch» нет на колесе: $letters');
    used.add(idx);
    await tester.tap(find.byKey(ValueKey('letter-$idx')));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    if (languageLearningPilot) {
      await LearningStore(state, now: DateTime.now).setStart('ru', 0);
    }
    // Подписи — из ТОГО ЖЕ словаря, что и в сборке: проба заодно проверяет, что
    // `assets/l10n/ru.json` собран и читается, а не сверяется с переписанной строкой.
    await L.load('ru');
  });

  testWidgets(
    '🔴 экран доходит до поля: цели показаны клетками по числу букв',
    (tester) async {
      await _boot(tester, state);
      final b = _board(tester);
      expect(find.byType(GameShell), findsOneWidget);
      expect(b.pack.words, isNotEmpty);
      // Клетки показывают ДЛИНУ каждой цели — по ним человек понимает, что искать.
      for (final w in b.pack.words) {
        expect(
          find.byKey(ValueKey('target-$w')),
          findsOneWidget,
          reason: 'нет строки цели «$w»',
        );
      }
      expect(b.letters.length, b.pack.base.runes.length);
    },
  );

  testWidgets('target cells grow and stay centered in the available field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _boot(tester, state);
    final target = _board(tester).pack.words
        .reduce((a, b) => a.length >= b.length ? a : b);
    final row = find.byKey(ValueKey('target-$target'));
    final cell = find
        .descendant(of: row, matching: find.byType(Container))
        .first;
    expect(tester.getSize(cell).height, greaterThan(24));
    final board = tester.getRect(find.byType(AllWordsBoard));
    expect(tester.getCenter(row).dx, closeTo(board.center.dx, 0.1));
    expect(
      tester.getRect(find.byKey(const Key('letter-ring'))).bottom,
      closeTo(board.bottom, 0.1),
    );
    final scheme = Theme.of(tester.element(cell)).colorScheme;
    final decoration =
        tester.widget<Container>(cell).decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(decoration.color, scheme.surfaceContainerHighest);
    expect(border.top.color, scheme.outline);
    expect(border.top.width, 1.5);
    expect(decoration.borderRadius, BorderRadius.circular(10));
  });

  testWidgets(
    '🔴 цель, набранная пальцем, засчитывается и попадает в счётчик',
    (tester) async {
      await _boot(tester, state);
      final target = _board(tester).pack.words.first;
      await _spell(tester, target);
      await tester.tap(find.byKey(const ValueKey('all-words-check')));
      await tester.pump();

      expect(_board(tester).found, contains(target));
      expect(
        _board(tester).picked,
        isEmpty,
        reason: 'после зачёта черновик сбрасывается',
      );
      final hud = tester.widget<GameShell>(find.byType(GameShell)).hud;
      expect(
        hud.firstWhere((h) => h.label == L.t('label_found')).value,
        startsWith('1/'),
      );
    },
  );

  testWidgets('🔴 победа уходит в статистику с очками, временем и ошибками', (tester) async {
    final sent = listenSessions();
    await _boot(tester, state);
    final words = _board(tester).pack.words.toList();
    // Промах: одна буква словом не бывает ни в наборе, ни в сетке.
    await _spell(tester, words.first.substring(0, 1));
    await tester.tap(find.byKey(const ValueKey('all-words-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(L.t('clear')));
    await tester.pumpAndSettle();
    for (final word in words) {
      await _spell(tester, word);
      await tester.tap(find.byKey(const ValueKey('all-words-check')));
      await tester.pumpAndSettle();
    }
    final report = sent.single;
    expect(report['game_type'], 'anagrams_all');
    expect(report['score'], words.length * 100);
    expect(report['time_seconds'], greaterThan(0));
    expect(report['errors'], 1);
    expect(report['mode'], 'lvl1');
    expect(report['details'], containsPair('hits', words.length));
  });

  testWidgets('все слова найдены — итог каркаса, затем новая партия', (
    tester,
  ) async {
    await _boot(tester, state);
    final targets = _board(tester).pack.words.toList();
    for (final target in targets) {
      await _spell(tester, target);
      await tester.tap(find.byKey(const ValueKey('all-words-check')));
      await tester.pumpAndSettle();
    }
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    expect(state.get(SharedState.levelKey('anagrams_all', 'nzt48')), '2');
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pumpAndSettle();
    expect(_board(tester).found, isEmpty);
  });

  testWidgets('🔴 повтор той же цели не засчитывается дважды', (tester) async {
    await _boot(tester, state);
    final target = _board(tester).pack.words.first;
    await _spell(tester, target);
    await tester.tap(find.byKey(const ValueKey('all-words-check')));
    await tester.pump();
    expect(_board(tester).found.length, 1);

    await _spell(tester, target);
    await tester.tap(find.byKey(const ValueKey('all-words-check')));
    await tester.pump();
    expect(_board(tester).found.length, 1, reason: 'повтор — не новая находка');
    expect(_board(tester).wrong, isTrue, reason: 'и человек должен это видеть');
  });

  testWidgets('🔴 «Сбросить» очищает черновик, мусор не засчитывается', (
    tester,
  ) async {
    await _boot(tester, state);
    await tester.tap(find.byKey(const ValueKey('letter-0')));
    await tester.pump();
    expect(_board(tester).picked, [0]);

    await tester.tap(find.byKey(const ValueKey('all-words-clear')));
    await tester.pump();
    expect(_board(tester).picked, isEmpty);

    await tester.tap(find.byKey(const ValueKey('letter-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('all-words-check')));
    await tester.pump();
    expect(_board(tester).found, isEmpty);
    expect(_board(tester).wrong, isTrue);
  });

  testWidgets('🔴 подсказка открывает букву цели и запас конечен', (
    tester,
  ) async {
    await _boot(tester, state);
    expect(_board(tester).opened, isEmpty);
    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.byTooltip(L.t('btn_hint')));
      await tester.pump();
      final openedCount = _board(tester).opened.values
          .fold<int>(0, (a, b) => a + b);
      expect(openedCount, i, reason: 'подсказка $i обязана открыть букву');
    }
    await tester.tap(find.byTooltip(L.t('btn_hint')), warnIfMissed: false);
    await tester.pump();
    final openedAfter = _board(tester).opened.values
        .fold<int>(0, (a, b) => a + b);
    expect(openedAfter, 3, reason: 'запас подсказок конечен');
  });

  testWidgets('🔴 «Перемешать» меняет порядок, но не буквы и не находки', (
    tester,
  ) async {
    await _boot(tester, state);
    final target = _board(tester).pack.words.first;
    await _spell(tester, target);
    await tester.tap(find.byKey(const ValueKey('all-words-check')));
    await tester.pump();

    final before = _board(tester).letters;
    await tester.tap(find.byTooltip(L.t('shuffleBtn')));
    await tester.pump();
    final after = _board(tester);
    expect(
      after.letters.toList()..sort(),
      before.toList()..sort(),
      reason: 'буквы те же',
    );
    expect(
      after.found,
      contains(target),
      reason: 'перемешивание не отнимает найденное',
    );
    expect(after.picked, isEmpty);
  });

  /* ═══════════ РАЗБОР ПО ШАГАМ ═══════════
   *
   * Перепись разбора пропускает адреса с `?`, а этот режим живёт ровно там —
   * `/games/anagrams?mode=all`. Значит кнопку и поведение разбора здесь не сторожит
   * никто, кроме этих проб.
   */
  testWidgets(
    '🔴 разбор проходит колесо до конца: найдены ВСЕ цели и только они',
    (tester) async {
      await _boot(tester, state);
      final targets = _board(tester).pack.words.toSet();
      expect(
        find.byKey(const Key('game-lesson')),
        findsOneWidget,
        reason: 'на первом уровне разбор есть',
      );
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 40; i++) {
        final next = find.byTooltip(L.t('puzzleNextStep'));
        if (next.evaluate().isEmpty) break;
        await tester.tap(next);
        await tester.pump(const Duration(milliseconds: 20));
      }
      final board = tester
          .widgetList<AllWordsBoard>(find.byType(AllWordsBoard))
          .last;
      // Равенство МНОЖЕСТВ: лишнее слово (например, база набора, которую игра не
      // засчитывает) покрасит пробу так же, как пропущенное.
      expect(board.found.toSet(), targets);
    },
  );

  testWidgets('🔴 партия с разбором перестаёт быть зачётной', (tester) async {
    LessonUsed.reset();
    await _boot(tester, state);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(
      LessonUsed.inRound,
      isTrue,
      reason: 'иначе лестница пошла бы вверх по показанному решению',
    );
    LessonUsed.reset();
  });

  testWidgets('🔴 с четвёртого уровня разбора нет', (tester) async {
    // Ключ лестницы — тот, что пишет сам экран (`gameId: 'anagrams_all'`).
    await state.set(SharedState.levelKey('anagrams_all', 'nzt48'), '4');
    await _boot(tester, state);
    expect(
      find.byType(AllWordsBoard),
      findsOneWidget,
      reason: 'партия на месте',
    );
    expect(
      find.byKey(const Key('game-lesson')),
      findsNothing,
      reason: 'как у классики: разбор до третьего уровня включительно',
    );
  });
}

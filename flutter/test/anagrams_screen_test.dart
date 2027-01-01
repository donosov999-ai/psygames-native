import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/games/anagrams/teach.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/session_log.dart';

/// Пробы экрана «Анаграммы» — партия играется НАЖАТИЯМИ, а не вызовом правил.
///
/// Правила сверены отдельно с эталонами живого TS (`anagrams_test.dart`). Но
/// зелёные правила при неработающей доске уже давали в этом проекте «правила ок,
/// продукт не работает»: кнопка была нарисована и объявлена, а нажатие до неё не
/// доходило. Поэтому здесь буквы жмутся по-настоящему.
Future<void> _boot(
  WidgetTester tester,
  SharedState state, {
  bool start = true,
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: AnagramsScreen(state: state, locale: 'ru'),
          ),
        ),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(SetupScroll).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
  if (start) await _startBoard(tester);
}

Future<void> _startBoard(WidgetTester tester) async {
  final start = find.text(L.t('start'));
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pumpAndSettle();
  final basics = find.byKey(const Key('learning-start-group-0'));
  if (basics.evaluate().isNotEmpty) {
    await tester.ensureVisible(basics);
    await tester.tap(basics);
    await tester.pumpAndSettle();
  }
}

AnagramBoard _board(WidgetTester t) =>
    t.widget<AnagramBoard>(find.byType(AnagramBoard));

Finder get _playedBoard => find.byElementPredicate(
  (e) =>
      e.widget is AnagramBoard &&
      e.findAncestorWidgetOfExactType<GameSetupPreview>() == null,
);

/// Нажать буквы колеса в том порядке, который собирает `word`.
Future<void> _spell(WidgetTester tester, String word) async {
  final letters = _board(tester).letters;
  final used = <int>{};
  for (final ch in word.runes.map(String.fromCharCode)) {
    var idx = -1;
    for (var k = 0; k < letters.length; k++) {
      if (!used.contains(k) && letters[k] == ch) {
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
    // Подписи — из ТОГО ЖЕ словаря, что и в сборке: проба заодно проверяет, что
    // `assets/l10n/ru.json` собран и читается, а не сверяется с переписанной строкой.
    await L.load('ru');
  });

  testWidgets(
    'a timed word freezes with the shared pause and untimed play has no strip',
    (tester) async {
      final strip = find.byKey(const Key('game-time-strip'));
      await _boot(tester, state);
      expect(strip, findsNothing, reason: 'initial levels are untimed');
      await tester.pumpWidget(const SizedBox.shrink());
      await state.set(SharedState.levelKey('anagrams', 'nzt48'), '7');
      await _boot(tester, state, start: false);
      expect(strip, findsNothing);
      await _startBoard(tester);
      GameTimeProgress progress() =>
          tester.widget<GameTimeStrip>(strip).progress;
      expect(progress().totalMs, AnagramLevel.of(7).wordSec * 1000);
      await tester.pump(const Duration(seconds: 1));
      final before = progress().elapsedMs;
      expect(before, greaterThan(0));
      final release = holdGame();
      addTearDown(release);
      await tester.pump(const Duration(seconds: 2));
      expect(progress().elapsedMs, before);
      release();
      await tester.pump(const Duration(seconds: 1));
      expect(progress().elapsedMs, before + 1000);
    },
    skip: languageLearningPilot,
  );

  testWidgets('настройка показывает режим, язык и условия до начала партии', (
    tester,
  ) async {
    await _boot(tester, state, start: false);
    expect(find.byType(GameShell), findsOneWidget);
    expect(find.byType(SetupScroll), findsOneWidget);
    expect(_playedBoard, findsNothing);
    expect(find.text(L.t('anagramsDesc')), findsOneWidget);
    expect(find.text('${L.t('level')} 1'), findsOneWidget);
    expect(
      find.text(
        languageLearningPilot
            ? 'Слова для партии подбираются из вашего набора.'
            : L.f('anagramsLvlParamsFree', {'n': '10', 'l': '4'}),
      ),
      findsOneWidget,
    );
    expect(find.text(L.t('anagramsPass')), findsOneWidget);
    expect(find.text(L.t('anagramClassicHint')), findsOneWidget);
    expect(find.byKey(const Key('anagram-setup-mode-classic')), findsOneWidget);
    expect(find.byKey(const Key('anagram-setup-lang-ru')), findsOneWidget);
    expect(find.text(L.t('wordLangLabel')), findsOneWidget);
    expect(find.text(L.t('start')), findsOneWidget);

    if (languageLearningPilot) {
      await tester.tap(find.text(L.t('start')));
      await tester.pumpAndSettle();
      expect(find.text('С чего начать?'), findsOneWidget);
      expect(_playedBoard, findsNothing);
      expect(LearningStore(state, now: DateTime.now).read('ru').words, isEmpty);
      await tester.tap(find.text('Начальный'));
      await tester.pumpAndSettle();
      expect(LearningStore(state, now: DateTime.now).read('ru').startGroup, 0);
    } else {
      await _startBoard(tester);
    }
    expect(find.byType(SetupScroll), findsNothing);
    expect(find.byType(AnagramBoard), findsOneWidget);
  });

  testWidgets(
    'настройка доступна на 320/390 px, в обеих темах и с крупным текстом',
    (tester) async {
      addTearDown(tester.view.reset);
      for (final size in [const Size(320, 568), const Size(390, 844)]) {
        for (final brightness in Brightness.values) {
          await tester.pumpWidget(const SizedBox());
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await _boot(
            tester,
            state,
            start: false,
            brightness: brightness,
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull, reason: '$size, $brightness');
          expect(find.byType(SetupScroll), findsOneWidget);
          expect(
            tester.getRect(find.text(L.t('start'))).bottom,
            lessThanOrEqualTo(size.height),
          );
          await _startBoard(tester);
          expect(find.byType(AnagramBoard), findsOneWidget);
        }
      }
    },
  );

  testWidgets('🔴 экран доходит до доски, а не крутит загрузку вечно', (
    tester,
  ) async {
    await _boot(tester, state);
    expect(find.byType(AnagramBoard), findsOneWidget);
    expect(find.byType(GameShell), findsOneWidget);
    final b = _board(tester);
    expect(
      b.letters.length,
      b.target.runes.length,
      reason: 'букв столько же, сколько в слове',
    );
  });

  testWidgets('answer cells grow into the available board width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _boot(tester, state);
    final slots = find.byKey(const ValueKey('slot-0'));
    expect(tester.getSize(slots).width, greaterThan(50));
    final board = tester.getRect(find.byType(AnagramBoard));
    final first = tester.getCenter(slots);
    final last = tester.getCenter(
      find.byKey(
        ValueKey('slot-${_board(tester).target.characters.length - 1}'),
      ),
    );
    expect((first.dx + last.dx) / 2, closeTo(board.center.dx, 0.1));
    expect(
      tester.getRect(find.byKey(const Key('letter-ring'))).bottom,
      closeTo(board.bottom, 0.1),
    );
    final tile = tester.widget<Material>(
      find.byKey(const ValueKey('letter-0')),
    );
    final scheme = Theme.of(tester.element(slots)).colorScheme;
    final shape = tile.shape! as CircleBorder;
    expect(tile.color, scheme.surfaceContainerHighest);
    expect(shape.side.color, scheme.outline);
    expect(shape.side.width, 1.5);
  });

  testWidgets('🔴 слово собирается НАЖАТИЯМИ по буквам и засчитывается', (
    tester,
  ) async {
    await _boot(tester, state);
    final target = _board(tester).target;
    await _spell(tester, target);
    await tester.pump(const Duration(milliseconds: 50));

    // Слово сдано автоматически на последней букве: пришло следующее.
    final after = _board(tester);
    expect(
      after.picked,
      isEmpty,
      reason: 'после зачёта набранное сбрасывается',
    );
    expect(
      find.textContaining('Собрано'),
      findsNothing,
    ); // подпись в Semantics, не текстом
    final hud = tester.widget<GameShell>(find.byType(GameShell)).hud;
    final solved = hud.firstWhere((h) => h.label == L.t('hud_correct')).value;
    expect(solved, '1', reason: 'собранное слово обязано попасть в счётчик');
  });

  testWidgets('🔴 итог партии уходит в статистику с очками, временем и ошибками', (tester) async {
    final sent = listenSessions();
    await _boot(tester, state);
    // Одна неверная сборка, одно пропущенное слово, остальные взяты.
    await tester.tap(find.byKey(const ValueKey('letter-0')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('anagrams-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(L.t('skip')));
    await tester.pumpAndSettle();
    var solved = 0;
    while (solved < 20 && find.byType(AnagramBoard).evaluate().isNotEmpty) {
      await _spell(tester, _board(tester).target);
      await tester.pumpAndSettle();
      solved++;
    }
    final report = sent.single;
    expect(report['game_type'], 'anagrams');
    expect(report['score'], solved * 100);
    expect(report['time_seconds'], greaterThan(0));
    expect(report['errors'], 1, reason: 'ошибка — не взятое слово');
    expect(report['mode'], 'lvl1');
    expect(report['difficulty'], endsWith(' letters'));
    final details = report['details'] as Map;
    expect(details, containsPair('trials', solved + 1));
    expect(details, containsPair('hits', solved));
    expect(details, containsPair('wrong_tries', 1));
  });

  testWidgets(
    'a completed anagrams level shows victory before starting the next round',
    (tester) async {
      await _boot(tester, state);
      for (
        var i = 0;
        i < 20 && find.byType(AnagramBoard).evaluate().isNotEmpty;
        i++
      ) {
        await _spell(tester, _board(tester).target);
        await tester.pumpAndSettle();
      }
      expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
      expect(state.get(SharedState.levelKey('anagrams', 'nzt48')), '2');
      final next = find.byKey(const Key('level-result-next'));
      await tester.tap(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.byType(AnagramBoard), findsOneWidget);
      expect(state.get(SharedState.levelKey('anagrams', 'nzt48')), '2');
    },
  );

  testWidgets(
    '🔴 «Сбросить» снимает набранное, а «Проверить» не принимает мусор',
    (tester) async {
      await _boot(tester, state);
      await tester.tap(find.byKey(const ValueKey('letter-0')));
      await tester.pump();
      expect(_board(tester).picked, [0]);

      await tester.tap(find.byKey(const ValueKey('anagrams-reset')));
      await tester.pump();
      expect(
        _board(tester).picked,
        isEmpty,
        reason: '«Сбросить» обязана очищать набранное',
      );

      // Набираем заведомо не слово: первая буква дважды нажата быть не может,
      // поэтому берём две первые буквы колеса и сдаём вручную.
      await tester.tap(find.byKey(const ValueKey('letter-0')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('anagrams-check')));
      await tester.pump();
      expect(
        _board(tester).wrong,
        isTrue,
        reason: 'непринятое слово обязано быть видно',
      );
    },
  );

  testWidgets('🔴 подсказка открывает букву и тратится, а не бесконечна', (
    tester,
  ) async {
    await _boot(tester, state);
    expect(_board(tester).revealed, 0);
    for (var i = 1; i <= 3; i++) {
      await tester.tap(find.byTooltip(L.t('btn_hint')));
      await tester.pump();
      expect(
        _board(tester).revealed,
        i,
        reason: 'подсказка $i обязана открыть букву',
      );
    }
    // Запас кончился. Проверяем не «кнопка серая», а ПОВЕДЕНИЕ: четвёртое
    // нажатие не открывает четвёртой буквы. Серый вид — оформление, а ресурс,
    // который тратится молча, и есть дефект.
    await tester.tap(find.byTooltip(L.t('btn_hint')), warnIfMissed: false);
    await tester.pump();
    expect(_board(tester).revealed, 3, reason: 'запас подсказок конечен');
  });

  testWidgets('🔴 «Перемешать» меняет порядок, но не буквы', (tester) async {
    await _boot(tester, state);
    final before = _board(tester);
    final target = before.target;
    await tester.tap(find.byTooltip(L.t('shuffleBtn')));
    await tester.pump();
    final after = _board(tester);
    expect(after.target, target, reason: 'слово то же');
    expect(
      after.letters.toList()..sort(),
      before.letters.toList()..sort(),
      reason: 'буквы те же',
    );
    expect(
      after.picked,
      isEmpty,
      reason: 'набранное сбрасывается — порядок индексов изменился',
    );
  });

  /// 🔴 ОБЕЩАНИЕ ПРОВЕРЯЕТСЯ НА ЧУЖОМ ЯЗЫКЕ, А НЕ НА РУССКОМ.
  ///
  /// Пробы выше зовут `L.t('ключ')` и на русском словаре получают ровно те слова,
  /// что раньше были зашиты, — то есть покраснеть от возврата литералов они НЕ
  /// могут. Обещание тут другое: немец видит немецкое. Поэтому один заход идёт
  /// на немецком и сверяется с НАПИСАННЫМИ немецкими словами: вернут литерал —
  /// проба покраснеет, и неважно, каким способом его вернут.
  ///
  /// Язык слов и язык интерфейса — РАЗНЫЕ вещи: банк остаётся русским (`locale:
  /// 'ru'`), подписи становятся немецкими. Так же устроен и веб-экран, где язык
  /// слов выбирается отдельной строкой `wordLangLabel`.
  testWidgets('🔴 подписи говорят на языке игрока, а не на языке разработчика', (
    tester,
  ) async {
    // ⚠️ ПОПРАВКА 30.09.2026 к первому объяснению. Здесь стояло «голый
    // `await L.load` в testWidgets не завершается никогда» — опыт это опроверг:
    // малый файл грузится, а висел только файл от 50 КБ, который
    // `AssetBundle.loadString` отдавал в `compute()`. С 30.09 `L.load` декодирует
    // байты сам, и голый await безопасен; `runAsync` оставлен — он не вредит.
    await tester.runAsync(() => L.load('de'));
    await _boot(tester, state);
    expect(find.text('Anagramme'), findsWidgets, reason: 'заголовок');
    expect(find.byTooltip('Tipp'), findsOneWidget, reason: 'подсказка');
    expect(find.byTooltip('Mischen'), findsOneWidget, reason: 'перемешать');
    expect(find.text('Löschen'), findsOneWidget, reason: 'сброс черновика');
    expect(find.text('Prüfen'), findsOneWidget, reason: 'сдать слово');
    final hud = tester.widget<GameShell>(find.byType(GameShell)).hud;
    expect(
      hud.map((h) => h.label),
      containsAll(<String>['Stufe', 'Runde', 'Richtig']),
    );
    await tester.runAsync(() => L.load('ru'));
  });

  /* ═══════════ РАЗБОР ПО ШАГАМ ═══════════
   *
   * 🔴 ПОЧЕМУ ЭТО ЗДЕСЬ, А НЕ ТОЛЬКО В ПЕРЕПИСИ. Гейт `lesson_census_test.dart`
   * требует у экрана кнопку и краснеет, если её нет. Но он НЕ проверяет, что разбор
   * доводит слово до конца и что партия после него перестаёт быть зачётной: перепись
   * считает носители, а не поведение. Поэтому разбор играется здесь.
   */
  testWidgets(
    '🔴 разбор доводит слово до конца и открывает РОВНО те плитки, что объясняет',
    (tester) async {
      await _boot(tester, state);
      expect(
        find.byKey(const Key('game-lesson')),
        findsOneWidget,
        reason: 'на первом уровне разбор обязан быть',
      );
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(L.t('teachTitle')),
        findsWidgets,
        reason: 'плеер открылся',
      );

      // Шаги листаем до последнего и смотрим на доску ПЛЕЕРА, а не на доску партии.
      final target = _board(tester).target;
      for (var i = 0; i < 12; i++) {
        final next = find.byTooltip(L.t('puzzleNextStep'));
        if (next.evaluate().isEmpty) break;
        await tester.tap(next);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final board = tester
          .widgetList<AnagramBoard>(find.byType(AnagramBoard))
          .last;
      final assembled = [for (final i in board.picked) board.letters[i]].join();
      expect(
        assembled,
        upJs(target),
        reason: 'разбор обязан довести до слова, а не до половины',
      );
    },
  );

  testWidgets('🔴 партия с разбором перестаёт быть зачётной', (tester) async {
    LessonUsed.reset();
    await _boot(tester, state);
    expect(LessonUsed.inRound, isFalse, reason: 'до разбора партия зачётная');
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    // Отметку ставит экран при открытии: правило «лестницу не двигаем» живёт в
    // каркасе (`LevelLadder.win/fail`), но включить его обязана игра.
    expect(
      LessonUsed.inRound,
      isTrue,
      reason: 'без отметки лестница пошла бы вверх по показанному решению',
    );
    LessonUsed.reset();
  });

  testWidgets('🔴 с четвёртого уровня разбора нет: приёмы уже названы', (
    tester,
  ) async {
    await state.set(SharedState.levelKey('anagrams', 'nzt48'), '4');
    await _boot(tester, state);
    expect(
      find.byKey(const Key('game-lesson')),
      findsNothing,
      reason:
          'правило перенесено дословно: разбор до третьего уровня включительно',
    );
    // И это не «экран сломался»: партия на месте.
    expect(find.byType(AnagramBoard), findsOneWidget);
  });
  testWidgets(
    'Arabic learning game assembles shared review tiles right to left',
    (tester) async {
      GamePreset.set({'targetLang': 'ar', 'auto': '1'});
      addTearDown(GamePreset.clear);
      final profile = LearningStore(state, now: DateTime.now);
      await profile.setStart('ar', 0);
      for (final id in ['v:book', 'own:1', 'own:2', 'own:3', 'own:4']) {
        expect(await profile.show((lang: 'ar', id: id)), isTrue);
      }
      await tester.pumpWidget(MaterialApp(home: AnagramsScreen(state: state)));
      await tester.pumpAndSettle();
      expect(_board(tester).target, 'كتاب');
      expect(_board(tester).textDirection, TextDirection.rtl);
      expect(
        tester.getCenter(find.byKey(const ValueKey('slot-0'))).dx,
        greaterThan(tester.getCenter(find.byKey(const ValueKey('slot-1'))).dx),
      );
      await _spell(tester, 'كتاب');
      await tester.pumpAndSettle();

      final course = profile.read('ar');
      expect(course.words, hasLength(5));
      expect(course.words['v:book']!.formRecognized, isTrue);
      expect(course.words['v:book']!.recognized, isFalse);
      expect(course.words['v:book']!.dueAt, 0);
    },
    skip: !languageLearningPilot,
  );

  testWidgets(
    'classic learning accepts alternative words from the game lexicon',
    (tester) async {
      GamePreset.set({'targetLang': 'en', 'auto': '1'});
      addTearDown(GamePreset.clear);
      final profile = LearningStore(state, now: DateTime.now);
      await profile.setStart('en', 0);
      for (final id in ['v:star', 'own:1', 'own:2', 'own:3', 'own:4']) {
        expect(await profile.show((lang: 'en', id: id)), isTrue);
      }
      await tester.pumpWidget(MaterialApp(home: AnagramsScreen(state: state)));
      await tester.pumpAndSettle();
      expect(_board(tester).target, 'STAR');
      await _spell(tester, 'ARTS');
      await tester.pumpAndSettle();
      expect(_playedBoard, findsNothing);
      expect(profile.read('en').words['v:star']!.formRecognized, isNull);
      expect(profile.read('en').words, hasLength(5));
    },
    skip: !languageLearningPilot,
  );
}

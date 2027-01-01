import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/games/languages/bilingual.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/word_bank.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/favorites.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CaptureHttp extends HttpOverrides {}

Future<void> showSetting(WidgetTester tester, Finder setting) async {
  if (setting.hitTestable().evaluate().isNotEmpty) return;
  if (setting.evaluate().isNotEmpty) {
    await tester.ensureVisible(setting);
    await tester.pumpAndSettle();
    if (setting.hitTestable().evaluate().isNotEmpty) return;
  }
  await tester.scrollUntilVisible(
    setting.hitTestable(),
    100,
    scrollable: find.descendant(
      of: find.byKey(const Key('vocab-settings-scroll')),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            (w.axisDirection == AxisDirection.down ||
                w.axisDirection == AxisDirection.up),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// ПАРТИЯ В «СЛОВАРЬ SRS» ИГРАЕТСЯ НАЖАТИЯМИ, а не вызовом правил.
///
/// Проба нажимает настоящие кнопки и читает то, что видно на экране. Правила
/// через модель здесь НЕ зовутся — иначе экран мог бы быть подключён к ним как
/// угодно и проба осталась бы зелёной.
///
/// 🔴 ЧТО ЗДЕСЬ ГЛАВНОЕ. Оценка карточки выводится из ВРЕМЕНИ ответа: быстрее
/// 2,5 с — `easy` (первый интервал 3 дня), медленнее — `good` (1 день). Часы
/// подставные, поэтому проба проверяет не «что-то записалось», а ровно тот
/// интервал, который следует из скорости нажатия.
void main() {
  late SharedState state;
  late MemoryDeckStore deck;

  /// Маленький словарь: пяти слов хватает и на верный ответ, и на отвлекающие.
  const vocab = <VocabEntry>[
    {'en': 'house', 'ru': 'дом', 'es': 'casa', 'cat': 'home'},
    {'en': 'water', 'ru': 'вода', 'es': 'agua', 'cat': 'food'},
    {'en': 'dog', 'ru': 'собака', 'es': 'perro', 'cat': 'animals'},
    {'en': 'book', 'ru': 'книга', 'es': 'libro', 'cat': 'things'},
    {'en': 'table', 'ru': 'стол', 'es': 'mesa', 'cat': 'things'},
  ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    state = await SharedState.open();
    if (languageLearningPilot) {
      final store = LearningStore(state, now: DateTime.now);
      await store.setStart('en', 0);
      await store.setStart('es', 0);
    }
    deck = MemoryDeckStore();
    // Подписи — из ТОГО ЖЕ словаря, что и в сборке: проба заодно проверяет, что
    // `assets/l10n/ru.json` собран и читается. Сменится формулировка в словаре —
    // проба не развалится, потому что сравнивает через L.t(), а не строкой.
    await L.load('ru');
  });

  tearDown(() {
    // Пресет и приёмник отчёта — СТАТИЧЕСКИЕ, как в приложении. Не снять — следующая
    // проба стартовала бы шагом зарядки и слала отчёты в чужой список.
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Widget app({
    required int Function() clock,
    List<VocabEntry>? words,
    VoiceLayer? voice,
    Brightness? aurora,
    double textScale = 1,
    bool useLearningDecks = false,
  }) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: aurora == null
        ? null
        : applyUiTemplate(classicShellTheme(aurora), UiTemplate.aurora),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: AuroraGameScope(
      route: '/games/vocab-srs',
      child: VocabSrsScreen(
        state: state,
        clock: clock,
        vocabOverride: words ?? vocab,
        storeOverride: useLearningDecks ? null : deck,
        random: () =>
            0.0, // порядок вариантов закреплён: проба ищет их по подписи
        voice: voice,
      ),
    ),
  );

  /*
   * 🔴 «МОИ СЛОВА» ЗАВОДЯТСЯ НА ЭКРАНЕ. Разбор обещал «свои списки — добавь слова», счётчик
   * «своих» стоял в шапке, а ни кнопки, ни поля не было (7131da25). Проба идёт путём человека:
   * строка в настройке → окно → слова → занятие показывает добавленное.
   */
  testWidgets('🔴 «Мои слова»: добавил пары — они в счётчике, в колоде и в занятии', (t) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 568);
    addTearDown(t.view.reset);
    await t.pumpWidget(app(clock: () => 1800000000000));
    await t.pumpAndSettle();
    final row = find.byKey(const Key('vocab-my-words'));
    await showSetting(t, row);
    expect(find.byKey(const Key('vocab-my-words-count')), findsNothing);
    await t.tap(row);
    await t.pumpAndSettle();

    // Клавиатура открыта: поле и кнопка остаются на экране и нажимаются.
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    final input = find.byKey(const Key('vocab-my-words-input'));
    final add = find.byKey(const Key('vocab-my-words-add'));
    expect(t.widget<TextField>(input).decoration!.hintText, contains(' = '));
    // Без разделителя пара не складывается: строка остаётся, её можно поправить.
    await t.enterText(input, 'кот cat');
    await t.tap(add);
    await t.pumpAndSettle();
    expect(find.text('${L.t('srsAdded')}: 0'), findsOneWidget);
    expect(find.text('кот cat'), findsOneWidget);

    await t.enterText(input, 'кот = cat\nпёс — hound\nкот = cat');
    await t.pumpAndSettle();
    expect(add.hitTestable(), findsOneWidget);
    await t.tap(add);
    await t.pumpAndSettle();
    expect(find.text('${L.t('srsAdded')}: 2'), findsOneWidget, reason: 'повтор не добавляется');
    expect(t.takeException(), isNull);
    await t.tap(find.text(L.t('back')));
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pumpAndSettle();

    await showSetting(t, row);
    expect(t.widget<Text>(find.byKey(const Key('vocab-my-words-count'))).data, '2');
    final saved = savedCustomWords(deck.data[deckKeyFor('ru', 'en')]);
    expect([for (final w in saved) (w.base, w.target)], [('кот', 'cat'), ('пёс', 'hound')]);

    // Свои слова идут первыми: занятие начинается с только что добавленного.
    await t.tap(find.byWidgetPredicate((w) => w.key == const Key('vocab-start') || w.key == const Key('game-start')).hitTestable().first);
    await t.pumpAndSettle();
    expect(find.text('cat'), findsOneWidget);
    await t.tap(find.text('кот'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  const captureDir = String.fromEnvironment('SRS_DESIGN_CAPTURE_DIR');
  for (final (profile, theme) in [('kids', 'kids'), ('free', 'adult')]) {
    for (final narrow in [false, true]) {
      testWidgets('SRS design: $theme, narrow and large text = $narrow', (
        t,
      ) async {
        t.view
          ..devicePixelRatio = 1
          ..physicalSize = narrow ? const Size(320, 568) : const Size(390, 844);
        addTearDown(t.view.reset);
        await state.set('${SharedState.prefix}active_profile', profile);
        if (languageLearningPilot) {
          final learning = LearningStore(state, now: DateTime.now);
          await learning.setStart('en', 0);
          await learning.setStart('es', 0);
        }
        final boundary = GlobalKey();
        VoidCallback? closeCaptureClient;
        Future<void> saveFrame(String name) async {
          await t.pump();
          await t.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 2);
            try {
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await Directory(captureDir).create(recursive: true);
              await File('$captureDir/$name.png')
                  .writeAsBytes(png!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }

        if (!narrow && captureDir.isNotEmpty) {
          await state.set('psygames_vocab_srs_level_$profile', '3');
          await state.set('psygames_vocab_srs_best_$profile', '3');
          await state.set('psygames_vocab_srs_stars_$profile', '{"1":3,"2":2}');
          await t.runAsync(() async {
            final server = await AssetServer.start();
            final client = HttpOverrides.runWithHttpOverrides(
              HttpClient.new,
              _CaptureHttp(),
            )..idleTimeout = Duration.zero;
            closeCaptureClient = () => client.close(force: true);
            final owner = Object();
            PetHost.bind(owner, state, server.origin, server.assetRevision);
            GameExit.feedback = () {};
            debugNetworkImageHttpClientProvider = () => client;
            addTearDown(() async {
              PetHost.unbind(owner);
              GameExit.feedback = null;
              debugNetworkImageHttpClientProvider = null;
              client.close(force: true);
              await server.stop();
            });
            final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
            if (font.existsSync()) {
              final bytes = (await font.readAsBytes()).buffer.asByteData();
              await (FontLoader('Roboto')..addFont(Future.value(bytes))).load();
            }
            final icons = await rootBundle.load(
              'fonts/MaterialIcons-Regular.otf',
            );
            await (FontLoader(
              'MaterialIcons',
            )..addFont(Future.value(icons))).load();
          });
        }
        await t.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: app(
              clock: () => 1000,
              aurora: narrow ? Brightness.dark : Brightness.light,
              textScale: narrow ? 2 : 1,
              words: const [
                {
                  'en': 'extraordinary',
                  'es': 'extraordinario',
                  'ru': 'необыкновенный',
                  'cat': 'things',
                },
                {
                  'en': 'responsibility',
                  'es': 'responsabilidad',
                  'ru': 'ответственность',
                  'cat': 'things',
                },
                {
                  'en': 'conversation',
                  'es': 'conversación',
                  'ru': 'разговор',
                  'cat': 'things',
                },
                {
                  'en': 'development',
                  'es': 'desarrollo',
                  'ru': 'развитие',
                  'cat': 'things',
                },
                {
                  'en': 'neighborhood',
                  'es': 'vecindario',
                  'ru': 'окрестности',
                  'cat': 'things',
                },
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        final start = find.byKey(const Key('game-start-face'));
        final bilingual = find.byKey(const Key('vocab-bilingual'));
        await showSetting(t, bilingual);
        await t.tap(bilingual);
        await t.pumpAndSettle();
        if (!narrow && captureDir.isNotEmpty) {
          final vertical = find.descendant(
            of: find.byKey(const Key('vocab-settings-scroll')),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          );
          t.state<ScrollableState>(vertical).position.jumpTo(0);
          await t.pumpAndSettle();
          final first = find.byKey(const Key('vocab-setup-word'));
          expect(
            first.hitTestable(),
            findsNothing,
            reason: 'preview is passive',
          );
          expect(first, findsOneWidget);
          expect(
            find.byKey(const Key('vocab-setup-word-second')),
            findsOneWidget,
          );
          await t.runAsync(
            () => precacheImage(
              AssetImage('assets/language_design/$theme.webp'),
              t.element(first),
            ),
          );
          await saveFrame('srs-$theme-setup');
        }
        await t.tap(start);
        await t.pumpAndSettle();
        final cards = find.byKey(Key('srs-prompt-$theme'));
        expect(cards, findsNWidgets(2));
        expect(
          find.byKey(const Key('srs-kids-cat')),
          theme == 'kids' ? findsOneWidget : findsNothing,
        );
        final grid = find.byKey(const Key('srs-choice-grid'));
        final answers = find.descendant(
          of: grid,
          matching: find.byType(FilledButton),
        );
        expect(answers.hitTestable(), findsNWidgets(4));
        expect(t.getTopLeft(answers.at(0)).dy, t.getTopLeft(answers.at(1)).dy);
        expect(t.getTopLeft(answers.at(2)).dy, t.getTopLeft(answers.at(3)).dy);
        expect(
          t.getTopLeft(answers.at(2)).dy,
          greaterThan(t.getTopLeft(answers.at(0)).dy),
        );
        expect(t.getSize(answers.first).height, greaterThanOrEqualTo(48));
        expect(
          find.byKey(const Key('game-pause')).hitTestable(),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
        if (!narrow && captureDir.isNotEmpty) {
          await t.runAsync(() async {
            final context = t.element(cards.first);
            for (final name in [
              theme,
              '$theme-background',
              'answer',
              if (theme == 'kids') 'cat',
            ]) {
              await precacheImage(
                AssetImage('assets/language_design/$name.webp'),
                context,
              );
            }
            for (var i = 0; i < 12; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 16));
              await t.pump();
            }
          });
          await saveFrame('srs-$theme');
          debugNetworkImageHttpClientProvider = null;
          closeCaptureClient?.call();
          await t.pump();
        }
      });
    }
  }

  /// Состояние карточки в колоде ПАРЫ. Пара по умолчанию ru→en: для русского
  /// интерфейса веб-версия предлагает английский, и колода лежит под своим ключом.
  CardState? stateOf(String id, {String base = 'ru', String target = 'en'}) {
    final raw = deck.data[deckKeyFor(base, target)];
    if (raw == null) return null;
    final states =
        (jsonDecode(raw) as Map<String, dynamic>)['states']
            as Map<String, dynamic>;
    final s = states[id];
    return s == null
        ? null
        : CardState.fromJson((s as Map).cast<String, dynamic>());
  }

  testWidgets('повтор выученных слов не показывает победу на лестнице', (
    t,
  ) async {
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = false);
    await state.set(SharedState.levelKey('vocab_srs', state.activeProfile), '3');
    await state.set('psygames_vocab_srs_stars_nzt48', '{"1":3,"2":2}');
    await deck.write(
      deckKeyFor('ru', 'en'),
      jsonEncode({
        'states': {
          for (final word in vocab)
            'v:${word['en']}': CardState(reps: 2, dueAt: 1).toJson(),
        },
      }),
    );
    await t.pumpWidget(app(clock: () => 1000));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('vocab-start')));
    await t.pumpAndSettle();
    for (var i = 0; i < vocab.length; i++) {
      final shown = t.widget<Text>(find.byKey(const Key('vocab-word'))).data!;
      final word = vocab.firstWhere((word) => word['en'] == shown);
      await t.tap(find.byKey(Key("vocab-option-${word['ru']}")));
      await t.pump();
      await t.pump(const Duration(milliseconds: 620));
      await t.pumpAndSettle();
    }
    expect(t.widget<LevelResult>(find.byType(LevelResult)).report, isNotNull);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(find.byKey(const Key('level-advance-trail')), findsNothing);
    expect(find.text(L.t('srsAllDone')), findsOneWidget);
    expect(state.get(SharedState.levelKey('vocab_srs', state.activeProfile)), '3');
    expect(state.get('psygames_vocab_srs_stars_nzt48'), '{"1":3,"2":2}');
    expect(stateOf('v:house')?.reps, 3, reason: 'the review itself is saved');
  }, skip: languageLearningPilot);

  testWidgets('быстрый верный ответ идёт как easy, медленный — как good', (
    tester,
  ) async {
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();

    // Пять новых слов, лимит оставляем по умолчанию.
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();

    // Показано изучаемое слово (узнавание), спрашивается родное.
    // ⚠️ Язык по умолчанию для русского интерфейса — английский (веб-версия:
    // `language === 'en' ? 'es' : 'en'`), поэтому на карточке английское слово.
    final shown = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final entry = vocab.firstWhere((w) => w['en'] == shown);
    expect(find.text('1/5'), findsOneWidget);

    // Быстрый ответ: 1,2 с < 2,5 с → easy → первый интервал 3 дня.
    clock += 1200;
    await tester.tap(find.byKey(Key('vocab-option-${entry['ru']}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(
      stateOf('v:${entry['en']}')!.intervalDays,
      3,
      reason: 'быстрый верный → easy',
    );

    // Медленный ответ по второй карточке: 4 с → good → 1 день.
    final shown2 = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final entry2 = vocab.firstWhere((w) => w['en'] == shown2);
    clock += 4000;
    await tester.tap(find.byKey(Key('vocab-option-${entry2['ru']}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(
      stateOf('v:${entry2['en']}')!.intervalDays,
      1,
      reason: 'медленный верный → good',
    );

    expect(find.text('2'), findsWidgets); // счётчик «верно» в полосе каркаса
  });

  testWidgets(
    '🔴 ошибка возвращает карточку в ту же партию, а не откладывает на завтра',
    (tester) async {
      var clock = 1000;
      await tester.pumpWidget(app(clock: () => clock));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();

      expect(find.text('1/5'), findsOneWidget);
      final shown = tester
          .widget<Text>(find.byKey(const Key('vocab-word')))
          .data!;
      final entry = vocab.firstWhere((w) => w['en'] == shown);

      // Жмём ЛЮБОЙ вариант, кроме верного. Искать среди НАРИСОВАННЫХ: вариантов
      // четыре, а слов в словаре пять — один на экран не попал.
      final wrong = vocab.firstWhere(
        (w) =>
            w['ru'] != entry['ru'] &&
            find.byKey(Key('vocab-option-${w['ru']}')).evaluate().isNotEmpty,
      );
      await tester.tap(find.byKey(Key('vocab-option-${wrong['ru']}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();

      // Карточка сброшена в ноль и вернулась в очередь — партия стала длиннее.
      expect(stateOf('v:${entry['en']}')!.reps, 0);
      expect(stateOf('v:${entry['en']}')!.intervalDays, 0);
      expect(
        find.text('2/6'),
        findsOneWidget,
        reason: 'очередь выросла на одну карточку',
      );
    },
  );

  testWidgets('партия доигрывается до конца и поднимает счётчик подходов', (
    tester,
  ) async {
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();

    for (var i = 0; i < vocab.length; i += 1) {
      final shown = tester
          .widget<Text>(find.byKey(const Key('vocab-word')))
          .data!;
      final entry = vocab.firstWhere((w) => w['en'] == shown);
      clock += 1000;
      await tester.tap(find.byKey(Key('vocab-option-${entry['ru']}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    expect(find.text(L.t('levelDone').replaceAll('{n}', '1')), findsOneWidget);
    expect(find.text(L.t('srsAllDone')), findsOneWidget);
    expect(find.textContaining(L.t('srsNextDue')), findsOneWidget);
    expect(find.byKey(const Key('level-result-next')), findsNothing);
    // Счётчик прохождений лежит там же, где его пишет веб-сторона.
    expect(state.get(SharedState.levelKey('vocab_srs', state.activeProfile)), '2');

    await tester.tap(find.byKey(const Key('level-result-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('srsAllDone')), findsOneWidget);
    expect(find.byKey(const Key('level-result-score')), findsNothing);
    expect(find.byKey(const Key('level-result-next')), findsNothing);
    expect(state.get(SharedState.levelKey('vocab_srs', state.activeProfile)), '2');
  });

  for (final (auto, dual) in [(false, false), (true, false), (true, true)]) {
    testWidgets(
      'after 10/10, level 2 starts ${auto ? "automatically" : "on tap"} (bilingual: $dual)',
      (tester) async {
        final previousAuto = LevelResult.autoAdvance;
        LevelResult.autoAdvance = auto;
        addTearDown(() => LevelResult.autoAdvance = previousAuto);
        if (dual) {
          GamePreset.set({'bilingual': '1', 'targetLang': 'en', 'lang2': 'es'});
        }
        final sent = <Map<String, dynamic>>[];
        SessionReport.sink = (raw) async =>
            sent.add(jsonDecode(raw) as Map<String, dynamic>);
        final words = [
          ...vocab,
          for (var i = 6; i <= 12; i++)
            {
              'en': 'word $i',
              'ru': 'слово $i',
              'es': 'palabra $i',
              'cat': 'things',
            },
        ];
        var clock = 1000;
        await tester.pumpWidget(app(clock: () => clock, words: words));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('vocab-start')));
        await tester.pumpAndSettle();
        expect(find.text('1/10'), findsOneWidget);
        for (var i = 0; i < 10; i++) {
          final shown = tester
              .widget<Text>(find.byKey(const Key('vocab-word')))
              .data!;
          final word = words.firstWhere((w) => w['en'] == shown);
          clock += 1000;
          await tester.tap(find.byKey(Key('vocab-option-${word['ru']}')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 610));
          await tester.pump();
        }
        expect(
          find.text(L.t('levelDone').replaceAll('{n}', '1')),
          findsOneWidget,
        );
        expect(find.text('${L.t('sdkNextLevel')} · 2'), findsOneWidget);
        expect(sent, hasLength(1));
        expect(sent.single['score'], 10);
        if (auto) {
          await tester.pump(const Duration(milliseconds: 1400));
          expect(find.byKey(const Key('level-result')), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 150));
        } else {
          await tester.tap(find.byKey(const Key('level-result-next')));
          // A second tap racing the first cannot record another result.
          await tester.tap(find.byKey(const Key('level-result-next')));
        }
        await tester.pumpAndSettle();
        expect(find.text('1/2'), findsOneWidget);
        if (dual) {
          expect(find.byKey(const Key('vocab-word-second')), findsOneWidget);
          expect(sent.single['details']['target_lang'], 'en+es');
        }
        expect(find.byKey(const Key('level-result')), findsNothing);
        expect(state.get(SharedState.levelKey('vocab_srs', state.activeProfile)), '2');
        expect(sent, hasLength(1));
      },
      skip: languageLearningPilot, // Tests a legacy ten-new-card queue rather than the learning budget.
    );
  }

  testWidgets('🔴 базовый язык берётся у веб-стороны, а не зашит в код', (
    tester,
  ) async {
    // Английский интерфейс: колода обязана собраться на ПАРУ en→es, а не ru→es.
    SharedPreferences.setMockInitialValues({'language': 'en'});
    state = await SharedState.open();
    if (languageLearningPilot) {
      await LearningStore(state, now: DateTime.now).setStart('es', 0);
    }
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();

    clock += 1000;
    final shown = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final entry = vocab.firstWhere((w) => w['es'] == shown);
    await tester.tap(find.byKey(Key('vocab-option-${entry['en']}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(deck.data.keys, contains(deckKeyFor('en', 'es')));
    expect(deck.data.keys, isNot(contains(deckKeyFor('ru', 'es'))));
  });

  testWidgets('выбор языка — одна выпадающая строка, а не сетка кнопок', (
    tester,
  ) async {
    await tester.pumpWidget(app(clock: () => 1000));
    await tester.pumpAndSettle();
    // Замер 17.09.2026 по веб-версии: сетка из 11 кнопок занимала 277 px и
    // уводила экран настроек на полтора экрана вниз (задача a0ae517f).
    final study = find.byKey(const Key('vocab-lang'));
    final translation = find.byKey(const Key('vocab-anchor'));
    await showSetting(tester, study);
    expect(
      find.descendant(
        of: study,
        matching: find.byType(DropdownButtonFormField<String>),
      ),
      findsOneWidget,
    );
    if (languageLearningPilot) {
      await showSetting(tester, translation);
      expect(
        find.descendant(
          of: translation,
          matching: find.byType(DropdownButtonFormField<String>),
        ),
        findsOneWidget,
      );
    } else {
      expect(translation, findsNothing);
    }
  });

  testWidgets(
    '🔴 печать: опечатка не пускает дальше, но в ошибки сессии не идёт',
    (tester) async {
      var clock = 1000;
      await tester.pumpWidget(app(clock: () => clock));
      await tester.pumpAndSettle();

      // Третье направление: ответ печатается целиком.
      await showSetting(tester, find.byKey(const Key('vocab-dir-typing')));
      await tester.tap(find.byKey(const Key('vocab-dir-typing')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();

      // Показано РОДНОЕ слово, набрать надо изучаемое (пара ru→en).
      final shown = tester
          .widget<Text>(find.byKey(const Key('vocab-word')))
          .data!;
      final entry = vocab.firstWhere((w) => w['ru'] == shown);
      final word = entry['en']!;
      final input = find.byKey(const Key('vocab-typing-input'));
      expect(find.byKey(const Key('vocab-speak-first')), findsNothing);
      expect(find.byKey(const Key('vocab-ipa-first')), findsNothing);
      expect(input, findsOneWidget, reason: 'поле набора вместо вариантов');
      expect(find.byKey(Key('vocab-option-${entry['ru']}')), findsNothing);

      // Опечатка на первом же символе: курсор обязан СТОЯТЬ.
      await tester.enterText(input, 'ы');
      await tester.pump();
      expect(find.byKey(const Key('vocab-char-0')), findsOneWidget);

      // Дальше набираем слово целиком.
      for (final ch in word.split('')) {
        clock += 200;
        await tester.enterText(input, ch);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Слово набрано → ответ верный, карточка оценена. Опечатка была, значит
      // «good» (интервал 1 день), а не «easy» (3 дня).
      expect(
        stateOf('v:${entry['en']}')!.intervalDays,
        1,
        reason: 'опечатка снимает easy',
      );
      // И в ошибки сессии опечатка НЕ пошла: счётчик ошибок остался нулём.
      expect(find.text('1'), findsWidgets);
      expect(find.byKey(const Key('vocab-checked-word')), findsOneWidget);
      expect(find.byKey(const Key('vocab-speak-first')), findsOneWidget);
      expect(find.byKey(const Key('vocab-ipa-first')), findsOneWidget);
      await tester.tap(find.byKey(const Key('vocab-next-card')));
      await tester.pumpAndSettle();
      expect(find.text('2/5'), findsOneWidget);
      expect(find.byKey(const Key('vocab-speak-first')), findsNothing);
    },
    skip: languageLearningPilot,
  );

  testWidgets('печать без опечаток идёт как easy', (tester) async {
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();
    await showSetting(tester, find.byKey(const Key('vocab-dir-typing')));
    await tester.tap(find.byKey(const Key('vocab-dir-typing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();

    final shown = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final entry = vocab.firstWhere((w) => w['ru'] == shown);
    final input = find.byKey(const Key('vocab-typing-input'));
    for (final ch in entry['en']!.split('')) {
      clock += 100;
      await tester.enterText(input, ch);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(
      stateOf('v:${entry['en']}')!.intervalDays,
      3,
      reason: 'чисто и быстро → easy',
    );
  }, skip: languageLearningPilot);

  /// Родное слово по показанному: в узнавании на карточке изучаемое (en или es),
  /// ответ — русское, и оно у обоих языков одно.
  Map<String, String> entryByShown(String shown) =>
      vocab.firstWhere((w) => w['en'] == shown || w['es'] == shown);

  Future<void> answerRight(WidgetTester tester, void Function() tick) async {
    final shown = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    tick();
    await tester.tap(
      find.byKey(Key('vocab-option-${entryByShown(shown)['ru']}')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'SRS retains the result of a lesson but shows no personal victory',
    (tester) async {
      addTearDown(LessonUsed.reset);
      await tester.pumpWidget(app(clock: () => 1000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();
      LessonUsed.mark();
      for (var i = 0; i < vocab.length; i++) {
        await answerRight(tester, () {});
      }
      expect(
        tester.widget<LevelResult>(find.byType(LevelResult)).report,
        isNotNull,
      );
      expect(find.text(L.f('levelDone', {'n': '1'})), findsNothing);
      expect(state.get(SharedState.levelKey('vocab_srs', state.activeProfile)), isNot('2'));
      expect(state.get('psygames_vocab_srs_stars_nzt48'), isNull);
    },
  );

  String expectBilingualQuestion(WidgetTester tester) {
    final english = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final spanish = tester
        .widget<Text>(find.byKey(const Key('vocab-word-second')))
        .data!;
    final entry = entryByShown(english);
    expect(entry['en'], english);
    expect(entry['es'], spanish);
    expect(find.byKey(const Key('vocab-lang-first')), findsOneWidget);
    expect(find.byKey(const Key('vocab-lang-second')), findsOneWidget);
    final answers = tester
        .widgetList(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('vocab-option-'),
          ),
        )
        .map((w) => (w.key! as ValueKey<String>).value.substring(13))
        .toSet();
    expect(answers, hasLength(4));
    expect(answers, contains(entry['ru']));
    expect(vocab.map((word) => word['ru']), containsAll(answers));
    return english;
  }

  testWidgets('🔴 шаг языковой зарядки: два языка одновременно и две колоды', (
    tester,
  ) async {
    GamePreset.set({
      'wu': '1',
      'targetLang': 'en',
      'bilingual': '1',
      'lang2': 'es',
    });
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('vocab-start')),
      findsNothing,
      reason: 'автостарт шага зарядки',
    );
    expect(find.text(pairPill('en', ['en', 'es'])), findsOneWidget);

    final played = <String>{};
    while (find.byKey(const Key('vocab-word')).evaluate().isNotEmpty) {
      final id = 'v:${expectBilingualQuestion(tester)}';
      expect(played.add(id), isTrue, reason: 'one question per concept');
      await answerRight(tester, () => clock += 1000);
      expect(
        stateOf(id)?.reps == 1 || stateOf(id, target: 'es')?.reps == 1,
        isTrue,
      );
    }
    final progress = LearningStore(state, now: DateTime.now);
    expect(played.length, inInclusiveRange(3, 5));
    if (languageLearningPilot) {
      expect(progress.read('en').words, hasLength(3));
      expect(progress.read('es').words, hasLength(2));
    } else {
      expect(played, hasLength(5));
      for (final id in played) {
        expect(stateOf(id)?.reps, 1);
        expect(stateOf(id, target: 'es')?.reps, 1);
      }
    }
  });

  testWidgets(
    'paired recognition uses the chosen base and preserves future reviews',
    (tester) async {
      final progress = LearningStore(state, now: DateTime.now);
      await state.set(learningAnchorKey(state), 'ru');
      await (await SharedPreferences.getInstance()).setString('language', 'en');
      expect(state.language, 'en');
      final future = jsonEncode({
        'states': {
          for (final word in vocab)
            'v:${word['en']}': CardState(reps: 2, dueAt: 300000).toJson(),
        },
      });
      final englishDeck = deckKeyFor('ru', 'en');
      final spanishDeck = deckKeyFor('ru', 'es');
      // Only Spanish is due to be practiced; English is still shown first.
      await progress.decks.write(englishDeck, future);
      GamePreset.set({
        'wu': '1',
        'targetLang': 'en',
        'bilingual': '1',
        'lang2': 'es',
      });
      var clock = 1000;
      await tester.pumpWidget(app(clock: () => clock, useLearningDecks: true));
      await tester.pumpAndSettle();

      final english = expectBilingualQuestion(tester);
      final studyId = studyCardId('ru', 'v:$english');
      await answerRight(tester, () => clock += 1000);
      expect(await progress.decks.read(englishDeck), future);
      final spanish = jsonDecode((await progress.decks.read(spanishDeck))!);
      expect(spanish['states']['v:$english']['reps'], 1);
      expect(progress.read('es').words[studyId], isNotNull);
      expect(progress.read('en').words[studyId], isNull);
      expectBilingualQuestion(tester);
    },
    skip: !languageLearningPilot,
  );

  testWidgets(
    '🔴 совмещённая партия шлёт один отчёт без выдуманных переключений',
    (tester) async {
      final sent = <Map<String, dynamic>>[];
      SessionReport.sink = (json) async =>
          sent.add(jsonDecode(json) as Map<String, dynamic>);
      GamePreset.set({
        'auto': '1',
        'targetLang': 'en',
        'bilingual': '1',
        'lang2': 'es',
      });
      var clock = 1000;
      await tester.pumpWidget(app(clock: () => clock));
      await tester.pumpAndSettle();

      var questions = 0;
      while (find.byKey(const Key('vocab-word')).evaluate().isNotEmpty) {
        expect(++questions, lessThanOrEqualTo(5));
        expectBilingualQuestion(tester);
        await answerRight(tester, () => clock += 1000);
      }
      expect(
        find.text(L.t('levelDone').replaceAll('{n}', '1')),
        findsOneWidget,
      );

      expect(sent, hasLength(1), reason: 'одна партия — один отчёт');
      final r = sent.single;
      expect(r['game_type'], 'vocab_srs');
      expect(r['score'], questions);
      expect(r['errors'], 0);
      expect(r['difficulty'], 'ru→en');
      expect(r['mode'], 'recognize');
      final d = r['details'] as Map<String, dynamic>;
      expect(d['target_lang'], 'en+es');
      expect(d['cards_total'], questions);
      expect(d['new_learned'], questions);
      expect(d['lang_switches'], 0);
      expect(d.containsKey('passed'), isFalse);
    },
  );

  testWidgets('без билингво отчёт одноязычный и без счёта смен', (
    tester,
  ) async {
    final sent = <Map<String, dynamic>>[];
    SessionReport.sink = (json) async =>
        sent.add(jsonDecode(json) as Map<String, dynamic>);
    var clock = 1000;
    await tester.pumpWidget(app(clock: () => clock));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i += 1) {
      await answerRight(tester, () => clock += 1000);
    }
    final d = sent.single['details'] as Map<String, dynamic>;
    expect(d['target_lang'], 'en');
    expect(d.containsKey('lang_switches'), isFalse);
  });

  testWidgets('переключатель билингво показывает выбор второго языка', (
    tester,
  ) async {
    await tester.pumpWidget(app(clock: () => 1000));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vocab-lang2')), findsNothing);
    final toggle = find.byKey(const Key('vocab-bilingual'));
    await showSetting(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('English + Español → Русский'), findsOneWidget);
    final second = find.byKey(const Key('vocab-lang2'));
    await showSetting(tester, second);
    expect(second.hitTestable(), findsOneWidget);
  });

  testWidgets('shared settings keep both languages, mode and limit across profiles', (
    tester,
  ) async {
    final key = SharedState.gamePreferenceKey('vocab_srs_settings');
    final prefs = await SharedPreferences.getInstance();
    final words = [
      for (final item in vocab) {...item, 'de': item['en']!.toUpperCase()},
    ];
    Future<void> open() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app(clock: () => 1000, words: words));
      await tester.pumpAndSettle();
    }

    bool bilingual() => tester
        .widget<SwitchListTile>(find.byKey(const Key('vocab-bilingual')))
        .value;
    bool selected(String id) =>
        tester.widget<ChoiceChip>(find.byKey(Key(id))).selected;
    String? selectedLang(String field) => tester
        .widget<DropdownButtonFormField<String>>(
          find.descendant(
            of: find.byKey(Key(field)),
            matching: find.byType(DropdownButtonFormField<String>),
          ),
        )
        .initialValue;
    Future<void> pick(String field, String lang) async {
      final target = find.byKey(Key(field));
      await showSetting(tester, target);
      await tester.tap(target);
      await tester.pumpAndSettle();
      final option = find.byKey(Key('$field-$lang')).last;
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      final row = find
          .ancestor(of: option, matching: find.byType(InkWell))
          .first;
      expect(row.hitTestable(), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await open();
    await pick('vocab-lang', 'es');
    // Сначала выбираем припоминание без билингво — оно должно сохраниться.
    await showSetting(tester, find.byKey(const Key('vocab-dir-recall')));
    await tester.tap(find.byKey(const Key('vocab-dir-recall')));
    await tester.pumpAndSettle();
    await showSetting(tester, find.byKey(const Key('vocab-bilingual')));
    await tester.tap(find.byKey(const Key('vocab-bilingual')));
    await tester.pumpAndSettle();
    // Билингво работает только в режиме узнавания (№447).
    await pick('vocab-lang2', 'de');
    if (!languageLearningPilot) {
      await showSetting(tester, find.byKey(const Key('vocab-limit-20')));
      await tester.tap(find.byKey(const Key('vocab-limit-20')));
    }
    final persisted = prefs.getString(key);
    expect(persisted, isNotNull);
    expect(
      state.snapshot()[key],
      persisted,
      reason: 'shared settings survive restart and profile switches',
    );
    expect(deck.data, isEmpty);

    await prefs.reload();
    await open();
    await showSetting(tester, find.byKey(const Key('vocab-lang')));
    expect(selectedLang('vocab-lang'), 'es');
    await showSetting(tester, find.byKey(const Key('vocab-bilingual')));
    expect(bilingual(), isTrue);
    await showSetting(tester, find.byKey(const Key('vocab-lang2')));
    expect(selectedLang('vocab-lang2'), 'de');
    if (!languageLearningPilot) {
      await showSetting(tester, find.byKey(const Key('vocab-limit-20')));
      expect(selected('vocab-limit-20'), isTrue);
    }
    // При включённом билингво направление всегда узнавание, а выбор
    // направления скрыт (№447).
    expect(find.byKey(const Key('vocab-dir-recognize')), findsNothing);
    expect(find.byKey(const Key('vocab-dir-recall')), findsNothing);
    expect(find.byKey(const Key('vocab-dir-typing')), findsNothing);
    await showSetting(tester, find.text(L.t('srsRecognize')));
    expect(find.text(L.t('srsRecognize')), findsOneWidget);

    GamePreset.set({
      'wu': '1',
      'targetLang': 'en',
      'lang2': 'es',
      'newLimit': '5',
      'bilingual': '1',
    });
    await open();
    expectBilingualQuestion(tester);
    expect(prefs.getString(key), persisted);

    // A playlist may explicitly turn bilingual off for one round.
    // Reopening from the catalog must still restore the user's on setting.
    GamePreset.set({'wu': '1', 'targetLang': 'en', 'bilingual': '0'});
    await open();
    expect(find.byKey(const Key('vocab-word')), findsOneWidget);
    expect(find.byKey(const Key('vocab-word-second')), findsNothing);
    expect(prefs.getString(key), persisted);

    GamePreset.clear();
    await open();
    final toggle = find.byKey(const Key('vocab-bilingual'));
    await showSetting(tester, find.byKey(const Key('vocab-lang')));
    expect(selectedLang('vocab-lang'), 'es');
    await showSetting(tester, toggle);
    expect(bilingual(), isTrue);
    await showSetting(tester, find.byKey(const Key('vocab-lang2')));
    expect(selectedLang('vocab-lang2'), 'de');

    await showSetting(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await open();
    await showSetting(tester, toggle);
    expect(bilingual(), isFalse);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await showSetting(tester, find.byKey(const Key('vocab-lang2')));
    expect(
      selectedLang('vocab-lang2'),
      'de',
      reason: 'keeps the second language while off',
    );

    await state.set('psygames_active_profile', 'free');
    await open();
    await showSetting(tester, find.byKey(const Key('vocab-lang')));
    expect(selectedLang('vocab-lang'), 'es');
    await showSetting(tester, toggle);
    expect(bilingual(), isTrue);
    if (!languageLearningPilot) {
      await showSetting(tester, find.byKey(const Key('vocab-limit-20')));
      expect(selected('vocab-limit-20'), isTrue);
    }
    await showSetting(tester, find.byKey(const Key('vocab-lang2')));
    expect(selectedLang('vocab-lang2'), 'de');
    expect(find.byKey(const Key('vocab-dir-recognize')), findsNothing);
  });

  testWidgets(
    'сохранённое припоминание после reopen запускает билингво как узнавание',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        SharedState.gamePreferenceKey('vocab_srs_settings'),
        jsonEncode({
          'targetLang': 'en',
          'lang2': 'es',
          bilingualKey: true,
          'direction': 'recall',
        }),
      );
      await tester.pumpWidget(app(clock: () => 1000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();
      expectBilingualQuestion(tester);
    },
  );

  testWidgets('избранное SRS сохраняет текущие настройки двух языков', (
    tester,
  ) async {
    final owner = Object();
    PetHost.bind(
      owner,
      state,
      'http://127.0.0.1:1',
      const AlwaysStoppedAnimation<int>(0),
    );
    GameRules.currentRoute = '/games/vocab-srs';
    state.set('psygames_rules_seen_/games/vocab-srs', '1');
    addTearDown(() {
      PetHost.unbind(owner);
      GameRules.currentRoute = null;
    });
    await tester.pumpWidget(app(clock: () => 1000));
    await tester.pumpAndSettle();
    final bilingual = find.byKey(const Key('vocab-bilingual'));
    await showSetting(tester, bilingual);
    await tester.tap(bilingual);
    await tester.pumpAndSettle();
    final favorite = find.byKey(const Key('game-favorite'));
    expect(favorite, findsOneWidget);
    await tester.tap(favorite);
    await tester.pumpAndSettle();
    expect(FavoritesStore(state).load().single.params, {
      'targetLang': 'en',
      'lang2': 'es',
      'bilingual': '1',
      'direction': 'recognize',
      'newLimit': '10',
      'auto': '1',
    });
  });

  testWidgets(
    '🔴 билингво из каталога с сохранённым припоминанием всё равно узнавание (№447)',
    (tester) async {
      await tester.pumpWidget(app(clock: () => 1000));
      await tester.pumpAndSettle();
      await showSetting(tester, find.byKey(const Key('vocab-dir-recall')));
      await tester.tap(find.byKey(const Key('vocab-dir-recall')));
      await tester.pumpAndSettle();
      await showSetting(tester, find.byKey(const Key('vocab-bilingual')));
      await tester.tap(find.byKey(const Key('vocab-bilingual')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();
      expectBilingualQuestion(tester);
      // Ответ на родном языке; после него — автопереход к следующей карточке.
      await answerRight(tester, () {});
      expect(find.text('2/5'), findsOneWidget);
    },
  );

  testWidgets(
    'bilingual sound is routed by word language; IPA remains without sound',
    (tester) async {
      final backend = _VoiceProbe();
      var sound = true;
      final voice = VoiceLayer(backend: backend, soundOn: () => sound);
      GamePreset.set({
        'auto': '1',
        'targetLang': 'en',
        'lang2': 'es',
        'bilingual': '1',
      });
      await tester.pumpWidget(app(clock: () => 1000, voice: voice));
      await tester.pumpAndSettle();
      final en = tester.widget<Text>(find.byKey(const Key('vocab-word'))).data!;
      final es = tester
          .widget<Text>(find.byKey(const Key('vocab-word-second')))
          .data!;
      final speakEn = find.byKey(const Key('vocab-speak-first'));
      final speakEs = find.byKey(const Key('vocab-speak-second'));
      expect(find.byKey(const Key('vocab-ipa-first')), findsOneWidget);
      expect(find.byKey(const Key('vocab-ipa-second')), findsOneWidget);
      await tester.tap(speakEn);
      await tester.pumpAndSettle();
      await tester.tap(speakEs);
      await tester.pumpAndSettle();
      expect(backend.words, [(en, 'en-US'), (es, 'es-ES')]);

      backend.available = false;
      await tester.tap(speakEs);
      await tester.pumpAndSettle();
      expect(find.text(L.t('srsPronunciationUnavailable')), findsOneWidget);
      expect(find.byKey(const Key('vocab-ipa-second')), findsOneWidget);
      sound = false;
      await tester.tap(speakEn);
      await tester.pumpAndSettle();
      expect(
        backend.words,
        hasLength(2),
        reason: 'no wrong-language system fallback',
      );
      expect(find.text(L.t('voiceSoundOff')), findsOneWidget);
      await answerRight(tester, () {});
      expectBilingualQuestion(tester);
      expect(find.text(L.t('voiceSoundOff')), findsNothing);
      expect(backend.cancels, 0, reason: 'completed audio needs no stop');
    },
  );

  testWidgets(
    'real shared bank brings the new cards to bilingual recognition',
    (tester) async {
      GamePreset.set({'targetLang': 'en', 'lang2': 'es', 'bilingual': '1'});
      await tester.pumpWidget(
        MaterialApp(
          home: VocabSrsScreen(
            state: state,
            clock: () => 1000,
            storeOverride: deck,
            random: () => 0.0,
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (!languageLearningPilot) {
        expect(find.textContaining('/927'), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('vocab-start')));
      await tester.pumpAndSettle();
      final bank = (await tester.runAsync(() async {
        final legacy = await loadWordBank();
        return languageLearningPilot
            ? WordBank(
                core: await loadLearningVocabulary(),
                extension: legacy.extension,
              )
            : legacy;
      }))!;
      final mix = bank.forLanguages({'ru', 'en', 'es'}, interleave: true);
      if (languageLearningPilot) {
        var checked = 0;
        while (find.byKey(const Key('vocab-word')).evaluate().isNotEmpty) {
          expect(++checked, lessThanOrEqualTo(5));
          final english = tester
              .widget<Text>(find.byKey(const Key('vocab-word')))
              .data;
          final spanish = tester
              .widget<Text>(find.byKey(const Key('vocab-word-second')))
              .data;
          final row = mix.firstWhere(
            (word) => word['en'] == english && word['es'] == spanish,
          );
          final options = find.descendant(
            of: find.byKey(const Key('srs-choice-grid')),
            matching: find.byType(FilledButton),
          );
          expect(options.hitTestable(), findsNWidgets(4));
          await tester.tap(find.byKey(Key("vocab-option-${row['ru']}")));
          await tester.pumpAndSettle();
          final en = stateOf('v:$english', target: 'en');
          final es = stateOf('v:$english', target: 'es');
          expect(en?.reps == 1 || es?.reps == 1, isTrue);
        }
        expect(checked, greaterThanOrEqualTo(3));
        return;
      }
      for (final row in mix.take(4)) {
        final english = row['en']!;
        expect(find.text(english), findsOneWidget);
        expect(find.text(row['es']!), findsOneWidget);
        await tester.tap(find.byKey(Key("vocab-option-${row['ru']}")));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 610));
        await tester.pumpAndSettle();
        expect(stateOf('v:$english')?.reps, 1);
        expect(stateOf('v:$english', target: 'es')?.reps, 1);
      }
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'Aurora $brightness: SRS Start is round, fixed and removed in play',
      (tester) async {
        tester.view.physicalSize = const Size(640, 1136);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          app(clock: () => 1000, aurora: brightness, textScale: 2),
        );
        await tester.pumpAndSettle();
        final start = find.byKey(const Key('vocab-start'));
        final face = find.byKey(const Key('game-start-face'));
        final pause = find.byKey(const Key('game-pause'));
        final bilingual = find.byKey(const Key('vocab-bilingual'));
        final bar = find.byKey(const Key('game-bar-aurora'));
        final preview = find.byType(GameSetupPreview);
        expect(preview, findsOneWidget);
        final faceRect = tester.getRect(face);
        expect(faceRect.width, closeTo(faceRect.height, 0.1));
        expect(faceRect.width, inInclusiveRange(48.0, 54.0));
        expect(faceRect.center.dx, greaterThan(tester.getCenter(pause).dx));
        expect(tester.getCenter(pause).dy, closeTo(faceRect.center.dy, 1));
        expect(
          find.descendant(of: bar, matching: find.text(L.t('start'))),
          findsOneWidget,
        );
        await showSetting(tester, bilingual);
        await tester.tap(bilingual);
        await tester.pumpAndSettle();
        // Билингво фиксирует направление «узнавание»; выбор direction скрыт.
        await tester.pumpAndSettle();
        expect(
          tester.getRect(face),
          faceRect,
          reason: 'Start is outside the scrollable settings',
        );
        expect(tester.takeException(), isNull);
        expect(start.hitTestable(), findsOneWidget);
        await tester.tap(face);
        await tester.pumpAndSettle();
        expect(start, findsNothing);
        expect(pause.hitTestable(), findsOneWidget);
        expectBilingualQuestion(tester);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final direction in VocabDirection.values) {
    testWidgets(
      'SRS setup previews the actual next ${direction.name} card and saved progress',
      (tester) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await state.set(SharedState.levelKey('vocab_srs', state.activeProfile), '3');
        await state.set('psygames_vocab_srs_best___shared__', '3');
        await state.set('psygames_vocab_srs_stars___shared__', '{"1":2,"2":3}');
        final before = state.snapshot();
        final reports = <String>[];
        SessionReport.sink = (s) async => reports.add(s);
        GamePreset.set({
          'targetLang': 'en',
          'lang2': 'es',
          'bilingual': '1',
          'direction': direction.name,
        });
        await tester.pumpWidget(
          app(
            clock: () => DateTime(2026, 12, 3, 10).millisecondsSinceEpoch,
            aurora: Brightness.light,
            useLearningDecks: languageLearningPilot,
          ),
        );
        await tester.pumpAndSettle();
        final preview = find.byType(GameSetupPreview);
        final trail = find.byKey(const Key('setup-level-trail'));
        expect(tester.widget<GameSetupPreview>(preview).art, isNull);
        expect(
          tester.getBottomLeft(preview).dy,
          lessThan(tester.getTopLeft(trail).dy),
        );
        expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
        expect(find.byKey(const Key('setup-level-stars-2')), findsOneWidget);
        final completedNode = find.byKey(const Key('level-node-2'));
        expect(tester.widget<GestureDetector>(completedNode).onTap, isNull);
        expect(find.byKey(const Key('vocab-word')), findsNothing);
        expect(find.byKey(const Key('srs-choice-grid')), findsNothing);
        expect(reports, isEmpty);
        expect(deck.data, isEmpty);
        expect(
          state.snapshot(),
          before,
          reason: 'setup cannot spend slots or change decks',
        );
        final shown = tester
            .widget<Text>(find.byKey(const Key('vocab-setup-word')))
            .data;
        final secondary = find.byKey(const Key('vocab-setup-word-second'));
        final paired = direction == VocabDirection.recognize;
        expect(secondary, paired ? findsOneWidget : findsNothing);
        final pairedWord = paired ? tester.widget<Text>(secondary).data : null;
        await tester.tap(find.byKey(const Key('vocab-start')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const Key('vocab-word'))).data,
          shown,
        );
        if (paired) {
          expect(
            tester
                .widget<Text>(find.byKey(const Key('vocab-word-second')))
                .data,
            pairedWord,
          );
        }
        expect(preview, findsNothing);
        expect(trail, findsNothing);
        expect(reports, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'autoplay remembers one or both languages, stays quiet in workouts',
    (tester) async {
      final backend = _VoiceProbe();
      final voice = VoiceLayer(backend: backend, soundOn: () => true);
      Future<void> reopen() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(app(clock: () => 1000, voice: voice));
        await tester.pumpAndSettle();
      }

      Future<void> tap(String key) async {
        final control = find.byKey(Key(key));
        await showSetting(tester, control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      String word(String key) =>
          tester.widget<Text>(find.byKey(Key(key))).data!;
      await reopen();
      await showSetting(tester, find.byKey(const Key('vocab-auto-pronounce')));
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const Key('vocab-auto-pronounce')),
            )
            .value,
        isFalse,
      );
      await tap('vocab-bilingual');
      await tap('vocab-auto-pronounce');
      await reopen();
      await showSetting(
        tester,
        find.byKey(const Key('vocab-pronounce-primary')),
      );
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const Key('vocab-pronounce-primary')),
            )
            .selected,
        isTrue,
      );
      await tap('vocab-start');
      expect(backend.words, [(word('vocab-word'), 'en-US')]);

      await reopen();
      await tap('vocab-pronounce-both');
      await reopen();
      await showSetting(tester, find.byKey(const Key('vocab-pronounce-both')));
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('vocab-pronounce-both')))
            .selected,
        isTrue,
      );
      backend.words.clear();
      await tap('vocab-start');
      for (var i = 0; i < 3; i++) {
        if (i > 0) await answerRight(tester, () {});
        expect(backend.words.skip(2 * i), [
          (word('vocab-word'), 'en-US'),
          (word('vocab-word-second'), 'es-ES'),
        ]);
      }

      backend.words.clear();
      GamePreset.set({'targetLang': 'en', 'lang2': 'es', 'bilingual': '1'});
      await reopen();
      await tap('vocab-start');
      expect(backend.words, [
        (word('vocab-word'), 'en-US'),
        (word('vocab-word-second'), 'es-ES'),
      ]);

      backend.words.clear();
      GamePreset.set({'wu': '1', 'quiet': '1', 'bilingual': '1'});
      await reopen();
      expect(find.byKey(const Key('vocab-start')), findsNothing);
      expectBilingualQuestion(tester);
      expect(backend.words, isEmpty);
      GamePreset.clear();
      await reopen();
      await showSetting(tester, find.byKey(const Key('vocab-pronounce-both')));
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('vocab-pronounce-both')))
            .selected,
        isTrue,
      );
    },
  );

  testWidgets('recall reveals pronunciation only after grading', (
    tester,
  ) async {
    final backend = _VoiceProbe();
    await tester.pumpWidget(
      app(
        clock: () => 1000,
        voice: VoiceLayer(backend: backend, soundOn: () => true),
      ),
    );
    await tester.pumpAndSettle();
    await showSetting(tester, find.byKey(const Key('vocab-auto-pronounce')));
    await tester.tap(find.byKey(const Key('vocab-auto-pronounce')));
    await tester.pumpAndSettle();
    await showSetting(tester, find.byKey(const Key('vocab-dir-recall')));
    await tester.tap(find.byKey(const Key('vocab-dir-recall')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vocab-start')));
    await tester.pumpAndSettle();
    final shown = tester
        .widget<Text>(find.byKey(const Key('vocab-word')))
        .data!;
    final word = vocab.firstWhere((w) => w['ru'] == shown)['en']!;
    expect(find.byKey(const Key('vocab-speak-first')), findsNothing);
    expect(find.byKey(const Key('vocab-ipa-first')), findsNothing);
    expect(backend.words, isEmpty);
    await tester.tap(find.byKey(Key('vocab-option-$word')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 610));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('vocab-checked-word'))).data,
      word,
    );
    expect(find.byKey(const Key('vocab-speak-first')), findsOneWidget);
    expect(backend.words, [(word, 'en-US')]);
    await tester.tap(find.byKey(const Key('vocab-next-card')));
    await tester.pumpAndSettle();
    expect(find.text('2/5'), findsOneWidget);
    expect(find.byKey(const Key('vocab-speak-first')), findsNothing);
    expect(backend.words, [
      (word, 'en-US'),
    ], reason: 'The next hidden answer is not read.');
  });

  testWidgets(
    '🔴 разбор открывается ДО партии и показывает слово из колоды этой пары',
    (tester) async {
      final backend = _VoiceProbe();
      await tester.pumpWidget(
        app(
          clock: () => 1000,
          voice: VoiceLayer(backend: backend, soundOn: () => true),
        ),
      );
      await tester.pumpAndSettle();
      // Партия не начата — кнопка разбора уже есть.
      expect(find.byKey(const Key('vocab-start')), findsOneWidget);
      await tester.tap(find.byKey(const Key('game-lesson')));
      await tester.pumpAndSettle();
      // Пример — первое слово словаря для пары ru→en, а не выдуманное: house → дом.
      expect(find.text('house'), findsWidgets);
      expect(find.textContaining('дом'), findsWidgets);
      final listen = find.byKey(const Key('demo-listen'));
      expect(
        backend.words,
        isEmpty,
        reason: 'help does not play automatically',
      );
      await tester.tap(listen);
      await tester.pumpAndSettle();
      expect(backend.words, [('house', 'en-US')]);
      backend.available = false;
      await tester.tap(listen);
      await tester.pumpAndSettle();
      expect(find.text(L.t('srsPronunciationUnavailable')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _VoiceProbe implements VoiceBackend {
  bool available = true;
  int cancels = 0;
  final words = <(String, String)>[];

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    words.add((text, bcp47));
    return available;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => available;

  @override
  Future<void> cancel() async {
    cancels++;
  }
}

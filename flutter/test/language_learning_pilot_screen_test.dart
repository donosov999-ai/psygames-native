import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cloze/model.dart';
import 'package:psygames_flutter/games/cloze/screen.dart';
import 'package:psygames_flutter/games/languages/json_asset.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_hub_button.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/word_bank.dart';
import 'package:psygames_flutter/games/lexical_decision/screen.dart';
import 'package:psygames_flutter/games/semantic_sort/basket_field.dart';
import 'package:psygames_flutter/games/semantic_sort/basket_model.dart';
import 'package:psygames_flutter/games/semantic_sort/screen.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart' show deckKeyFor;
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _openSrsPlacement(WidgetTester tester) async {
  final choose = find.byKey(const Key('vocab-choose-start'));
  await tester.scrollUntilVisible(
    choose,
    140,
    scrollable: find.descendant(
      of: find.byKey(const Key('vocab-settings-scroll')),
      matching: find.byType(Scrollable),
    ).first,
  );
  await tester.tap(choose.hitTestable());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('one shown word follows the learner across three game screens', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final now = DateTime(2026, 11, 28, 12);
    int clock() => now.millisecondsSinceEpoch;
    final store = LearningStore(state, now: () => now);
    const words = [
      {'en': 'water', 'es': 'agua', 'ru': 'вода', 'cat': 'food'},
      {'en': 'bread', 'es': 'pan', 'ru': 'хлеб', 'cat': 'food'},
      {'en': 'apple', 'es': 'manzana', 'ru': 'яблоко', 'cat': 'food'},
      {'en': 'cat', 'es': 'gato', 'ru': 'кот', 'cat': 'animals'},
      {'en': 'dog', 'es': 'perro', 'ru': 'собака', 'cat': 'animals'},
      {'en': 'horse', 'es': 'caballo', 'ru': 'лошадь', 'cat': 'animals'},
    ];

    void preset() => GamePreset.set({'targetLang': 'es', 'auto': '1'});
    addTearDown(GamePreset.clear);
    preset();
    await tester.pumpWidget(
      MaterialApp(
        home: SemanticSortScreen(
          state: state,
          initialMode: SemanticPlayMode.single,
          clock: clock,
          vocabOverride: words,
          distractorsOverride: const {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final stimulus = tester
        .widget<Text>(find.byKey(const Key('semantic-word')))
        .data!;
    final entry = words.singleWhere((row) => row['es'] == stimulus);
    final id = vocabularyId(entry)!;
    expect(store.read('es').words.keys, [id]);

    await tester.pumpWidget(const SizedBox());
    preset();
    await tester.pumpWidget(
      MaterialApp(
        home: VocabSrsScreen(state: state, clock: clock, vocabOverride: words),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('vocab-word'))).data,
      stimulus,
    );
    await tester.tap(find.byKey(Key('vocab-option-${entry['ru']}')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(store.read('es').words[id]!.recognized, isTrue);

    await tester.pumpWidget(const SizedBox());
    final before = store.read('es').availableNew(now);
    preset();
    await tester.pumpWidget(
      MaterialApp(
        home: ClozeScreen(
          state: state,
          clock: clock,
          vocabOverride: words,
          phrasesOverride: {
            'es': [ClozePhrase('Aquí hay ___.', entry['en']!)],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aquí hay ___.'), findsOneWidget);
    expect(store.read('es').availableNew(now), before);
    await tester.tap(find.byKey(Key('cloze-option-$stimulus')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(store.read('es').words[id]!.recognized, isTrue);
    expect(store.read('en').words, isEmpty);
  }, skip: !languageLearningPilot);

  testWidgets('SRS counts recall only from submitted text, never from reveal', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    var now = DateTime(2026, 11, 28, 12);
    final store = LearningStore(state, now: () => now);
    const input = Key('vocab-recall-input');
    addTearDown(GamePreset.clear);

    Future<void> start({bool due = true}) async {
      GamePreset.set({'targetLang': 'ja', 'direction': 'typing', 'auto': '1'});
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: VocabSrsScreen(
            state: state,
            clock: () => now.millisecondsSinceEpoch,
            vocabOverride: const [
              {'en': 'library', 'ru': 'библиотека', 'ja': '図書館'},
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('図書館'), findsNothing);
      expect(find.byKey(input), due ? findsOneWidget : findsNothing);
    }

    Future<void> finish() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }

    await start();
    await tester.tap(find.text('Не помню'));
    await tester.pump();
    expect(find.text('図書館'), findsOneWidget);
    await finish();
    expect(store.read('ja').words['v:library']!.recallDays, isEmpty);

    for (var day = 0; day < 2; day++) {
      await start();
      await tester.enterText(find.byKey(input), '図書館');
      await tester.tap(find.text('Проверить'));
      await finish();
      final card = store.read('ja').words['v:library']!;
      expect(card.recallDays, hasLength(day + 1));
      expect(card.mastered, day == 1);
      if (day == 0) {
        final deck = jsonDecode(store.readDeck('ru', 'ja')!) as Map;
        final dueAt = deck['states']['v:library']['dueAt'] as int;
        now = now.add(const Duration(days: 1));
        await start(due: false);
        now = DateTime.fromMillisecondsSinceEpoch(dueAt);
      }
    }
  }, skip: !languageLearningPilot);

  testWidgets('SRS upgrade keeps a due card outside the new curriculum', (
    tester,
  ) async {
    final legacyBank = (await tester.runAsync(loadWordBank))!;
    final course = (await tester.runAsync(loadLearningVocabulary))!;
    final curriculum = {for (final word in course) word['en']};
    final old = legacyBank.extension.firstWhere(
      (word) => !curriculum.contains(word['en']) && word['en'] != word['ru'],
    );
    final now = DateTime(2026, 11, 29, 12);
    final key = deckKeyFor('ru', 'en');
    final saved = jsonEncode({
      'states': {
        'v:${old['en']}': {
          'reps': 2,
          'intervalDays': 3,
          'dueAt': now.millisecondsSinceEpoch - 10000,
        },
      },
      'custom': [
        {'id': 'custom:old', 'base': 'моё слово', 'target': 'my own word'},
      ],
    });
    SharedPreferences.setMockInitialValues({'language': 'ru', key: saved});
    final state = await SharedState.open();
    await L.load('ru');
    GamePreset.set({'targetLang': 'en', 'auto': '1'});
    addTearDown(GamePreset.clear);
    await tester.pumpWidget(
      MaterialApp(
        home: VocabSrsScreen(
          state: state,
          clock: () => now.millisecondsSinceEpoch,
          random: () => 0,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final word = find.byKey(const Key('vocab-word'));
    expect(tester.widget<Text>(word).data, old['en']);
    await tester.tap(find.byKey(Key("vocab-option-${old['ru']}")));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final store = LearningStore(state, now: () => now);
    final upgraded = jsonDecode(store.readDeck('ru', 'en')!) as Map;
    expect(upgraded['states']['v:${old['en']}']['reps'], 3);
    expect(upgraded['custom'], (jsonDecode(saved) as Map)['custom']);
    expect(
      state.get(key),
      saved,
      reason: 'legacy data is retained for rollback',
    );
  }, skip: !languageLearningPilot);

  testWidgets('manual start choice can change without clearing learned words', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    GamePreset.set({'targetLang': 'es'});
    addTearDown(GamePreset.clear);
    final now = DateTime(2026, 11, 28, 12);
    final profile = LearningStore(state, now: () => now);
    await profile.show((lang: 'es', id: 'v:water'));
    await tester.pumpWidget(
      MaterialApp(
        home: VocabSrsScreen(
          state: state,
          clock: () => now.millisecondsSinceEpoch,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openSrsPlacement(tester);
    expect(find.text('Средний'), findsOneWidget);
    expect(find.text('Выше среднего'), findsOneWidget);
    expect(find.textContaining('До 500 слов и выражений'), findsOneWidget);
    expect(find.textContaining('До 1000 слов и выражений'), findsOneWidget);
    expect(find.textContaining('До 1350 слов и выражений'), findsOneWidget);
    expect(find.textContaining('До 1500 слов и выражений'), findsOneWidget);
    await tester.tap(find.text('Базовый'));
    await tester.pumpAndSettle();
    expect(profile.read('es').startGroup, 1);
    expect(profile.read('es').words.keys, ['v:water']);
    await _openSrsPlacement(tester);
    await tester.tap(find.text('Начальный'));
    await tester.pumpAndSettle();
    expect(profile.read('es').startGroup, 0);
    expect(profile.read('es').words.keys, ['v:water']);
  }, skip: !languageLearningPilot);

  testWidgets('typed OpenVLT reports scores and allows manual selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    GamePreset.set({'targetLang': 'en'});
    addTearDown(GamePreset.clear);
    final store = LearningStore(state, now: DateTime.now);
    await tester.pumpWidget(MaterialApp(home: VocabSrsScreen(state: state)));
    await tester.pumpAndSettle();
    await _openSrsPlacement(tester);
    final otherTests = find.text('Другие словарные тесты');
    await tester.ensureVisible(otherTests);
    await tester.tap(otherTests);
    await tester.pumpAndSettle();
    expect(find.text('OpenVLT на сайте авторов'), findsNothing);
    expect(find.text('ITT Leipzig'), findsNothing);
    expect(find.text('LexTALE · GitHub Pages'), findsNothing);
    expect(find.text('Распознавание слов'), findsOneWidget);
    final start = find.text('Вписать слова по материалам OpenVLT');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('По материалам OpenVLT'), findsOneWidget);
    final material =
        await loadJsonAsset('assets/vocab/openvlt-context-items.json') as Map;
    final question = tester.widget<Text>(find.textContaining('___')).data!;
    final candidate = (material['items'] as List).cast<Map>().firstWhere(
      (item) => item['sentence'] == question,
    );
    await tester.enterText(
      find.byType(TextFormField),
      candidate['answer'] as String,
    );
    final submit = find.text('Ответить');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    for (var i = 0; i < 7; i++) {
      final skip = find.text('Не знаю');
      await tester.ensureVisible(skip);
      await tester.tap(skip);
      await tester.pumpAndSettle();
    }
    expect(find.text('Верных ответов по группам: 1/8'), findsOneWidget);
    expect(find.textContaining('рекомендовано'), findsNothing);
    expect(store.read('en').startGroup, isNull);
    await tester.tap(find.text('Средний'));
    await tester.pumpAndSettle();
    expect(store.read('en').startGroup, 2);
    expect(store.read('en').words, isEmpty);
  }, skip: !languageLearningPilot);
  testWidgets(
    'hub shows actual words, week recall and independent language progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final now = DateTime.now();
      var sampleTime = now.subtract(const Duration(days: 9));
      final profile = LearningStore(state, now: () => sampleTime);
      await profile.setStart('es', 0);
      await profile.setStart('ja', 2);

      const book = (lang: 'es', id: 'v:book');
      const house = (lang: 'es', id: 'v:house');
      await profile.show(book);
      await profile.show(house);
      await profile.answer(book, WordEvidence.recall, true);
      await profile.answer(house, WordEvidence.recognition, true);
      sampleTime = sampleTime.add(const Duration(days: 1));
      await profile.answer(book, WordEvidence.recall, true);
      sampleTime = now.subtract(const Duration(days: 1));
      await profile.answer(book, WordEvidence.recall, true);
      sampleTime = now;
      await profile.show((lang: 'es', id: 'v:water'));
      await state.set(
        deckKeyFor('ru', 'es'),
        jsonEncode({
          'custom': [
            {
              'id': 'personal',
              'base': 'беседа за столом',
              'target': 'sobremesa',
            },
          ],
        }),
      );
      await profile.show((lang: 'es', id: studyCardId('ru', 'personal')));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: LearningHubButton(state: state)),
        ),
      );
      await tester.tap(find.byKey(const Key('languages-progress')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('learning-progress-es')),
        findsOneWidget,
      );
      expect(
        find.text('Через неделю и позже вспомнили 1 из 1 проверенных слов.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Знакомлюсь'));
      await tester.pumpAndSettle();
      expect(find.text('agua'), findsOneWidget);
      expect(find.text('sobremesa'), findsOneWidget);
      expect(find.text('беседа за столом'), findsOneWidget);

      await tester.tap(find.text('Уверенно вспоминаю'));
      await tester.pumpAndSettle();
      expect(find.text('libro'), findsOneWidget);
      expect(find.text('agua'), findsNothing);

      await tester.tap(find.text('Пора повторить'));
      await tester.pumpAndSettle();
      expect(find.text('casa'), findsOneWidget);
      expect(find.text('libro'), findsNothing);

      await tester.tap(find.byKey(const Key('progress-study-language')));
      await tester.pumpAndSettle();
      final japanese = find.byKey(const Key('progress-study-language-ja'));
      await tester.ensureVisible(japanese.last);
      await tester.tap(japanese.last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('learning-progress-ja')),
        findsOneWidget,
      );
      expect(find.textContaining('Средний'), findsOneWidget);
      expect(find.textContaining('Через неделю и позже'), findsNothing);
      expect(find.text('casa'), findsNothing);
      expect(profile.read('ja').words, isEmpty);
      expect(profile.read('es').words, hasLength(4));
    },
  );

  testWidgets('hub saves a starting set for the chosen language', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final profile = LearningStore(state, now: DateTime.now);
    await profile.setStart('es', 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LearningHubButton(state: state)),
      ),
    );
    expect(find.byKey(const Key('languages-progress')), findsOneWidget);
    final choose = find.byKey(const Key('languages-choose-start'));
    await tester.tap(choose);
    await tester.pumpAndSettle();
    final japanese = find.text('日本語');
    await tester.ensureVisible(japanese);
    await tester.tap(japanese);
    await tester.pumpAndSettle();
    expect(find.text('Проверить словарный запас'), findsOneWidget);
    final upperIntermediate = find.text('Выше среднего');
    await tester.ensureVisible(upperIntermediate);
    await tester.tap(upperIntermediate);
    await tester.pumpAndSettle();
    expect(profile.read('ja').startGroup, 3);
    expect(profile.read('es').startGroup, 1);
    expect(profile.read('ja').words, isEmpty);
  });
  testWidgets('hub changes the translation language and offers Russian study', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final profile = LearningStore(state, now: DateTime.now);
    await profile.setStart('es', 1);
    await profile.show((lang: 'es', id: 'v:water'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LearningHubButton(state: state)),
      ),
    );

    final hub = find.byKey(const Key('languages-choose-start'));
    final russian = find.byKey(const Key('hub-study-language-ru'));
    Future<void> pickEnglishTranslation() async {
      await tester.tap(hub);
      await tester.pumpAndSettle();
      expect(russian, findsNothing);
      await tester.tap(find.byKey(const Key('hub-translation-language')));
      await tester.pumpAndSettle();
      final english = find.byKey(const Key('hub-translation-language-en'));
      await tester.scrollUntilVisible(
        english,
        -180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(english.last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('hub-study-language-en')), findsNothing);
      await tester.ensureVisible(russian);
      await tester.tap(russian);
      await tester.pumpAndSettle();
      expect(find.text('Проверить словарный запас'), findsOneWidget);
    }

    await pickEnglishTranslation();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(learningAnchor(state), 'ru');
    expect(profile.read('ru').startGroup, isNull);

    await pickEnglishTranslation();
    await tester.tap(find.byKey(const Key('learning-start-group-1')));
    await tester.pumpAndSettle();
    expect(learningAnchor(state), 'en');
    expect(state.language, 'ru');
    expect(profile.read('ru').startGroup, 1);
    expect(profile.read('es').startGroup, 1);
    expect(profile.read('es').words.keys, ['v:water']);
  });

  testWidgets(
    'Japanese lexical practice uses reviews and records only form evidence',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      GamePreset.set({'targetLang': 'ja'});
      addTearDown(GamePreset.clear);
      final now = DateTime(2026, 11, 28, 12);
      final store = LearningStore(state, now: () => now);
      await store.setStart('ja', 0);
      for (final id in [
        'v:water',
        'own:ru:1',
        'own:ru:2',
        'own:ru:3',
        'own:ru:4',
        for (var i = 5; i < dailyWordLimit; i++) 'own:ru:$i',
      ]) {
        expect(await store.show((lang: 'ja', id: id)), isTrue);
      }
      await tester.pumpWidget(
        MaterialApp(
          home: LexicalDecisionScreen(
            state: state,
            clock: () => now.millisecondsSinceEpoch,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ld-start')));
      await tester.pumpAndSettle();

      // Раунд полный: «вода» изучается и потому в нём есть, остальные слова — добор.
      while (find.byKey(const Key('ld-word')).evaluate().isNotEmpty) {
        final word = tester.widget<Text>(find.byKey(const Key('ld-word'))).data;
        await tester.tap(find.byKey(Key(word == '水' ? 'ld-yes' : 'ld-no')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
      }
      final course = store.read('ja');
      expect(course.words, hasLength(dailyWordLimit));
      final water = course.words['v:water']!;
      expect(water.formRecognized, isTrue);
      expect(water.recognized, isFalse);
      expect(water.dueAt, 0);
      expect(water.reviews, 0);
      expect(store.read('en').words, isEmpty);
    },
    skip: !languageLearningPilot,
  );

  // Отзывы 28.12.2026: «три раза подряд одно и то же, по 1 слову, и сразу новый уровень»
  // и «по кругу ходит».
  List<Map<String, String>> learned(int count) => [
    for (var i = 0; i < count; i++)
      {'en': 'en$i', 'es': 'es$i', 'ru': 'ру$i', 'cat': i.isEven ? 'food' : 'animals'},
  ];

  testWidgets('сортировка добирает раунд знакомыми словами', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    var now = DateTime(2026, 12, 1, 12);
    final store = LearningStore(state, now: () => now);
    final words = learned(60);
    await store.setStart('es', 0);
    // Четыре дня «Словарь» забирает весь дневной лимит, все слова отвечены верно.
    for (var day = 1; day <= 4; day++) {
      now = DateTime(2026, 12, day, 12);
      for (final id in store.select('es', words)) {
        await store.show((lang: 'es', id: id));
        await store.answer((lang: 'es', id: id), WordEvidence.recall, true);
      }
    }
    final introduced = store.read('es').words.length;
    addTearDown(GamePreset.clear);
    GamePreset.set({'targetLang': 'es', 'auto': '1', 'mode': 'single'});
    await tester.pumpWidget(MaterialApp(home: SemanticSortScreen(
      state: state,
      clock: () => now.millisecondsSinceEpoch,
      vocabOverride: words,
      distractorsOverride: const {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('1/10'), findsOneWidget);
    expect(store.read('es').words.length, introduced, reason: 'лимит новых не тронут');
  }, skip: !languageLearningPilot);

  testWidgets('раунд из одного слова добирается, добор не становится изучаемым', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final now = DateTime(2026, 12, 1, 12);
    final store = LearningStore(state, now: () => now);
    final words = [
      ...learned(6),
      for (var i = 6; i < 5 + dailyWordLimit; i++) {'en': 'en$i', 'es': 'es$i', 'ru': 'ру$i'},
    ];
    await store.setStart('es', 0);
    for (final i in [0, for (var i = 6; i < 5 + dailyWordLimit; i++) i]) {
      await store.show((lang: 'es', id: 'v:en$i'));
    }
    addTearDown(GamePreset.clear);
    GamePreset.set({'targetLang': 'es', 'auto': '1', 'mode': 'single'});
    await tester.pumpWidget(MaterialApp(home: SemanticSortScreen(
      state: state,
      clock: () => now.millisecondsSinceEpoch,
      vocabOverride: words,
      distractorsOverride: const {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('1/6'), findsOneWidget);
    final learning = {...store.read('es').words.keys};
    for (var i = 0; i < 6; i++) {
      final shown = tester.widget<Text>(find.byKey(const Key('semantic-word'))).data!;
      final cat = int.parse(shown.substring(2)).isEven ? 'food' : 'animals';
      await tester.tap(find.text(L.t('catVocab_$cat')).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('semantic-word')), findsNothing);
    expect(state.get('psygames_semantic_sort_level___shared__'), '2');
    expect(store.read('es').words.keys.toSet(), learning, reason: 'новых слов сверх лимита нет');
  }, skip: !languageLearningPilot);

  // Решение Дениса 01.01.2027: надпись «2 категории», а корзин бывало до пяти.
  testWidgets('на первом уровне ровно две корзины, сколько бы категорий ни было у слов', (tester) async {
    const cats = ['food', 'animals', 'nature', 'home', 'places'];
    final words = [
      for (var i = 0; i < 60; i++)
        {'en': 'en$i', 'es': 'es$i', 'ru': 'ру$i', 'cat': cats[i % cats.length]},
    ];
    await L.load('ru');
    addTearDown(GamePreset.clear);
    final now = DateTime(2026, 12, 1, 12);
    for (final known in [0, 4, 30]) {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      final store = LearningStore(state, now: () => now);
      await store.setStart('es', 0);
      for (var i = 0; i < known; i++) {
        await store.show((lang: 'es', id: 'v:en$i'));
      }
      GamePreset.set({'targetLang': 'es', 'auto': '1', 'mode': 'baskets'});
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(known),
        home: SemanticSortScreen(
          state: state,
          clock: () => now.millisecondsSinceEpoch,
          vocabOverride: words,
          distractorsOverride: const {},
        ),
      ));
      await tester.pumpAndSettle();
      final baskets = [
        for (final cat in cats)
          if (find.byKey(Key('semantic-basket-$cat')).evaluate().isNotEmpty) cat,
      ];
      expect(baskets, hasLength(2), reason: 'знакомых слов $known');
      final field = tester.widget<SemanticBasketField>(find.byType(SemanticBasketField));
      expect(field.party.rounds, hasLength(10), reason: 'раунд полный');
    }
  }, skip: !languageLearningPilot);

  testWidgets('словарь не гоняет по кругу слово, в котором ошиблись', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final now = DateTime(2026, 12, 1, 12);
    await LearningStore(state, now: () => now).setStart('es', 0);
    addTearDown(GamePreset.clear);
    GamePreset.set({'targetLang': 'es', 'auto': '1'});
    await tester.pumpWidget(MaterialApp(home: VocabSrsScreen(
      state: state,
      clock: () => now.millisecondsSinceEpoch,
      vocabOverride: learned(20),
    )));
    await tester.pumpAndSettle();
    final word = find.byKey(const Key('vocab-word'));
    var asked = 0;
    while (word.evaluate().isNotEmpty && asked < 20) {
      final shown = tester.widget<Text>(word).data!;
      final right = 'vocab-option-${shown.replaceAll('es', 'ру')}';
      final option = shown != 'es2'
          ? find.byKey(Key(right))
          : find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('vocab-option-') &&
              (w.key! as ValueKey<String>).value != right).first;
      await tester.tap(option);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      asked++;
    }
    expect(asked, dailyWordLimit + 1, reason: 'порция дня и один повтор ошибки');
    expect(find.text(L.t('srsAllDone')), findsOneWidget);
    expect(find.byKey(const Key('level-result-next')), findsNothing);
  }, skip: !languageLearningPilot);
}

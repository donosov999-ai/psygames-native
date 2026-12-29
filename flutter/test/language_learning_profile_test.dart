import 'dart:math';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 11, 28, 12);
  const catalog = [
    {'en': 'house', 'es': 'casa', 'ru': 'дом'},
    {'en': 'water', 'es': 'agua', 'ru': 'вода'},
    {'en': 'book', 'es': 'libro', 'ru': 'книга'},
    {'en': 'bread', 'es': 'pan', 'ru': 'хлеб'},
    {'en': 'apple', 'es': 'manzana', 'ru': 'яблоко'},
    {'en': 'name', 'es': 'nombre', 'ru': 'имя'},
  ];

  test(
    'bands advance on recall and due words stay available across games',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      var now = today;
      const course = LearningCourse(
        {
          'es': [
            ['v:house', 'v:water', 'v:book', 'v:bread', 'v:apple'],
            ['v:name'],
          ],
        },
        {
          'es': ['v:train'],
        },
      );
      final study = LearningStore(state, now: () => now)..course = course;
      final otherGame = LearningStore(state, now: () => now)..course = course;
      const all = [
        ...catalog,
        {'en': 'train', 'es': 'tren', 'ru': 'поезд'},
      ];
      const next = (lang: 'es', id: 'v:name');
      const last = (lang: 'es', id: 'v:train');
      await study.setStart('es', 0);
      expect(study.select('es', all), orderedEquals(course.bands['es']!.first));
      expect(otherGame.select('es', all, eligible: {next.id}), isEmpty);
      expect(await otherGame.show(next), isFalse);

      final basic = course.bands['es']!.first.take(4);
      for (final id in basic) {
        final key = (lang: 'es', id: id);
        expect(await study.show(key), isTrue);
        await study.answer(key, WordEvidence.recognition, true);
        await study.answer(key, WordEvidence.recall, true);
        await study.answer(key, WordEvidence.recall, true);
      }
      expect(study.progress('es', study.read('es'))!.mastered, 0);
      now = today.add(const Duration(days: 1));
      for (final id in basic) {
        await study.answer((lang: 'es', id: id), WordEvidence.recall, true);
      }
      expect(otherGame.progress('es', otherGame.read('es'))!.group, 1);
      expect(otherGame.read('es').startGroup, 0);
      expect(otherGame.select('es', all).first, next.id);
      expect(await otherGame.show(next), isTrue);
      expect(await otherGame.show(last), isFalse);
      await otherGame.answer(next, WordEvidence.recall, true);

      now = today.add(const Duration(days: 2));
      await otherGame.answer(next, WordEvidence.recall, true);
      expect(study.progress('es', study.read('es'))!.complete, isTrue);
      expect(study.select('es', all), contains(last.id));
      expect(study.read('en').words, isEmpty);

      now = today.add(const Duration(days: 4));
      expect(otherGame.select('es', all).first, isIn(basic));
      expect(await otherGame.show((lang: 'es', id: basic.first)), isTrue);
    },
  );

  test('reopening in another game shares admission and recognition', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final sorting = LearningStore(state, now: () => today);
    await sorting.setStart('es', 0);
    final offered = sorting.select('es', catalog);
    expect(offered, hasLength(min(dailyWordLimit, catalog.length)));
    for (final id in offered) {
      expect(await sorting.show((lang: 'es', id: id)), isTrue);
    }
    final house = (lang: 'es', id: 'v:house');
    await sorting.answer(house, WordEvidence.recognition, true);
    final cloze = LearningStore(state, now: () => today);
    expect(cloze.select('es', catalog), unorderedEquals(offered));
    expect(
      await cloze.show((lang: 'es', id: 'v:bread')),
      offered.contains('v:bread'),
    );
    await cloze.answer(house, WordEvidence.recognition, false);
    expect(cloze.select('es', catalog).first, isIn(offered));
    expect(cloze.read('es').availableNew(today), dailyWordLimit - offered.length);
    expect(cloze.read('es').words[house.id]!.recognized, isTrue);
    expect(cloze.read('en').words, isEmpty);
    expect(cloze.read('ru').startGroup, isNull);
  });

  test(
    'active capacity needs recall on different days and survives mistakes',
    () {
      final profile = LanguageLearning();
      for (var i = 0; i < activeWordLimit; i++) {
        expect(profile.show('$i', today.add(Duration(days: i ~/ dailyWordLimit))), isTrue);
      }
      final day5 = today.add(const Duration(days: activeWordLimit ~/ dailyWordLimit));
      expect(profile.show('extra', day5), isFalse);
      profile.answer('0', day5, WordEvidence.recognition, true);
      profile.answer('0', day5, WordEvidence.recall, true);
      profile.answer('0', day5, WordEvidence.recall, true);
      expect(profile.show('extra', day5), isFalse);
      final day6 = day5.add(const Duration(days: 1));
      profile.answer('0', day6, WordEvidence.recall, true);
      expect(profile.show('extra', day6), isTrue);
      profile.answer('0', day6, WordEvidence.recall, false);
      expect(profile.pick(['extra', '0'], day6, 5), contains('0'));
    },
  );

  test(
    'week metric records only the first unaided answer after seven days',
    () {
      final profile = LanguageLearning();
      profile.show('v:water', today);
      final weekLater = today.add(const Duration(days: 7));
      profile.answer('v:water', weekLater, WordEvidence.recognition, true);
      expect(profile.pilotSummary(weekLater).tested, 0);
      profile.answer('v:water', weekLater, WordEvidence.recall, false);
      profile.answer('v:water', weekLater, WordEvidence.recall, true);
      expect(profile.pilotSummary(weekLater), (tested: 1, recalled: 0, due: 0));
    },
  );

  test(
    'legacy import is repeatable and leaves custom words and schedules intact',
    () async {
      final key = deckKeyFor('ru', 'es');
      final nextReview = today
          .add(const Duration(days: 7))
          .millisecondsSinceEpoch;
      final legacy = jsonEncode({
        'states': {
          'v:house': {'dueAt': nextReview, 'reps': 3},
        },
        'custom': [
          {'id': 'own:1', 'base': 'лось', 'target': 'alce'},
        ],
      });
      SharedPreferences.setMockInitialValues({key: legacy});
      final state = await SharedState.open();
      final store = LearningStore(state, now: () => today);
      await store.loadCourse();
      expect(store.read('es').words['v:house']!.dueAt, nextReview);
      await store.setStart('es', 0);
      await store.setStart('es', 0);
      expect(store.read('es').words.keys, ['v:house']);
      expect(store.read('es').availableNew(today), dailyWordLimit);
      expect(state.get(key), legacy);
    },
  );
  test(
    'old SRS schedules belong to the first active profile that opens the pilot',
    () async {
      final key = deckKeyFor('ru', 'es');
      final due = today.millisecondsSinceEpoch - 1;
      final legacy = jsonEncode({
        'states': {
          'v:house': {'dueAt': due, 'reps': 2},
          'c:old': {'dueAt': due, 'reps': 3},
        },
        'custom': [
          {'id': 'c:old', 'base': 'лось', 'target': 'alce'},
        ],
      });
      SharedPreferences.setMockInitialValues({
        key: legacy,
        'psygames_active_profile': 'first',
      });
      final state = await SharedState.open();
      VocabSrs engine(LearningStore store) => VocabSrs(
        vocab: catalog,
        baseLang: 'ru',
        targetLang: 'es',
        store: store.decks,
        nowMs: () => today.millisecondsSinceEpoch,
      );

      final first = LearningStore(state, now: () => today);
      await first.loadCourse();
      expect(first.read('es').words['v:house']!.dueAt, due);
      expect(first.read('es').words[studyCardId('ru', 'c:old')]!.dueAt, due);
      final before = await engine(first).buildQueue(0);
      expect(
        before.due.map((card) => card.target),
        unorderedEquals(['casa', 'alce']),
      );
      expect(await engine(first).addCustomWords('чайник = tetera'), 1);

      await state.set('psygames_active_profile', 'second');
      final second = LearningStore(state, now: () => today);
      await second.loadCourse();
      expect(second.read('es').words, isEmpty);
      expect(second.readDeck('ru', 'es'), isNull);
      expect((await engine(second).buildQueue(0)).due, isEmpty);
      expect((await engine(second).getStats()).customCount, 0);
      expect(await engine(second).addCustomWords('кресло = sillón'), 1);
      expect(
        savedCustomWords(second.readDeck('ru', 'es'))
            .map((word) => word.target),
        ['sillón'],
      );

      await state.set('psygames_active_profile', 'first');
      final reopened = LearningStore(state, now: () => today);
      await reopened.loadCourse();
      expect(
        savedCustomWords(reopened.readDeck('ru', 'es'))
            .map((word) => word.target),
        unorderedEquals(['alce', 'tetera']),
      );
      expect(reopened.read('es').words['v:house']!.dueAt, due);
      expect(state.get(key), legacy);
    },
  );

  test(
    'a store left open after switching profiles cannot claim a legacy deck',
    () async {
      final key = deckKeyFor('ru', 'es');
      SharedPreferences.setMockInitialValues({
        key: '{"states":{"v:house":{"reps":1,"dueAt":1}}}',
        'psygames_active_profile': 'old-screen',
      });
      final state = await SharedState.open();
      final stale = LearningStore(state, now: () => today);
      await state.set('psygames_active_profile', 'active');
      await stale.loadCourse();
      expect(stale.readDeck('ru', 'es'), isNull);
      final active = LearningStore(state, now: () => today);
      await active.loadCourse();
      expect(active.read('es').words.keys, ['v:house']);
      expect(stale.read('es').words, isEmpty);
    },
  );

  test(
    'one bilingual workout budget spans games and survives a retry',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      addTearDown(GamePreset.clear);
      String step(int index, String attempt) {
        GamePreset.set({
          'wu': '1',
          'wuRun': 'same',
          'wuStep': '$index',
          'wuAttempt': attempt,
        });
        return learningWorkoutId(true)!;
      }

      final sorting = LearningStore(state, now: () => today);
      final run = step(0, 'first');
      expect(sorting.newWordLimit(2, 0, run), dailyWordLimit ~/ 2);
      expect(sorting.newWordLimit(2, 1, run), dailyWordLimit ~/ 2);
      expect(
        await sorting.show((lang: 'es', id: 'v:house'), runId: run),
        isTrue,
      );
      expect(
        await sorting.show((lang: 'en', id: 'v:house'), runId: run),
        isTrue,
      );

      final srs = LearningStore(state, now: () => today);
      expect(step(1, 'second'), run);
      expect(srs.newWordLimit(2, 0, run), (dailyWordLimit - 1) ~/ 2);
      expect(srs.newWordLimit(2, 1, run), (dailyWordLimit - 2) ~/ 2);
      for (final word in [
        (lang: 'es', id: 'v:water'),
        (lang: 'es', id: 'v:bread'),
        (lang: 'en', id: 'v:dog'),
        for (var i = 5; i < dailyWordLimit; i++) (lang: 'en', id: 'own:ru:$i'),
      ]) {
        expect(await srs.show(word, runId: run), isTrue);
      }

      final cloze = LearningStore(state, now: () => today);
      expect(step(1, 'retry'), run);
      expect(cloze.remainingInWorkout(run), 0);
      expect(await cloze.show((lang: 'en', id: 'v:cat'), runId: run), isFalse);
      expect(await cloze.show((lang: 'es', id: 'v:house'), runId: run), isTrue);
      expect(
        await cloze.show((lang: 'es', id: 'v:book'), runId: 'next'),
        isTrue,
      );
      expect(cloze.read('es').availableNew(today), dailyWordLimit - 4);
    },
  );

  test('слово, узнанное в трёх повторах, освобождает место для новых', () {
    final profile = LanguageLearning();
    for (var i = 0; i < activeWordLimit; i++) {
      profile.show('$i', today.add(Duration(days: i ~/ dailyWordLimit)));
    }
    var now = today.add(const Duration(days: activeWordLimit ~/ dailyWordLimit));
    for (var review = 1; review <= settledReviews; review++) {
      expect(profile.show('extra', now), isFalse, reason: 'повтор $review');
      profile.answer('0', now, WordEvidence.recognition, true);
      // Второй ответ в тот же день расписание не двигает.
      profile.answer('0', now, WordEvidence.recognition, true);
      expect(profile.words['0']!.reviews, review);
      now = now.add(const Duration(days: 30));
    }
    expect(profile.words['0']!.mastered, isFalse);
    expect(profile.show('extra', now), isTrue);
  });
}

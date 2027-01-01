import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cloze/bank.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/learning_round.dart';
import 'package:psygames_flutter/games/phonemic_fluency/learning_fluency.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(LearningStore, void Function(DateTime))> open(String lang) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    var now = DateTime(2026, 12, 1, 12);
    final store = LearningStore(state, now: () => now);
    await store.loadCourse();
    await store.setStart(lang, 0);
    return (store, (DateTime value) => now = value);
  }

  // Замер 31.12.2026 до правки: за 30 дней 10 слов в «Сортировке», 6 в «Клоузе», 7 в «Слово или нет».
  for (final reschedules in [true, false]) {
    test('одна игра каждый день приносит новые слова (двигает срок повтора: $reschedules)', () async {
      final vocab = await loadLearningVocabulary();
      final (store, at) = await open('en');
      final eligible = {for (final word in vocab) vocabularyId(word)!};
      final rng = Random(5);
      Set<String>? previous;
      for (var day = 1; day <= 14; day++) {
        for (var party = 0; party < 3; party++) {
          at(DateTime(2026, 12, day, 12, party * 10));
          final round = learningRound(
            store: store, game: 'probe', lang: 'en', catalog: vocab, eligible: eligible,
            count: 6, newLimit: dailyWordLimit, rng: rng.nextDouble,
            practiced: reschedules ? null : (word) => word.formRecognized == true,
          );
          expect(round.ids.toSet(), hasLength(round.ids.length));
          expect(round.ids.length, greaterThanOrEqualTo(6));
          final ids = round.ids.take(6).toSet();
          expect(ids, isNot(equals(previous)), reason: 'день $day, партия $party: тот же набор');
          previous = ids;
          for (final id in ids.difference(round.filler)) {
            expect(await store.show((lang: 'en', id: id)), isTrue);
            reschedules
                ? await store.answer((lang: 'en', id: id), WordEvidence.recognition, true)
                : await store.answerForm((lang: 'en', id: id), true);
          }
        }
      }
      expect(store.read('en').words.length, greaterThanOrEqualTo(activeWordLimit));
    });
  }

  // До правки «Клоуз» и «Диктант» после «Словаря» не открывались: на немецком 0 фраз семь дней подряд.
  test('после «Словаря» фраз хватает на раунд на каждом языке', () async {
    final vocab = await loadLearningVocabulary();
    final bank = await loadClozeBank(includeLearning: true);
    for (final lang in bank.keys) {
      final (store, at) = await open(lang);
      final eligible = {for (final phrase in bank[lang]!) 'v:${phrase.answerEn}'};
      for (var day = 1; day <= 4; day++) {
        at(DateTime(2026, 12, day, 12));
        final words = store.read(lang).words;
        for (final id in store.select(lang, vocab)) {
          if ((words[id]?.dueAt ?? 0) > store.now().millisecondsSinceEpoch) continue;
          await store.show((lang: lang, id: id));
          await store.answer((lang: lang, id: id), WordEvidence.recognition, true);
        }
        final studied = store.read(lang).words.keys.toSet();
        final round = learningRound(
          store: store, game: 'cloze', lang: lang, catalog: vocab, eligible: eligible,
          count: 6, newLimit: dailyWordLimit, rng: Random(day).nextDouble,
        );
        expect(round.ids, hasLength(6), reason: '$lang, день $day');
        expect(round.filler.intersection(studied), isEmpty);
      }
    }
  });

  test('следующий набор открывается и тому, кто слова узнаёт, а не вписывает', () async {
    final (store, at) = await open('en');
    store.course = const LearningCourse({'en': [['v:a', 'v:b', 'v:c', 'v:d', 'v:e'], ['v:f']]}, {});
    for (final day in [1, 2, 5]) {
      at(DateTime(2026, 12, day, 13));
      expect(store.progress('en', store.read('en'))!.group, 0);
      for (final id in ['v:a', 'v:b', 'v:c', 'v:d']) {
        await store.show((lang: 'en', id: id));
        await store.answer((lang: 'en', id: id), WordEvidence.recognition, true);
      }
    }
    expect(store.read('en').words['v:a']!.mastered, isFalse);
    expect(store.progress('en', store.read('en'))!.group, 1);
    expect(await store.show((lang: 'en', id: 'v:f')), isTrue);
  });

  test('«Беглость»: темы чередуются', () async {
    final (store, _) = await open('ru');
    final fluency = await LearningFluency.load(await loadLearningVocabulary());
    final rng = Random(1);
    final topics = {
      for (var i = 0; i < fluencyTopics.length; i++)
        fluency.prepare('ru', store, random: rng.nextDouble).topic,
    };
    expect(topics.length, greaterThan(2));
  });

  testWidgets('тропа не стоит на «Словаре», когда слова на сегодня кончились', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final now = DateTime(2026, 12, 1, 12);
    final store = LearningStore(state, now: () => now);
    final words = [
      for (var i = 0; i < 30; i++) {'en': 'en$i', 'es': 'es$i', 'ru': 'ру$i', 'cat': 'food'},
    ];
    await store.setStart('es', 0);
    for (var i = 0; i < dailyWordLimit; i++) {
      await store.show((lang: 'es', id: 'own:ru:$i'));
      await store.answer((lang: 'es', id: 'own:ru:$i'), WordEvidence.recognition, true);
    }
    final outcomes = <bool>[];
    final old = LevelLadder.onOutcome;
    LevelLadder.onOutcome = (passed, lesson) => outcomes.add(passed);
    addTearDown(() {
      LevelLadder.onOutcome = old;
      GamePreset.clear();
    });
    GamePreset.set({
      'targetLang': 'es', 'auto': '1', 'ladderGame': 'words_trail', 'ladderLevel': '4', 'ladderRun': '1',
      'trailTask': 'language-course/vocab-srs/regular/market-next-order',
    });
    expect(GamePreset.isTransit, isTrue);
    await tester.pumpWidget(MaterialApp(home: VocabSrsScreen(
      state: state,
      clock: () => now.millisecondsSinceEpoch,
      vocabOverride: words,
    )));
    await tester.pumpAndSettle();
    expect(find.text(L.t('srsAllDone')), findsOneWidget);
    expect(outcomes, [true]);
  }, skip: !languageLearningPilot);
}

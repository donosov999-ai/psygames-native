import 'dart:math';

import 'package:psygames_flutter/games/dictation/model.dart';
import 'package:psygames_flutter/games/cloze/phrase_bank.dart';
import 'package:psygames_flutter/games/cloze/model.dart';
import 'package:psygames_flutter/games/chinese_tones/learning_tones.dart';
import 'package:psygames_flutter/games/chinese_tones/model.dart';
import 'package:flutter/material.dart' show StringCharacters;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/learning_rounds.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/languages/json_asset.dart';
import 'package:psygames_flutter/games/phoneme_pairs/learning_pairs.dart';
import 'package:psygames_flutter/games/phoneme_pairs/model.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/games/phonemic_fluency/learning_fluency.dart';
import 'package:psygames_flutter/games/story_recall/learning_story.dart';
import 'package:psygames_flutter/games/languages/placement_sources.dart';

import 'package:psygames_flutter/games/lexical_decision/learning_trials.dart';

import 'package:psygames_flutter/games/lexical_decision/model.dart';
import 'package:psygames_flutter/games/pseudoword_echo/learning_echo.dart';
import 'package:psygames_flutter/games/pseudoword_echo/model.dart';

import 'package:psygames_flutter/shell/shared_state.dart';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('external providers cover the actual supported languages', () {
    expect(wikiVocabLanguageIds.keys, unorderedEquals(L.locales));
    for (final lang in L.locales) {
      final url = wikiVocabUrl(lang)!;
      expect(url.host, 'vocabtest.org');
      expect(url.queryParameters['test'], 'wikivocab');
      expect(url.queryParameters['id'], wikiVocabLanguageIds[lang]);
      expect(
        openVltUrl(lang)?.host,
        lang == 'en' ? 'www.englishcentral.com' : null,
      );
    }
  });

  test(
    'every app language assigns every stable ID to exactly one band',
    () async {
      final vocabulary = await loadLearningVocabulary();
      final course = await LearningCourse.load();
      final original =
          await loadJsonAsset('assets/vocab/translation-vocab.json') as List;
      expect(vocabulary.length, greaterThan(original.length));
      final ids = vocabulary.map(vocabularyId).whereType<String>().toSet();
      expect(ids.length, vocabulary.length);
      for (final row in original.cast<Map>()) {
        expect(ids, contains("v:${row['en']}"));
      }
      expect(course.bands.keys, unorderedEquals(L.locales));
      for (final lang in L.locales) {
        final bands = course.bands[lang]!;
        expect(bands, hasLength(3), reason: lang);
        expect(bands.map((band) => band.length), everyElement(greaterThan(20)));
        final classified = [
          ...bands.expand((band) => band),
          ...course.unranked[lang]!,
        ];
        expect(classified, unorderedEquals(ids), reason: lang);
        expect(
          course.order(lang, 0, ids).take(5),
          bands[0].take(5),
          reason: lang,
        );
        final advanced = course.order(lang, 2, ids);
        expect(advanced.take(4), bands[2].take(4), reason: lang);
        expect(advanced[4], bands[0].first, reason: lang);
        expect(advanced, unorderedEquals(ids), reason: lang);
      }
      expect(
        course.bands['es']!.first.take(15),
        isNot(course.bands['de']!.first.take(15)),
      );
    },
  );
  test(
    'both phrase games have shared word IDs in all twelve languages',
    () async {
      final vocabulary = await loadLearningVocabulary();
      final course = await LearningCourse.load();
      final legacy = await loadClozePhrases(pilot: false);
      final pilot = await loadClozePhrases(pilot: true);
      expect(legacy.keys, hasLength(7));
      expect(pilot.keys, unorderedEquals(L.locales));
      expect(dictationLangs(pilot, vocabulary), unorderedEquals(L.locales));
      for (final lang in legacy.keys) {
        expect(
          pilot[lang]!.map((phrase) => phrase.text),
          legacy[lang]!.map((phrase) => phrase.text),
        );
      }
      for (final lang in pilot.keys.where(
        (lang) => !legacy.containsKey(lang),
      )) {
        final source = pilot[lang]!;
        expect(source, hasLength(60), reason: lang);
        final dictation = buildDictationPhrases(pilot, vocabulary, lang);
        expect(dictation, hasLength(source.length), reason: lang);
        expect(
          dictation.map((phrase) => phrase.text),
          isNot(anyElement(contains('___'))),
        );
        final ids = dictation.map((phrase) => 'v:${phrase.answerEn}').toSet();
        expect(ids, hasLength(source.length), reason: lang);
        for (final band in course.bands[lang]!) {
          expect(
            band.where(ids.contains).length,
            greaterThanOrEqualTo(5),
            reason: lang,
          );
        }
        final cloze = buildClozeRounds(
          byLang: pilot,
          rounds: source.length,
          bilingual: false,
          pair: [lang],
          vocab: vocabulary,
          rng: Random(0).nextDouble,
        );
        expect(cloze.map((round) => round.wordId), unorderedEquals(ids));
        for (final (index, round) in cloze.indexed) {
          expect(round.text.split('___'), hasLength(2));
          expect(round.options.toSet(), hasLength(4));
          expect(round.options, contains(dictation[index].answer));
          expect(round.answer, dictation[index].answer);
        }
      }
    },
  );
  test(
    'lexical practice builds balanced trials from each language starting set',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final vocabulary = await loadLearningVocabulary();
      final letters = learningLdLetters(
        LdLetters.fromJson(
          await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
        ),
      );
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      for (final lang in L.locales) {
        for (var group = 0; group < 3; group++) {
          await store.setStart(lang, group);
          final trials = buildLearningLexicalTrials(
            store: store,
            vocabulary: vocabulary,
            letters: letters,
            languages: [lang],
            count: 14,
            runId: null,
            random: Random(210).nextDouble,
          );
          expect(trials, hasLength(10), reason: '$lang group $group');
          final words = trials.where((trial) => trial.isWord).toList();
          final decoys = trials.where((trial) => !trial.isWord).toList();
          final known = ldRealWords(
            vocabulary,
            lang,
          ).map((word) => word.toLowerCase()).toSet();
          expect(words, hasLength(5));
          expect(decoys, hasLength(5));
          expect(words.map((trial) => trial.wordId).toSet(), hasLength(5));
          expect(
            words.where(
              (trial) =>
                  store.course.bands[lang]![group].contains(trial.wordId),
            ),
            hasLength(greaterThanOrEqualTo(group == 0 ? 5 : 4)),
            reason: '$lang group $group',
          );
          expect(
            decoys.any(
              (trial) =>
                  trial.wordId != null ||
                  known.contains(trial.text.toLowerCase()),
            ),
            isFalse,
          );
          expect(store.read(lang).words, isEmpty);
        }
      }

      for (final (count, expected) in [
        (5, [2, 2]),
        (14, [6, 4]),
      ]) {
        final bilingual = buildLearningLexicalTrials(
          store: store,
          vocabulary: vocabulary,
          letters: letters,
          languages: ['ja', 'ar'],
          count: count,
          runId: 'test-run',
          random: Random(210).nextDouble,
        );
        // A short request distributes pairs, preserving both labels and
        // bounding admissions by the workout budget.
        expect(bilingual.length, expected[0] + expected[1]);
        for (final (index, lang) in ['ja', 'ar'].indexed) {
          final trials = bilingual.where((trial) => trial.lang == lang);
          final perLang = expected[index];
          expect(trials, hasLength(perLang));
          expect(
            trials.where((trial) => trial.isWord),
            hasLength(perLang ~/ 2),
          );
        }
      }
    },
  );
  test('classic anagrams take shared cards in all twelve languages', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final vocabulary = await loadLearningVocabulary();
    final store = LearningStore(state, now: DateTime.now);
    await store.loadCourse();
    for (final lang in L.locales) {
      for (var group = 0; group < 3; group++) {
        await store.setStart(lang, group);
        final result = learningAnagrams(
          store: store,
          vocabulary: vocabulary,
          languages: [lang],
          primary: lang,
          level: AnagramLevel.of(1),
          theme: 'all',
          wordThemes: const {},
          runId: null,
        );
        expect(result, hasLength(5), reason: '$lang group $group');
        expect(result.map((item) => item.id).toSet(), hasLength(result.length));
        expect(
          result.where(
            (item) => store.course.bands[lang]![group].contains(item.id),
          ),
          hasLength(greaterThanOrEqualTo(group == 0 ? 5 : 4)),
          reason: '$lang group $group',
        );
        for (final item in result) {
          final text = item.word.toUpperCase();
          final tiles = shuffleLearningAnagram(text, Random(4));
          expect(tiles, unorderedEquals(text.characters));
          expect(tiles.join(), isNot(text));
        }
        expect(store.read(lang).words, isEmpty);
      }
    }

    for (var index = 0; index < dailyWordLimit; index++) {
      expect(await store.show((lang: 'ru', id: 'own:es:$index')), isTrue);
    }
    final rounds = learningAnagrams(
      store: store,
      vocabulary: vocabulary,
      languages: ['ru', 'ja', 'ar'],
      primary: 'ja',
      reference: 'ru',
      level: AnagramLevel.of(1),
      theme: 'all',
      wordThemes: const {},
      runId: 'warmup',
    );
    expect(rounds.map((item) => item.lang), [
      'ru',
      'ja',
      'ar',
      'ru',
      'ja',
      'ar',
    ]);
    expect(rounds.take(3).map((item) => item.id).toSet(), hasLength(1));
    expect(rounds.skip(3).map((item) => item.id).toSet(), hasLength(1));
    expect(rounds.map((item) => item.id).toSet(), hasLength(2));
    expect(
      shuffleLearningAnagram('नमस्ते', Random(4)),
      unorderedEquals(['न', 'म', 'स्ते']),
    );
  });
  test(
    'every authored multilingual story maps five keys to its own text',
    () async {
      final vocabulary = await loadLearningVocabulary();
      final stories = await LearningStory.load(vocabulary);
      expect(stories.keys, unorderedEquals(L.locales));
      for (final (lang, variants) in stories.entries.map(
        (e) => (e.key, e.value),
      )) {
        expect(variants, hasLength(4), reason: lang);
        for (final story in variants) {
          expect(story.ids, hasLength(5), reason: lang);
          expect(
            story.matches(story.text),
            unorderedEquals(story.ids),
            reason: story.text,
          );
        }
      }
      expect(stories['en']!.first.matches('breadboard notebook'), isEmpty);
      expect(stories['zh']![2].matches('信封'), {'v:envelope'});
      expect(stories['ko']!.first.matches('책을'), {'v:book'});
      expect(stories['ru']!.first.matches('Она положила книгу.'), {'v:book'});
    },
  );
  test(
    'topic fluency uses available catalog cards across study languages',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      final vocabulary = await loadLearningVocabulary();
      final catalog = await LearningFluency.load(vocabulary);
      final byId = {for (final row in vocabulary) vocabularyId(row): row};
      for (final lang in L.locales) {
        for (var group = 0; group < 3; group++) {
          await store.setStart(lang, group);
          final practice = catalog.prepare(lang, store);
          expect(
            practice.forms.length,
            greaterThan(5),
            reason: '$lang group $group',
          );
          final actual = practice.selected.first;
          expect(store.course.bands[lang]![group], contains(actual));
          final headword = byId[actual]![lang]!;
          expect(practice.accepts(headword), isTrue);
          expect(practice.unambiguousCard(headword), actual);
          expect(store.read(lang).words, isEmpty);
        }
      }
    },
  );
  test('phoneme practice has authored contrasts with shared cards in all languages', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = LearningStore(state, now: DateTime.now);
    await store.loadCourse();
    final vocabulary = await loadLearningVocabulary();
    final original = PhData.fromJson(
      await loadJsonAsset('assets/vocab/phoneme-pairs.json') as Map,
    );
    final expanded = await extendLearningPhonemePairs(original);
    expect(expanded.langs, unorderedEquals(L.locales));
    expect(expanded.pinyin, original.pinyin);
    for (final lang in original.langs) {
      expect(expanded.pairs[lang], original.pairs[lang]);
    }
    final ids = vocabulary.map(vocabularyId).toSet();
    for (final lang in expanded.langs) {
      final pool = phPool(expanded.pairs[lang]!, true);
      final trials = buildLearningPhTrials(
        pool: pool,
        count: 12,
        language: lang,
        vocabulary: vocabulary,
        store: store,
        random: Random(10).nextDouble,
      );
      expect(trials, hasLength(12));
      expect(trials.first.wordId, isNotNull, reason: lang);
      for (final trial in trials) {
        expect(trial.words.$1, isNot(trial.words.$2));
        expect(
          pool.contains(trial.words) ||
              pool.contains((trial.words.$2, trial.words.$1)),
          isTrue,
        );
        if (trial.wordId != null) expect(ids, contains(trial.wordId));
      }
      expect(store.read(lang).words, isEmpty);
    }
  });
  test(
    'tone practice uses only playable and unambiguous shared hanzi',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      final vocabulary = await loadLearningVocabulary();
      final bank = zhBankFromJson(
        await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
      );
      final (:eligibleHanzi, :courseSyllables) = await loadLearningToneBank();
      final eligible = {
        ...eligibleHanzi,
        ...courseSyllables.map((syllable) => syllable.zh),
      };
      final uniqueAdvanced = {'v:goose', 'v:garlic', 'v:dove'};
      expect(courseSyllables.map((syllable) => syllable.zh), hasLength(33));
      expect(eligible, contains('水'));
      expect(eligible, isNot(contains('长')));
      expect(eligible, isNot(contains('糖')));
      final params = ctLevelParams(11);
      for (var group = 0; group < 3; group++) {
        await store.setStart('zh', group);
        final trials = buildLearningToneTrials(
          bank: bank,
          vocabulary: vocabulary,
          eligibleHanzi: eligibleHanzi,
          playableCourseSyllables: courseSyllables,
          store: store,
          params: params,
          random: Random(7).nextDouble,
        );
        expect(trials, hasLength(params.trials));
        final focused = trials.where((trial) => trial.wordId != null).toList();
        expect(focused, isNotEmpty);
        expect(focused.first.wordId, isIn(store.course.bands['zh']![group]));
        if (group == 2) expect(focused.first.wordId, isIn(uniqueAdvanced));
        expect(
          focused.map((trial) => trial.tone).toSet(),
          hasLength(focused.length),
        );
        for (final trial in focused) {
          expect(eligible, contains(trial.syll.zh));
          expect(trial.options[trial.correctIdx], trial.syll.pinyin);
        }
      }
      final recorded = ctPlayableBank(
        bank,
        systemVoice: false,
        hasRecording: (character) =>
            const {'八', '茶', '水', '四'}.contains(character),
      );
      final trials = buildLearningToneTrials(
        bank: recorded,
        vocabulary: vocabulary,
        eligibleHanzi: eligibleHanzi,
        store: store,
        params: params,
        random: Random(7).nextDouble,
      );
      expect(
        trials.map((trial) => trial.syll.zh),
        everyElement(isIn(['八', '茶', '水', '四'])),
      );
      expect(store.read('zh').words, isEmpty);
    },
  );
  test(
    'personalized echo generates full parties for all supported scripts',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      final vocabulary = await loadLearningVocabulary();
      final letters = learningLdLetters(
        LdLetters.fromJson(
          await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
        ),
      );
      final (:eligibleHanzi, :courseSyllables) = await loadLearningToneBank();
      final tones = zhBankFromJson(
        await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
      );
      final mandarin = [
        for (final item in tones.values.expand((items) => items))
          if (eligibleHanzi.contains(item.zh)) item,
        ...courseSyllables,
      ];
      for (final lang in L.locales) {
        final realWords = ldRealWords(
          vocabulary,
          lang,
        ).map((word) => word.toLowerCase()).toSet();
        for (final level in [1, 7, 15]) {
          await store.setStart(lang, (level / 6).floor());
          final p = echoLevelParams(level);
          final rounds = buildLearningEchoRounds(
            vocabulary: vocabulary,
            store: store,
            letters: letters,
            params: p,
            language: lang,
            random: Random(210).nextDouble,
            mandarin: mandarin,
          );
          expect(rounds, hasLength(p.trials), reason: '$lang level $level');
          if (lang == 'zh') {
            final advanced = RegExp('[鹅蒜鸽]');
            final stimuli = rounds.map((round) => round.speech);
            if (level == 1) {
              expect(stimuli.any(advanced.hasMatch), isFalse);
              final earlierOptions = rounds.expand(
                (round) => round.speechByOption.values,
              );
              expect(earlierOptions.any(advanced.hasMatch), isFalse);
            }
            if (level == 15) {
              expect(
                stimuli.any((speech) => speech.startsWith(advanced)),
                isTrue,
              );
            }
          }
          for (final round in rounds) {
            expect(round.options.toSet(), hasLength(4));
            expect(round.options, contains(round.word));
            expect(realWords, isNot(contains(round.speech)));
            if (lang == 'zh') {
              expect(round.speechByOption.keys, unorderedEquals(round.options));
              expect(
                round.word.split(' '),
                hasLength(round.speech.runes.length),
              );
            }
          }
          expect(store.read(lang).words, isEmpty);
        }
      }
    },
  );
}

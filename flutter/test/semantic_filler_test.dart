import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/semantic_sort/learning_filler.dart';
import 'package:psygames_flutter/games/semantic_sort/model.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Отзывы 28.12.2026: «три раза подряд одно и то же, по 1 слову». На настоящем словаре:
/// «Словарь SRS» каждый день забирает весь лимит, потом игрок открывает «Сортировку слов».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final lang in ['en', 'es', 'de', 'zh']) {
    test('$lang: раунд полный с первого дня, соседние раунды разные', () async {
      final vocab = await loadLearningVocabulary();
      final cats = semanticCategories(vocab, lang).cats;
      final pool = semanticWordsPool(vocab, cats, [lang]);
      final lookup = {for (final word in pool) vocabularyId(word)!: word};
      final level = semanticLevelParams(1);
      final rng = Random(7);
      final short = <int>[];
      for (var group = 0; group < 4; group++) {
        SharedPreferences.setMockInitialValues({'language': 'ru'});
        final state = await SharedState.open();
        var now = DateTime(2026, 12, 1, 12);
        final store = LearningStore(state, now: () => now);
        await store.loadCourse();
        await store.setStart(lang, group);
        var seen = <String>[];
        var seenCats = <String>[];
        final shownCats = <String>{};
        for (var day = 1; day <= 10; day++) {
          now = DateTime(2026, 12, day, 12);
          final words = store.read(lang).words;
          for (final id in store.select(lang, vocab)) {
            if ((words[id]?.dueAt ?? 0) > now.millisecondsSinceEpoch) continue;
            await store.show((lang: lang, id: id));
            await store.answer((lang: lang, id: id), WordEvidence.recognition, true);
          }
          // Корзины решаются до слов: к повтору и новые впереди, остальные места чередуются.
          final fresh = store.read(lang).words;
          final baskets = semanticBaskets(
            urgent: [
              for (final id in store.select(lang, pool, eligible: lookup.keys.toSet()))
                if (fresh[id] == null || fresh[id]!.dueAt <= now.millisecondsSinceEpoch) lookup[id]!,
            ],
            cats: cats, count: level.catsPerRound, seen: seenCats, rng: rng.nextDouble,
          );
          seenCats = baskets.seen;
          shownCats.addAll(baskets.cats);
          expect(baskets.cats, hasLength(level.catsPerRound), reason: 'старт $group, день $day');
          final inBaskets = {
            for (final e in lookup.entries)
              if (baskets.cats.contains(e.value['cat'])) e.key,
          };
          final round = [
            for (final id in {
              ...store.select(lang, pool, eligible: inBaskets),
              ...store.known(lang, inBaskets),
            })
              lookup[id]!,
          ];
          if (round.length < 5) short.add(round.length);
          final ranked = [
            for (final id in {...store.rank(lang, pool, store.read(lang)), ...lookup.keys})
              if (inBaskets.contains(id)) lookup[id]!,
          ];
          Set<String?>? previous;
          for (var party = 0; party < 3; party++) {
            final extra = semanticFiller(
              ranked: ranked,
              round: round,
              count: level.roundsCount - round.length,
              seen: seen,
              rng: rng.nextDouble,
            );
            seen = extra.seen;
            final all = [...round, ...extra.words];
            expect(all.length, greaterThanOrEqualTo(level.roundsCount), reason: 'старт $group, день $day');
            expect({for (final w in all) vocabularyId(w)}, hasLength(all.length));
            if (extra.words.isNotEmpty) {
              expect(baskets.cats, containsAll({for (final w in all) w['cat']}), reason: 'слово без корзины');
              final ids = {for (final w in extra.words) vocabularyId(w)};
              expect(ids, isNot(equals(previous)), reason: 'один и тот же добор подряд');
              previous = ids;
            }
          }
        }
        expect(shownCats.length, greaterThan(4), reason: 'корзины чередуются, а не одни и те же');
      }
      expect(short, isNotEmpty, reason: 'без добора короткие раунды есть — проба не пустая');
    });
  }
}

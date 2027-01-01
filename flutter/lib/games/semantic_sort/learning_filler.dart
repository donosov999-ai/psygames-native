import '../languages/fresh_pool.dart';
import '../languages/learning_profile.dart';

/// Память показанных слов добора: соседние раунды не повторяют один набор.
const semanticFillerSeenPool = 'semantic_sort_filler_words';

/// Из скольких самых лёгких слов курса выбирается добор.
const _easyWindow = 60;

/// Базовые слова, которыми короткий раунд добирается до полного.
///
/// Категория есть только у базового словаря (283 слова из 1500), а новые слова на день
/// общие на все языковые игры: в первые дни знакомых слов с категорией было 0–6, и раунд
/// выходил из одного слова (отзывы 28.12.2026). Решение Дениса 31.12.2026: добирать и тем,
/// чего игрок ещё не учил. Изучаемыми эти слова не становятся и дневной лимит не тратят.
({List<Map<String, String>> words, List<String> seen}) semanticFiller({
  /// Слова категорий игры, лёгкие впереди.
  required List<Map<String, String>> ranked,

  /// Слова, которые в раунде уже есть.
  required Iterable<Map<String, String>> round,
  required int count,
  required List<String> seen,
  required double Function() rng,
}) {
  final taken = {for (final word in round) vocabularyId(word)};
  final free = [
    for (final word in ranked)
      if (!taken.contains(vocabularyId(word))) word,
  ];
  if (count <= 0 || free.isEmpty) return (words: const [], seen: seen);
  final picked = pickFreshWeb(
    free.take(_easyWindow).toList(),
    count,
    seen,
    (word) => vocabularyId(word) ?? '',
    rng,
  );
  return (words: picked.picked, seen: picked.seen);
}

/// Память показанных корзин: партии не стоят на одних и тех же категориях.
const semanticBasketCatsPool = 'semantic_sort_basket_cats';

/// Корзины партии — ровно столько, сколько обещает надпись уровня.
///
/// До 01.01.2027 категории брались у самих слов, и на уровне «2 категории» корзин выходило
/// до пяти. Впереди категории слов, которым подошёл повтор, и новых ([urgent] по порядку);
/// остальные места чередуются.
({Set<String> cats, List<String> seen}) semanticBaskets({
  required Iterable<Map<String, String>> urgent,
  required List<String> cats,
  required int count,
  required List<String> seen,
  required double Function() rng,
}) {
  final chosen = {for (final word in urgent) word['cat']!}.take(count).toSet();
  final next = pickFreshWeb(
    [
      for (final cat in cats)
        if (!chosen.contains(cat)) cat,
    ],
    count - chosen.length,
    seen,
    (cat) => cat,
    rng,
  );
  return (cats: {...chosen, ...next.picked}, seen: next.seen);
}

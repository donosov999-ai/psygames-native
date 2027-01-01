import 'dart:async';

import 'fresh_pool.dart';
import 'learning_profile.dart';

/// Из скольких самых лёгких слов курса выбирается добор.
const _easyWindow = 60;

/// Раунд короче этого — повторение: уровень за него не дают.
const minLearningLevelRounds = 5;

/// Слова раунда языковой игры: [ids] по порядку, из них [filler] — добор.
///
/// Слово добора игрок ещё не учил: его показывают ради полного раунда, но в изучаемые не
/// записывают и из дневного лимита не вычитают (решение Дениса 31.12.2026).
typedef LearningRound = ({List<String> ids, Set<String> filler});

/// Раунд из [count] слов — один порядок для всех игр хаба:
/// 1. слова, которым подошёл повтор;
/// 2. новые, пока есть дневной лимит;
/// 3. знакомые, которых в этой игре давно не было;
/// 4. добор базовыми словами, лёгкие впереди.
///
/// Без пункта 4 игра, открытая после «Словаря SRS», начиналась с одного слова или не
/// начиналась вовсе: лимит новых слов общий, а фраз или категорий хватает не каждому слову.
LearningRound learningRound({
  required LearningStore store,

  /// Имя игры: у каждой своя память показанного.
  required String game,
  required String lang,
  required List<Map<String, String>> catalog,
  required Set<String> eligible,
  required int count,
  required int newLimit,
  required double Function() rng,

  /// Для игр, которые срок повтора не двигают (форма слова, тон): слово здесь уже отработано.
  /// Такое слово остаётся «подошедшим» навсегда, поэтому идёт в чередование, а не вперёд.
  bool Function(WordLearning word)? practiced,

  /// Игра добирает раунд сама.
  bool fill = true,
}) {
  final learning = store.read(lang);
  final now = store.now().millisecondsSinceEpoch;
  final picked = store.select(
    lang,
    catalog,
    eligible: eligible,
    newLimit: newLimit,
  );
  final ids = <String>{
    for (final id in picked)
      if (learning.words[id] case final word?
          when word.dueAt <= now && !(practiced?.call(word) ?? false))
        id,
    for (final id in picked)
      if (!learning.words.containsKey(id)) id,
  };
  final taken = ids.toSet();

  void rotate(String kind, Iterable<String> from) {
    final missing = count - ids.length;
    final free = [
      for (final id in from)
        if (!taken.contains(id)) id,
    ];
    if (missing <= 0 || free.isEmpty) return;
    final pool = 'language_${game}_${kind}_$lang';
    final next = pickFreshWeb(
      free,
      missing,
      readSeen(store.state, pool),
      (id) => id,
      rng,
    );
    ids.addAll(next.picked);
    taken.addAll(next.picked);
    unawaited(writeSeen(store.state, pool, next.seen));
  }

  rotate('known', {...picked, ...store.known(lang, eligible)});
  final studied = ids.toSet();
  if (fill) {
    rotate(
      'filler',
      {...store.rank(lang, catalog, learning), ...eligible}
          .where((id) => eligible.contains(id) && !taken.contains(id))
          .take(_easyWindow)
          .toList(),
    );
  }
  return (ids: ids.toList(), filler: ids.difference(studied));
}

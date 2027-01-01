import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../shell/shared_state.dart';
import '../../shell/game_preset.dart';
import '../../shell/warmup_owner.dart';
import '../vocab_srs/model.dart' show DeckStore, deckKeyFor;
import 'learning_course.dart';

/// Opt-in for the Flutter pilot. Legacy routes and storage remain available
/// in regular builds, including builds used to roll back the pilot.
const languageLearningPilot = bool.fromEnvironment('PSYGAMES_LANGUAGE_PILOT');

String learningAnchorKey(SharedState state) =>
    'psygames_language_anchor_${state.activeProfile}';

String learningAnchor(SharedState state) =>
    state.get(learningAnchorKey(state)) ?? state.language;

typedef WordId = ({String lang, String id});

enum WordEvidence { recognition, listening, recall }

/// Слов «в изучении» сразу: четыре дня по дневной порции.
const activeWordLimit = 40;
const dailyWordLimit = 10;

/// После стольких удачных повторов по расписанию (в разные дни) слово не занимает место в
/// [activeWordLimit]. Освоенным ([WordLearning.mastered]) оно от этого не становится: раньше
/// тот, кто слова узнаёт, а не вписывает, останавливался на двадцати навсегда.
const settledReviews = 3;

String studyCardId(String translationLanguage, String deckId) =>
    deckId.startsWith('v:') ? deckId : 'own:$translationLanguage:$deckId';

String? learningWorkoutId(bool bilingual) => bilingual && GamePreset.isWarmup
    ? WarmupOwner.fromQuery(GamePreset.params)?.runId
    : null;

String? vocabularyId(Map<String, String> entry) {
  final english = entry['en'];
  return english == null || english.isEmpty ? null : 'v:$english';
}

String _day(DateTime now) {
  final local = now.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

class WordLearning {
  WordLearning({
    this.firstDay,
    this.firstShownAt,
    this.firstRun,
    this.weekRecall,
    this.formRecognized,
    this.toneRecognized,
    this.dueAt = 0,
    this.reviews = 0,
    this.recognized = false,
    this.heard = false,
    this.mastered = false,
    Set<String>? recallDays,
  }) : recallDays = recallDays ?? {};

  final String? firstDay;
  final int? firstShownAt;
  final String? firstRun;
  bool? weekRecall;
  bool? formRecognized;
  bool? toneRecognized;
  int dueAt;
  int reviews;
  bool recognized;
  bool heard;
  bool mastered;
  final Set<String> recallDays;

  factory WordLearning.fromJson(Map<String, dynamic> json) => WordLearning(
    firstDay: json['firstDay'] as String?,
    firstShownAt: json['firstShownAt'] as int?,
    firstRun: json['firstRun'] as String?,
    weekRecall: json['weekRecall'] as bool?,
    formRecognized: json['formRecognized'] as bool?,
    toneRecognized: json['toneRecognized'] as bool?,
    dueAt: json['dueAt'] as int? ?? 0,
    reviews: json['reviews'] as int? ?? 0,
    recognized: json['recognized'] == true,
    heard: json['heard'] == true,
    mastered: json['mastered'] == true,
    recallDays: (json['recallDays'] as List? ?? []).whereType<String>().toSet(),
  );

  /// Слово выучено настолько, чтобы идти дальше: вписано по памяти в два разных дня или
  /// [settledReviews] раз узнано по расписанию. Одного [mastered] мало: «Словарь SRS» по
  /// умолчанию даёт выбор из вариантов, и следующий набор слов не открывался никогда.
  bool get learned => mastered || reviews >= settledReviews;

  Map<String, Object?> toJson() => {
    'firstDay': firstDay,
    'firstShownAt': firstShownAt,
    'firstRun': firstRun,
    'weekRecall': weekRecall,
    if (formRecognized != null) 'formRecognized': formRecognized,
    if (toneRecognized != null) 'toneRecognized': toneRecognized,
    'dueAt': dueAt,
    'reviews': reviews,
    'recognized': recognized,
    'heard': heard,
    'mastered': mastered,
    'recallDays': recallDays.toList(),
  };
}

class LanguageLearning {
  LanguageLearning({this.startGroup, Map<String, WordLearning>? words})
    : words = words ?? {};

  int? startGroup;
  final Map<String, WordLearning> words;

  factory LanguageLearning.fromJson(Map<String, dynamic> json) =>
      LanguageLearning(
        startGroup: json['startGroup'] as int?,
        words: {
          for (final entry in (json['words'] as Map? ?? {}).entries)
            entry.key as String: WordLearning.fromJson(
              (entry.value as Map).cast<String, dynamic>(),
            ),
        },
      );

  Map<String, Object?> toJson() => {
    'startGroup': startGroup,
    'words': words.map((id, word) => MapEntry(id, word.toJson())),
  };

  int get activeCount => words.values.where((word) => !word.learned).length;

  int introducedToday(DateTime now) {
    final day = _day(now);
    return words.values.where((word) => word.firstDay == day).length;
  }

  int availableNew(DateTime now) => max(
    0,
    min(dailyWordLimit - introducedToday(now), activeWordLimit - activeCount),
  );

  List<String> pick(Iterable<String> ordered, DateTime now, int newLimit) {
    final due = <String>[], active = <String>[], fresh = <String>[];
    final time = now.millisecondsSinceEpoch;
    var remaining = min(availableNew(now), newLimit);
    for (final id in ordered.toSet()) {
      final word = words[id];
      if (word == null) {
        if (remaining > 0) {
          fresh.add(id);
          remaining--;
        }
      } else if (word.dueAt <= time) {
        due.add(id);
      } else if (!word.mastered) {
        active.add(id);
      }
    }
    due.sort((a, b) {
      final byDate = words[a]!.dueAt.compareTo(words[b]!.dueAt);
      return byDate == 0 ? a.compareTo(b) : byDate;
    });
    // Новые — раньше знакомых: иначе, как только знакомых набиралось на раунд, до новых
    // очередь не доходила и игра месяцами гоняла одни и те же 6–10 слов.
    return [...due, ...fresh, ...active];
  }

  ({int tested, int recalled, int due}) pilotSummary(DateTime now) => (
    tested: words.values.where((word) => word.weekRecall != null).length,
    recalled: words.values.where((word) => word.weekRecall == true).length,
    due: words.values
        .where((word) => word.dueAt <= now.millisecondsSinceEpoch)
        .length,
  );

  bool show(String id, DateTime now, {String? runId}) {
    if (words.containsKey(id)) return true;
    if (availableNew(now) == 0) return false;
    words[id] = WordLearning(
      firstDay: _day(now),
      firstRun: runId,
      firstShownAt: now.millisecondsSinceEpoch,
    );
    return true;
  }

  void answer(String id, DateTime now, WordEvidence evidence, bool correct) {
    final word = words[id];
    if (word == null) return;
    final time = now.millisecondsSinceEpoch;
    final firstShownAt = word.firstShownAt;
    if (evidence == WordEvidence.recall &&
        firstShownAt != null &&
        time - firstShownAt >= const Duration(days: 7).inMilliseconds) {
      word.weekRecall ??= correct;
    }
    if (!correct) {
      word.dueAt = time;
      word.reviews = 0;
      word.recallDays.clear();
      // Keep previously graduated words out of the admission limit. They
      // return to the review queue instead of blocking new cards permanently.
      return;
    }
    switch (evidence) {
      case WordEvidence.recognition:
        word.recognized = true;
      case WordEvidence.listening:
        word.heard = true;
      case WordEvidence.recall:
        word.recallDays.add(_day(now));
        if (word.recallDays.length >= 2) word.mastered = true;
    }
    if (word.dueAt <= time) {
      const intervals = [1, 3, 7, 14, 30];
      final index = min(word.reviews, intervals.length - 1);
      word.dueAt = now
          .add(Duration(days: intervals[index]))
          .millisecondsSinceEpoch;
      word.reviews++;
    }
  }
}

/// Ranked starter material uses versioned concept keys. Unranked content
/// keeps its catalog order so appended vocabulary cannot reorder the base.
List<String> orderedVocabulary(
  Iterable<Map<String, String>> catalog,
  String lang,
  int startGroup, {
  LearningCourse course = LearningCourse.empty,
}) {
  const localPriority = {
    'en': ['time', 'work', 'house', 'water', 'name'],
    'es': ['water', 'house', 'family', 'friend', 'work'],
    'de': ['house', 'bread', 'water', 'work', 'train'],
    'ru': ['house', 'water', 'bread', 'mother', 'book'],
    'fr': ['bread', 'water', 'house'],
    'it': ['water', 'bread', 'family'],
    'pt': ['water', 'house', 'friend'],
    'zh': ['one', 'two', 'water'],
    'hi': ['water', 'mother', 'house'],
    'ja': ['water', 'one', 'house'],
    'ko': ['water', 'rice', 'house'],
    'ar': ['water', 'bread', 'house'],
  };
  const common = [
    'house',
    'water',
    'book',
    'name',
    'bread',
    'mother',
    'father',
    'apple',
    'dog',
    'cat',
    'hand',
    'eye',
    'one',
    'two',
    'time',
    'work',
    'food',
    'friend',
    'school',
    'family',
    'milk',
    'tea',
  ];
  final available = {
    for (final entry in catalog)
      if ((entry[lang] ?? '').isNotEmpty && vocabularyId(entry) != null)
        vocabularyId(entry)!,
  };
  final byFrequency = course.order(lang, startGroup, available);
  if (byFrequency.isNotEmpty) {
    return {...byFrequency, ...available}.toList();
  }
  final ranked = {
    for (final key in [...?localPriority[lang], ...common])
      if (available.contains('v:$key')) 'v:$key',
    ...available,
  }.toList();
  if (startGroup <= 0 || ranked.length <= 20) return ranked;
  // Sample a few remaining basics even after an advanced placement.
  final basics = ranked.take(20).toList();
  final harder = ranked.skip(20).toList();
  return [
    for (var i = 0; i < max(basics.length, harder.length); i++) ...[
      if (i < basics.length) basics[i],
      if (i < harder.length) harder[i],
    ],
  ];
}

class LearningStore {
  LearningStore(this.state, {required this.now})
    : profile = state.activeProfile;

  static final _pending = Expando<Future<void>>();
  static const _legacyOwnerKey = 'psygames_language_deck_legacy_owner_v1';
  static final _legacyDeckKey = RegExp(
    r'^psygames_vocab_srs_[a-z]{2}_[a-z]{2}$',
  );

  final SharedState state;
  final String profile;
  final DateTime Function() now;
  LearningCourse course = LearningCourse.empty;

  late final DeckStore decks = _ProfileDeckStore(this);

  Future<void> loadCourse() async {
    await _update(_claimLegacyDecks);
    course = await LearningCourse.load();
  }

  Future<void> _claimLegacyDecks() async {
    if (state.get(_legacyOwnerKey) != null || state.activeProfile != profile) {
      return;
    }
    if (state.snapshot().keys.any(_legacyDeckKey.hasMatch)) {
      // Older versions stored decks per language pair, with no profile ID.
      // Keep the original keys for rollback. Only the active profile at
      // migration can read them as a fallback.
      await state.set(_legacyOwnerKey, profile);
    }
  }

  String _profileDeckKey(String original) =>
      'psygames_language_deck_v1_${Uri.encodeComponent(profile)}:$original';

  String? _deck(String original) =>
      state.get(_profileDeckKey(original)) ??
      (state.get(_legacyOwnerKey) == profile ? state.get(original) : null);

  String? readDeck(String base, String target) =>
      _deck(deckKeyFor(base, target));

  String get _prefix => '${SharedState.gamePreferenceKey('language_learning_v1')}_';
  String _key(String lang) => '$_prefix$lang';

  int remainingInWorkout(String runId) {
    var used = 0;
    for (final entry in state.snapshot().entries) {
      if (!entry.key.startsWith(_prefix) ||
          !RegExp(r'^[a-z]{2}$')
              .hasMatch(entry.key.substring(_prefix.length))) {
        continue;
      }
      final words = (jsonDecode(entry.value) as Map)['words'] as Map?;
      used += (words?.values ?? const [])
          .where((word) => word is Map && word['firstRun'] == runId)
          .length;
    }
    return max(0, dailyWordLimit - used);
  }

  int newWordLimit(int languageCount, int index, String? runId) {
    final total = runId == null ? dailyWordLimit : remainingInWorkout(runId);
    return languageCount == 1
        ? total
        : (index == 0 ? (total + 1) ~/ 2 : total ~/ 2);
  }

  LanguageLearning read(String lang) {
    final raw = state.get(_key(lang));
    if (raw != null) {
      return LanguageLearning.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    }
    final imported = LanguageLearning();
    for (final base in const [
      'en',
      'ru',
      'es',
      'pt',
      'de',
      'zh',
      'hi',
      'fr',
      'it',
      'ja',
      'ko',
      'ar',
    ]) {
      if (lang == base) continue;
      final deck = readDeck(base, lang);
      if (deck == null) continue;
      try {
        final states = (jsonDecode(deck) as Map)['states'] as Map?;
        for (final entry in (states ?? {}).entries) {
          final deckId = entry.key;
          if (deckId is! String) continue;
          final id = studyCardId(base, deckId);
          final data = entry.value as Map;
          final due = (data['dueAt'] as num?)?.toInt() ?? 0;
          final reps = (data['reps'] as num?)?.toInt() ?? 0;
          final existing = imported.words[id];
          if (existing == null) {
            imported.words[id] = WordLearning(
              recognized: reps > 0,
              dueAt: due,
              mastered: reps > 0,
            );
          } else {
            existing.dueAt = min(existing.dueAt, due);
            existing.recognized |= reps > 0;
            existing.mastered |= reps > 0;
          }
        }
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return imported;
  }

  Future<void> _write(String lang, LanguageLearning learning) =>
      state.set(_key(lang), jsonEncode(learning.toJson()));

  // The language games use one SharedState. Order batched shows, answers, and
  // admissions even when a player places multiple cards in quick succession.
  Future<T> _update<T>(Future<T> Function() change) {
    final previous = _pending[state] ?? Future<void>.value();
    final next = previous.then((_) => change());
    final tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    _pending[state] = tail;
    unawaited(
      tail.then((_) {
        if (identical(_pending[state], tail)) _pending[state] = null;
      }),
    );
    return next;
  }

  Future<void> setStart(String lang, int group) => _update(() async {
    await _claimLegacyDecks();
    final learning = read(lang)..startGroup = group;
    await _write(lang, learning);
  });

  ({int group, int mastered, int needed, bool complete})? progress(
    String lang,
    LanguageLearning learning,
  ) => course.progress(
    lang,
    learning.startGroup ?? 0,
    (id) => learning.words[id]?.learned == true,
  );

  Set<String> _lockedWords(
    String lang,
    ({int group, int mastered, int needed, bool complete})? progress,
  ) {
    if (progress == null || progress.complete) return const {};
    return {
      ...course.bands[lang]!.skip(progress.group + 1).expand((ids) => ids),
      ...?course.unranked[lang],
    };
  }

  List<String> rank(
    String lang,
    Iterable<Map<String, String>> catalog,
    LanguageLearning learning,
  ) {
    final current = progress(lang, learning);
    final locked = _lockedWords(lang, current);
    return orderedVocabulary(
          catalog,
          lang,
          current?.group ?? learning.startGroup ?? 0,
          course: course,
        )
        .where((id) => !locked.contains(id) || learning.words.containsKey(id))
        .toList();
  }

  List<String> select(
    String lang,
    Iterable<Map<String, String>> catalog, {
    Set<String>? eligible,
    Iterable<String> personal = const [],
    int newLimit = dailyWordLimit,
  }) {
    final learning = read(lang);
    final allowedCatalog = eligible == null
        ? catalog
        : catalog.where((row) => eligible.contains(vocabularyId(row)));
    final ranked = [
      ...personal.where((id) => eligible == null || eligible.contains(id)),
      ...rank(lang, allowedCatalog, learning),
    ];
    return learning.pick(ranked, now(), newLimit);
  }

  /// Уже знакомые слова, которым повтор ещё не подошёл, — давно не виденные впереди.
  /// Добор короткой партии: дневной лимит новых слов общий на все языковые игры, и без
  /// добора последней из них доставалось одно слово на раунд.
  List<String> known(String lang, Set<String> eligible) {
    final words = read(lang).words;
    return [
      for (final id in words.keys)
        if (eligible.contains(id)) id,
    ]..sort((a, b) {
      final byDate = words[a]!.dueAt.compareTo(words[b]!.dueAt);
      return byDate == 0 ? a.compareTo(b) : byDate;
    });
  }

  Future<bool> show(WordId word, {String? runId}) => _update(() async {
    final learning = read(word.lang);
    if (learning.words.containsKey(word.id)) return true;
    if (_lockedWords(
      word.lang,
      progress(word.lang, learning),
    ).contains(word.id)) {
      return false;
    }
    if (runId != null && remainingInWorkout(runId) == 0) return false;
    if (!learning.show(word.id, now(), runId: runId)) return false;
    await _write(word.lang, learning);
    return true;
  });

  /// Lexical decision only tests whether the form exists. It is not evidence
  /// of knowing the meaning and does not reschedule vocabulary reviews.
  Future<void> answerForm(WordId word, bool right) =>
      _updateEvidence(word, (card) {
        if (card.formRecognized == right) return false;
        card.formRecognized = right;
        return true;
      });

  Future<void> answerTone(WordId word, bool right) =>
      _updateEvidence(word, (card) {
        if (card.toneRecognized == right) return false;
        card.toneRecognized = right;
        return true;
      });

  Future<void> _updateEvidence(
    WordId word,
    bool Function(WordLearning) apply,
  ) => _update(() async {
    final learning = read(word.lang);
    final card = learning.words[word.id];
    if (card != null && apply(card)) await _write(word.lang, learning);
  });

  Future<void> answer(WordId word, WordEvidence evidence, bool right) =>
      _update(() async {
        final learning = read(word.lang);
        if (!learning.words.containsKey(word.id)) return;
        learning.answer(word.id, now(), evidence, right);
        await _write(word.lang, learning);
      });
}

class _ProfileDeckStore implements DeckStore {
  const _ProfileDeckStore(this.store);
  final LearningStore store;

  @override
  Future<String?> read(String key) async => store._deck(key);

  @override
  Future<void> write(String key, String value) =>
      store.state.set(store._profileDeckKey(key), value);
}

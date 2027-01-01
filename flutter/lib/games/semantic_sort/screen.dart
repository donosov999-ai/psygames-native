import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_controls.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../languages/bilingual.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_round.dart';
import '../languages/learning_setup.dart';
import '../languages/fresh_pool.dart';
import 'model.dart';
import 'basket_model.dart';
import 'basket_field.dart';
import 'learning_filler.dart';

const _pilot =
    languageLearningPilot &&
    !bool.fromEnvironment('PSYGAMES_LANGUAGE_SKIP_SEMANTIC_SORT');

/// «Сортировка слов» — второй экран раздела «Языки» на Flutter.
///
/// Слово на изучаемом языке → к какой категории оно относится. Правила и их
/// сверка с живым TS — в `model.dart` и `test/semantic_sort_test.dart`.
enum SemanticPhase { config, playing, result }

/// Имя категории — ЛИТЕРАЛОМ `L.t('…')` на каждую из четырнадцати.
///
/// 🔴 НЕ СОБИРАТЬ КЛЮЧ ИЗ ЧАСТЕЙ. Сборщик словаря (`flutter/tools/embed-l10n.mjs`)
/// берёт из исходника только литералы `L.t('…')`; ключ вида `'catVocab_$cat'` в
/// `assets/l10n/<язык>.json` не попадёт вовсе, и человек увидел бы на кнопке
/// `catVocab_food` — а проба «кнопок столько-то» осталась бы зелёной.
String semanticCategoryName(String cat) => switch (cat) {
  'adjectives' => L.t('catVocab_adjectives'),
  'animals' => L.t('catVocab_animals'),
  'basics' => L.t('catVocab_basics'),
  'body' => L.t('catVocab_body'),
  'colors' => L.t('catVocab_colors'),
  'concepts' => L.t('catVocab_concepts'),
  'food' => L.t('catVocab_food'),
  'home' => L.t('catVocab_home'),
  'nature' => L.t('catVocab_nature'),
  'numbers' => L.t('catVocab_numbers'),
  'people' => L.t('catVocab_people'),
  'places' => L.t('catVocab_places'),
  'time' => L.t('catVocab_time'),
  'verbs' => L.t('catVocab_verbs'),
  _ => cat,
};

class SemanticSortScreen extends StatefulWidget {
  const SemanticSortScreen({
    super.key,
    required this.state,
    this.clock,
    this.random,
    this.vocabOverride,
    this.distractorsOverride,
    this.initialMode,
  });

  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final List<Map<String, String>>? vocabOverride;
  final Map<String, List<String>>? distractorsOverride;
  final SemanticPlayMode? initialMode;

  @override
  State<SemanticSortScreen> createState() => _SemanticSortScreenState();
}

class _SemanticSortScreenState extends State<SemanticSortScreen> {
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  List<Map<String, String>>? _vocab;
  LangNames _names = LangNames.empty;
  Map<String, List<String>> _distractors = const {};
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  SemanticPhase _phase = SemanticPhase.config;
  String _targetLang = 'en';
  bool _bilingual = false;
  String _wantedSecond = 'es';

  List<SemanticRound> _rounds = const [];
  int _idx = 0;
  String? _picked;
  int _correct = 0;
  int _errors = 0;
  int _rtSum = 0;
  int _shownAtMs = 0;
  int _startMs = 0;
  int _levelPlayed = 1;
  int _catsPerRound = 2;
  bool _passed = false;
  bool _countedWin = false;
  GameTimer? _next;
  late SemanticPlayMode _mode = widget.initialMode ?? SemanticPlayMode.baskets;
  SemanticBasketParty? _basket;
  bool _starting = false;
  String? _learningRun;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  final Set<int> _basketAnswers = {};
  bool _finishing = false;
  bool _changingBatch = false;
  int _generation = 0;

  int get _now => (widget.clock ?? gameNow)();
  String get _baseLang =>
      _pilot ? learningAnchor(widget.state) : widget.state.language;
  String get _second => secondNotFirst(_baseLang, _targetLang, _wantedSecond);
  String get _modePreferenceKey =>
      SharedState.gamePreferenceKey('semantic_sort_mode');

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'semantic_sort',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _generation++;
    _next?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (_pilot && widget.vocabOverride == null) await _learning.loadCourse();
    final vocab =
        widget.vocabOverride ??
        (_pilot
            ? await loadLearningVocabulary()
            : [
                for (final e in await loadJsonAsset(
                  'assets/vocab/translation-vocab.json',
                ) as List<dynamic>)
                  (e as Map).map((k, v) => MapEntry('$k', '$v')),
              ]);
    final distractors =
        widget.distractorsOverride ??
        <String, List<String>>{
          for (final e in (await loadJsonAsset(
            'assets/vocab/semantic-distractors.json',
          ) as Map).entries)
            '${e.key}': [for (final w in (e.value as List)) '$w'],
        };
    final names = await LangNames.load();
    if (!mounted) return;
    setState(() {
      _names = names;
      _vocab = vocab;
      _distractors = distractors;
      // Настройки шага зарядки — из адреса, как `useGamePreset` в вебе.
      _targetLang = GamePreset.str(
        'targetLang',
        _baseLang == 'en' ? 'es' : 'en',
      );
      _bilingual = GamePreset.str(bilingualKey) == '1';
      _wantedSecond = GamePreset.str('lang2', pairFor(_baseLang)[1]);
      if (GamePreset.autostart) {
        // Most factory and saved playlists only contain the base game route.
        // A workout without a mode uses the baskets; explicit choices and
        // the non-workout daily launch keep their existing behaviour.
        _mode = switch (GamePreset.str('mode')) {
          'baskets' => SemanticPlayMode.baskets,
          'single' => SemanticPlayMode.single,
          _ => GamePreset.isWarmup
              ? SemanticPlayMode.baskets
              : SemanticPlayMode.single,
        };
      } else if (widget.initialMode == null) {
        _mode = widget.state.get(_modePreferenceKey) == 'single'
            ? SemanticPlayMode.single
            : SemanticPlayMode.baskets;
      }
    });
    if (mounted && GamePreset.autostart) await _start();
  }

  List<String> get _langs {
    final v = _vocab;
    if (v == null || v.isEmpty) return const [];
    return [
      for (final k in v.first.keys)
        if (L.locales.contains(k) && k != _baseLang) k,
    ];
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    final generation = ++_generation;
    _next?.cancel();
    _feedback.clear();
    try {
      // A shared restart reconstructs the screen. Keep the explicitly started
      // personal mode, but never let a workout overwrite that preference.
      if (!GamePreset.autostart) {
        await widget.state.set(_modePreferenceKey, _mode.name);
        if (!mounted || generation != _generation) return;
      }
      final vocab = _vocab ?? const <Map<String, String>>[];
      final p = semanticLevelParams(_ladder.level);
      // Шаг зарядки играет СВОИМИ числами (`rounds`, `cats`), а не лестницей — как веб:
      // «0 категорий» значит «шаг не задал», и тогда берётся ступень уровня.
      final useLevel = !GamePreset.isPreset;
      final rc = useLevel ? p.roundsCount : GamePreset.num('rounds', 15);
      final catsAsked = GamePreset.num('cats', 0);
      final cpr = useLevel
          ? p.catsPerRound
          : (catsAsked > 0 ? catsAsked : p.catsPerRound);

      final langs = _bilingual ? [_targetLang, _second] : [_targetLang];
      _learningRun = _pilot ? learningWorkoutId(_bilingual) : null;
      if (_pilot &&
          !await prepareLearning(
            context: context,
            store: _learning,
            languages: langs,
            anchor: _baseLang,
            vocabulary: vocab,
            names: _names,
            auto: GamePreset.autostart,
          )) {
        return;
      }
      if (!mounted || generation != _generation) return;
      final legacyCategories = semanticCategories(vocab, _targetLang);
      final cw = _mode == SemanticPlayMode.single
          ? legacyCategories
          : semanticCategories(
              semanticWordsPool(vocab, legacyCategories.cats, langs),
              _targetLang,
            );
      final effCats = min(cpr, cw.cats.length);
      if (effCats < 2) return;
      final basketCats = [...cw.cats];
      if (_mode == SemanticPlayMode.baskets) {
        for (var i = basketCats.length - 1; i > 0; i--) {
          final j = (_rng() * (i + 1)).floor();
          final temp = basketCats[i];
          basketCats[i] = basketCats[j];
          basketCats[j] = temp;
        }
      }
      final cats = !_pilot && _mode == SemanticPlayMode.baskets
          ? basketCats.take(effCats).toList()
          : cw.cats;
      final pool = semanticWordsPool(vocab, cats, langs);
      final seenKey = _mode == SemanticPlayMode.baskets
          ? semanticBasketSeenPool
          : semanticSeenPool;
      final seen = readSeen(widget.state, seenKey);
      final fresh = pickFreshWeb(pool, rc, seen, (w) => w['en'] ?? '', _rng);
      if (!_pilot) await writeSeen(widget.state, seenKey, fresh.seen);
      if (!mounted || generation != _generation) return;

      final rounds = _pilot
          ? _buildLearningRounds(pool, cats, langs, rc, effCats)
          : _mode == SemanticPlayMode.baskets
          ? buildBasketRounds(
              picked: fresh.picked.take(rc).toList(),
              cats: cats,
              target: _targetLang,
              languages: langs,
            )
          : buildSemanticRounds(
              picked: fresh.picked,
              rounds: rc,
              cats: cw.cats,
              effCats: effCats,
              wordCat: cw.wordCat,
              tgt: _targetLang,
              langsByRound: _bilingual
                  ? rowForPair(rc, _targetLang, _second)
                  : const [],
              bilingual: _bilingual,
              distractors: _distractors,
              rng: _rng,
            );
      if (!mounted) return;
      if (rounds.isEmpty) {
        if (_pilot) showLearningEmpty(context);
        return;
      }
      setState(() {
        _rounds = rounds;
        _basketAnswers.clear();
        _basket = _mode == SemanticPlayMode.baskets
            ? SemanticBasketParty(rounds)
            : null;
        _finishing = false;
        _changingBatch = false;
        _idx = 0;
        _picked = null;
        _correct = 0;
        _errors = 0;
        _countedWin = false;
        _rtSum = 0;
        _levelPlayed = _ladder.level;
        _catsPerRound = _mode == SemanticPlayMode.baskets ? effCats : cpr;
        _startMs = _now;
        _shownAtMs = _now;
        _phase = SemanticPhase.playing;
      });
      await _showCurrentLearningWords();
    } finally {
      _starting = false;
    }
  }

  List<SemanticRound> _buildLearningRounds(
    List<Map<String, String>> pool,
    List<String> cats,
    List<String> langs,
    int count,
    int options,
  ) {
    final baskets = _mode == SemanticPlayMode.baskets
        ? _learningBaskets(pool, cats, langs, options)
        : null;
    if (baskets != null) {
      pool = [
        for (final word in pool)
          if (baskets.contains(word['cat'])) word,
      ];
    }
    final byLang = <String, List<Map<String, String>>>{};
    final lookup = {for (final word in pool) vocabularyId(word): word};
    final eligible = lookup.keys.whereType<String>().toSet();
    final filler = <String>{};
    var seen = readSeen(widget.state, semanticFillerSeenPool);
    for (final (index, lang) in langs.indexed) {
      final round = learningRound(
        store: _learning,
        game: 'semantic_sort',
        lang: lang,
        catalog: pool,
        eligible: eligible,
        count: count,
        newLimit: _learning.newWordLimit(langs.length, index, _learningRun),
        rng: _rng,
        // Добор здесь свой: слова подбираются под корзины партии.
        fill: false,
      ).ids;
      final words = [for (final id in round) lookup[id]!];
      final ranked = {
        ..._learning.rank(lang, pool, _learning.read(lang)),
        ...eligible,
      };
      final extra = semanticFiller(
        ranked: [
          for (final id in ranked)
            if (!filler.contains(id)) lookup[id]!,
        ],
        round: [...byLang.values.expand((words) => words), ...words],
        count: count - words.length,
        seen: seen,
        rng: _rng,
      );
      seen = extra.seen;
      filler.addAll(extra.words.map(vocabularyId).whereType<String>());
      byLang[lang] = [...words, ...extra.words];
    }
    if (filler.isNotEmpty) {
      unawaited(writeSeen(widget.state, semanticFillerSeenPool, seen));
    }
    // Слово добора не изучаемое: без номера его не записывают ни показ, ни ответ.
    String? studyId(Map<String, String> word) {
      final id = vocabularyId(word);
      return filler.contains(id) ? null : id;
    }

    final ordered = langs.length == 1
        ? [
            for (final word in byLang[langs.first]!.take(count))
              (item: word, lang: langs.first),
          ]
        : spreadByRow(byLang, count, langs).items;
    if (baskets != null) {
      return [
        for (final entry in ordered)
          SemanticRound(
            word: entry.item[entry.lang]!,
            correctCat: entry.item['cat']!,
            cats: baskets.toList(),
            lang: entry.lang,
            wordId: studyId(entry.item),
          ),
      ];
    }
    return [
      for (final entry in ordered)
        ...buildSemanticRounds(
          picked: [entry.item],
          study: studyId(entry.item) != null,
          rounds: 1,
          cats: cats,
          effCats: options,
          wordCat: {},
          tgt: entry.lang,
          langsByRound: const [],
          bilingual: false,
          distractors: _distractors,
          rng: _rng,
        ),
    ];
  }

  /// Корзины учебной партии: сначала под слова к повтору и новые.
  Set<String> _learningBaskets(
    List<Map<String, String>> pool,
    List<String> cats,
    List<String> langs,
    int options,
  ) {
    final lookup = {for (final word in pool) ?vocabularyId(word): word};
    final now = _learning.now().millisecondsSinceEpoch;
    final urgent = <Map<String, String>>[];
    for (final (index, lang) in langs.indexed) {
      final words = _learning.read(lang).words;
      for (final id in _learning.select(
        lang,
        pool,
        eligible: lookup.keys.toSet(),
        newLimit: _learning.newWordLimit(langs.length, index, _learningRun),
      )) {
        final word = words[id];
        if (word == null || word.dueAt <= now) urgent.add(lookup[id]!);
      }
    }
    final next = semanticBaskets(
      urgent: urgent,
      cats: cats,
      count: options,
      seen: readSeen(widget.state, semanticBasketCatsPool),
      rng: _rng,
    );
    unawaited(writeSeen(widget.state, semanticBasketCatsPool, next.seen));
    return next.cats;
  }

  Future<void> _showCurrentLearningWords() async {
    if (!_pilot) return;
    final ids = _basket?.visibleIds ?? [_idx];
    await Future.wait([
      for (final round in ids.map((index) => _rounds[index]))
        if (round.wordId != null)
          _learning.show((
            lang: round.lang,
            id: round.wordId!,
          ), runId: _learningRun),
    ]);
  }

  Future<void> _recordLearning(SemanticRound round, bool right) async {
    if (!_pilot || round.wordId == null) return;
    await _learning.answer(
      (lang: round.lang, id: round.wordId!),
      WordEvidence.recognition,
      right,
    );
  }

  Future<void> _pick(String cat) async {
    if (_picked != null ||
        _phase != SemanticPhase.playing ||
        isGameHeld() ||
        _finishing ||
        _feedback.busy) {
      return;
    }
    final generation = _generation;
    final round = _rounds[_idx];
    _rtSum += _now - _shownAtMs;
    final ok = cat == round.correctCat;
    setState(() {
      _picked = cat;
      if (ok) {
        _correct += 1;
      } else {
        _errors += 1;
      }
    });
    _next?.cancel();
    await _recordLearning(round, ok);
    await _feedback.show(cat, round.correctCat, right: ok);
    if (!mounted || generation != _generation) return;
    final next = _idx + 1;
    if (next >= _rounds.length) {
      _finish();
      return;
    }
    setState(() {
      _idx = next;
      _picked = null;
      _shownAtMs = _now;
    });
    await _showCurrentLearningWords();
  }

  Future<void> _placeInBasket(int generation, int id, String cat) async {
    final party = _basket;
    if (!mounted ||
        generation != _generation ||
        party == null ||
        _changingBatch ||
        _finishing ||
        _phase != SemanticPhase.playing ||
        isGameHeld()) {
      return;
    }
    final outcome = party.answer(id, cat);
    if (outcome == BasketAnswer.ignored) return;
    setState(() {
      _correct = party.correctFirst;
      _errors = party.errors;
      _idx = min(party.completed, _rounds.length - 1);
    });
    final batchComplete = party.batchComplete;
    if (batchComplete) setState(() => _changingBatch = true);
    _next?.cancel();
    if (_basketAnswers.add(id)) {
      unawaited(
        _recordLearning(party.rounds[id], outcome == BasketAnswer.placed),
      );
    }
    final feedback = _feedback.show(
      cat,
      party.rounds[id].correctCat,
      right: outcome == BasketAnswer.placed,
    );
    if (!batchComplete) {
      unawaited(feedback);
      return;
    }
    await feedback;
    if (!mounted || generation != _generation) return;
    if (party.complete) {
      _finish();
      return;
    }
    setState(() {
      party.advance();
      _changingBatch = false;
    });
    await _showCurrentLearningWords();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _next?.cancel();
    final total = _rounds.length;
    final accuracy = total > 0 ? _correct / total : 0.0;
    // Проход уровня — точность не ниже 80 %. Шаг зарядки лестницу не двигает:
    // это правило оболочки (`LevelLadder`), партия всё равно уходит в статистику.
    final passed = accuracy >= semanticPassAccuracy;
    final details = <String, Object?>{
      'target_lang': _bilingual ? '$_targetLang+$_second' : _targetLang,
      'rounds': total,
      'cats_per_round': _catsPerRound,
      'accuracy': accuracy,
      'mode': _mode.name,
      if (_mode == SemanticPlayMode.single)
        'mean_rt_ms': total > 0 ? (_rtSum / total).round() : 0,
      if (_mode == SemanticPlayMode.baskets) 'first_attempt_scoring': true,
      if (!GamePreset.isPreset) 'level': _levelPlayed,
    };
    final args = (
      score: _correct,
      timeSeconds: ((_now - _startMs) / 1000).round(),
      errors: _errors,
      difficulty: '$_targetLang · $total × $_catsPerRound',
    );
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        // Раунд из пары слов — повторение, а не уровень.
        advance: !_pilot || total >= minLearningLevelRounds,
        score: args.score,
        timeSeconds: args.timeSeconds,
        errors: args.errors,
        difficulty: args.difficulty,
        details: details,
      );
    } else {
      await _ladder.fail(
        score: args.score,
        timeSeconds: args.timeSeconds,
        errors: args.errors,
        difficulty: args.difficulty,
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = SemanticPhase.result;
      });
    }
  }

  /// 🔴 РАЗБОР ДО ПАРТИИ, НА ДАННЫХ ИГРЫ: первое слово словаря этой пары и его
  /// категория — ровно так, как она подписана на кнопке. Правило — ключ веба
  /// `semanticSortIntroDesc`, уже переведённый на 12 языков.
  List<DemoTrial> _demoTrials() {
    final v = _vocab ?? const <Map<String, String>>[];
    final w = v.firstWhere(
      (e) =>
          (e[_targetLang] ?? '').isNotEmpty &&
          (e['cat'] ?? '').isNotEmpty &&
          (_phase != SemanticPhase.playing ||
              !_rounds.any((r) => e[r.lang] == r.word)),
      orElse: () => const <String, String>{},
    );
    // A custom dictionary can be entirely on the live board. In that case show
    // the general rule, not an answer for a scored card (including its L2 pair).
    if (w.isEmpty) {
      return [
        DemoTrial(
          text: L.t('semanticSort'),
          sub: L.t('sortHint'),
          rule: L.t('semanticSortIntroDesc'),
        ),
      ];
    }
    return [
      DemoTrial(
        text: w[_targetLang] ?? '',
        sub: L.t('sortHint'),
        answer: semanticCategoryName(w['cat'] ?? ''),
        rule: L.t('semanticSortIntroDesc'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_vocab == null) {
      return GameShell(
        title: L.t('semanticSort'),
        field: (context, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    // Freeze the party ID in this render's callbacks. Reading the mutable field
    // inside the closure would re-label late input as belonging to a new party.
    final generation = _generation;
    final round = _phase == SemanticPhase.playing ? _rounds[_idx] : null;
    final home = showPersonalGameHome(_phase == SemanticPhase.config);
    return GameShell(
      title: L.t('semanticSort'),
      allowPause: !home,
      auroraTransparentField: true,
      startAction: home
          ? GameStartAction(key: const Key('semantic-start'), onTap: _start)
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: () => openDemoLesson(
        context,
        title: L.t('semanticSort'),
        trials: _demoTrials(),
      ),
      hud: round == null
          ? const []
          : [
              if (_bilingual)
                HudItem(
                  label: L.t('bilingualMode'),
                  value: pairPill(round.lang, [_targetLang, _second]),
                  icon: Icons.translate,
                ),
              HudItem(
                label: L.t('round'),
                value: '${_basket?.completed ?? (_idx + 1)}/${_rounds.length}',
                icon: Icons.numbers,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$_correct',
                icon: Icons.check,
              ),
              HudItem(
                label: L.t('hud_errors'),
                value: '$_errors',
                icon: Icons.close,
              ),
            ],
      field: (context, h) => switch (_phase) {
        SemanticPhase.config => _config(context, h, shellOwnsStart: home),
        SemanticPhase.playing =>
          _basket == null
              ? _word(context, h, round!)
              : SemanticBasketField(
                  key: ValueKey('basket-$_generation-${_basket!.batch}'),
                  party: _basket!,
                  height: h,
                  categoryName: semanticCategoryName,
                  enabled: !_changingBatch && !_finishing,
                  feedback: _feedback,
                  onAnswer: (id, cat) => _placeInBasket(generation, id, cat),
                ),
        SemanticPhase.result => _result(context, h),
      },
      toolbar: round == null || _basket != null
          ? null
          : _answers(context, round),
    );
  }

  static const _setupPreviewHeight = 208.0;

  Widget? _setupField() {
    final vocab = _vocab ?? const <Map<String, String>>[];
    final level = _ladder.level;
    final langs = _bilingual ? [_targetLang, _second] : [_targetLang];
    final categories = semanticCategories(vocab, _targetLang).cats;
    final pool = semanticWordsPool(vocab, categories, langs);
    final cats = [
      for (final cat in categories)
        if (pool.any((word) => word['cat'] == cat)) cat,
    ];
    if (cats.length < 2) return null;
    final rng = Random(19783 + level);
    cats.shuffle(rng);
    final selected = cats.take(semanticLevelParams(level).catsPerRound).toList();
    final samples = [
      for (final cat in selected.take(2))
        (pool.where((word) => word['cat'] == cat).toList()..shuffle(rng)).first,
    ];
    if (_mode != SemanticPlayMode.baskets) {
      return Padding(
        key: const Key('semantic-setup-single'),
        padding: const EdgeInsets.all(14),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _wordText(samples.first[_targetLang]!, _targetLang, setup: true),
        ),
      );
    }
    return SemanticBasketField(
      key: const Key('semantic-setup-baskets'),
      party: SemanticBasketParty(buildBasketRounds(
        picked: samples,
        cats: selected,
        target: _targetLang,
        languages: langs,
      )),
      height: _setupPreviewHeight,
      categoryName: semanticCategoryName,
      onAnswer: (_, _) {},
      enabled: false,
      feedback: _feedback,
    );
  }

  Widget _config(
    BuildContext context,
    double h, {
    required bool shellOwnsStart,
  }) {
    final p = semanticLevelParams(_ladder.level);
    final langs = _langs;
    // An explicit launch can use the interface language. After Next, retain
    // that valid choice instead of silently showing a blank dropdown.
    if (!langs.contains(_targetLang) &&
        (_vocab?.any((word) => (word[_targetLang] ?? '').isNotEmpty) ??
            false)) {
      langs.insert(0, _targetLang);
    }
    final seconds = [
      for (final l in langs)
        if (l != _targetLang) l,
    ];
    return SizedBox(
      height: h,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (shellOwnsStart)
                GameSetupLead.ranked(
                  slug: 'semantic-sort',
                  icon: Icons.category_outlined,
                  art: 'assets/game_icons/semantic_sort.webp',
                  ladder: _ladder,
                  preview: _setupField(),
                  previewHeight: _setupPreviewHeight,
                  onPick: (level) =>
                      setState(() => _ladder.selectForSetup(level)),
                ),
              Text(
                L.t('semanticSort'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                L.t('semanticSortDesc'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                '${L.t('level')} ${_ladder.level}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                L
                    .t('semanticLvlParams')
                    .replaceAll('{r}', '${p.roundsCount}')
                    .replaceAll('{c}', '${p.catsPerRound}'),
                key: const Key('semantic-level-params'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<SemanticPlayMode>(
                key: const Key('semantic-mode'),
                initialValue: _mode,
                // Без этого длинная подпись вылезала за край на узком экране с крупным шрифтом.
                isExpanded: true,
                decoration: InputDecoration(labelText: L.t('mode')),
                items: [
                  DropdownMenuItem(
                    value: SemanticPlayMode.baskets,
                    child: Text(L.t('semanticBasketMode')),
                  ),
                  DropdownMenuItem(
                    value: SemanticPlayMode.single,
                    child: Text(L.t('semanticSingleMode')),
                  ),
                ],
                onChanged: (mode) {
                  if (mode != null) setState(() => _mode = mode);
                },
              ),
              const SizedBox(height: 8),
              if (_mode == SemanticPlayMode.baskets)
                Text(
                  L.t('semanticBasketHelp'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 16),
              Text(L.t('language')),
              const SizedBox(height: 6),
              LangDropdown(
                key: const Key('semantic-lang'),
                keyPrefix: 'semantic-lang',
                langs: langs,
                value: _targetLang,
                label: _names.name,
                onChanged: (v) => setState(() => _targetLang = v),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('semantic-bilingual'),
                contentPadding: EdgeInsets.zero,
                title: Text(L.t('bilingualMode')),
                subtitle: Text(
                  _names.bilingualDesc(_targetLang, _second),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                value: _bilingual,
                onChanged: (v) => setState(() => _bilingual = v),
              ),
              if (_bilingual)
                LangDropdown(
                  key: const Key('semantic-lang2'),
                  keyPrefix: 'semantic-lang2',
                  langs: seconds,
                  value: _second,
                  label: _names.name,
                  onChanged: (v) => setState(() => _wantedSecond = v),
                ),
              if (!shellOwnsStart) ...[
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('semantic-start'),
                  onPressed: _start,
                  child: Text(L.t('start')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _wordText(String word, String lang, {bool setup = false}) => Text(
    word,
    key: Key(setup ? 'semantic-setup-word' : 'semantic-word'),
    textAlign: TextAlign.center,
    textDirection: lang == 'ar' ? TextDirection.rtl : null,
    style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800),
  );

  Widget _word(BuildContext context, double h, SemanticRound r) => SizedBox(
    height: h,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _wordText(r.word, r.lang),
            const SizedBox(height: 12),
            Text(
              L.t('sortHint'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  // 🔴 12.11.2026, Денис: «после прохождения уровня вместо следующего выкидывает в настройки».
  // «Дальше» / «Ещё раз» сразу запускают партию (уровень уже взят лестницей); настройки — отдельной кнопкой.
  Widget _result(BuildContext context, double h) => SizedBox(
    height: h,
    child: LevelResult.rankedRound(
      passed: _passed,
      countedWin: _countedWin,
      playedLevel: _levelPlayed,
      ladder: _ladder,
      score:
          '${L.t('hud_correct')}: $_correct / ${_rounds.length} · ${L.t('hud_errors')}: $_errors',
      next: () {
        if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
          _ladder.selectForSetup(_levelPlayed);
        }
        unawaited(_start());
      },
      settings: () => setState(() => _phase = SemanticPhase.config),
    ),
  );

  Widget _answers(BuildContext context, SemanticRound r) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: LayoutBuilder(
        // Две колонки от ширины САМОЙ полосы, а не окна: иначе на узком экране
        // колонка уезжает за край (отчёт e0ad9f91 на веб-версии «Словаря»).
        builder: (context, c) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cat in r.cats)
              SizedBox(
                width: (c.maxWidth - 8) / 2,
                height: 56,
                child: AnswerMark(
                  feedback: _feedback,
                  value: cat,
                  child: FilledButton(
                    key: Key('semantic-cat-$cat'),
                    onPressed: _picked == null ? () => _pick(cat) : null,
                    style: answerControlStyle(
                      context,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(semanticCategoryName(cat), maxLines: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

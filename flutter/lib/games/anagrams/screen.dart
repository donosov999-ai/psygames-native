import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../languages/bilingual.dart';
import '../languages/lang_names.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import '../languages/trail/course.dart';
import 'trail/source.dart';
import 'learning_rounds.dart';
import 'bilingual_game.dart';
import 'board.dart';
import 'model.dart';
import 'options.dart';
import 'course/catalog.dart';
import 'course/draft_store.dart';
import 'course/model.dart';
import 'course/runtime.dart';
import 'setup.dart';
import 'teach.dart';
import 'mode_switch.dart';
import 'word_lang.dart';

/// Экран «Анаграммы», КЛАССИЧЕСКИЙ режим.
///
/// ⚠️ ЗА АДРЕСОМ `/games/anagrams` СТОЯТ ЧЕТЫРЕ ИГРЫ: классика, «Все слова»,
/// кроссворд, слово-квадрат. У каждой свой ключ перехвата с хвостом `?mode=…`
/// (`HybridApp.routeOf` ищет адрес сначала вместе с хвостом); голый адрес — классика.
///
/// Каркас взят готовым: шапка, счётчики, ряд значков под полем, липкий низ,
/// пауза и лестница уровней. Своего здесь — доска и четыре действия.
class AnagramsScreen extends StatefulWidget {
  const AnagramsScreen({
    super.key,
    required this.state,
    this.locale,
    this.courseConfig,
    this.courseAutoStart = false,
  });

  final SharedState state;
  final AnagramCourseConfig? courseConfig;
  final bool courseAutoStart;

  /// Язык слов. Не задан — по правилу веба ([anagramWordLang]): шаг зарядки, выбор
  /// человека, язык интерфейса. Пробы задают его явно.
  final String? locale;

  @override
  State<AnagramsScreen> createState() => _AnagramsScreenState();
}

class _AnagramsScreenState extends State<AnagramsScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late String _lang =
      widget.locale ??
      widget.courseConfig?.targetLanguage ??
      anagramWordLang(widget.state, AnagramMode.classic);
  final _draftLanguage = AnagramLanguageDraft();
  bool _preparingStart = false;
  WordBank? _bank;
  ClassicGame? _game;
  AnagramRound? _round;
  bool _started = !languageLearningPilot && GamePreset.autostart;
  late final _learning = LearningStore(widget.state, now: DateTime.now);
  final _learningRandom = Random();
  List<Map<String, String>> _catalog = const [];
  LangNames _languageNames = LangNames.empty;
  List<LearningAnagram> _learningQueue = [];
  List<TrailPrompt> _trailPrompts = const [];
  String? _learningRun;
  String? _learningReference;
  bool _learningBusy = false;
  bool _learningMultilingual = false;
  bool _noLearningWords = false;
  bool _courseEnded = false;
  AnagramCourseContent? _courseContent;
  AnagramDeal? _courseDeal;

  LearningAnagram? get _learningStep =>
      _trial < _learningQueue.length ? _learningQueue[_trial] : null;
  bool get _trailMode => _trailPrompts.isNotEmpty;
  bool get _usesLearningQueue =>
      widget.courseConfig == null && (_trailMode || languageLearningPilot);
  TrailPrompt? get _trailPrompt => _trailMode && _trial < _trailPrompts.length
      ? _trailPrompts[_trial]
      : null;
  TextDirection? get _roundDirection =>
      _learningStep?.lang == 'ar' ? TextDirection.rtl : null;
  bool _bilingual = false;
  String _secondLang = 'es';
  bool _hintsOn = true;
  String _theme = 'all';
  Map<String, String> _themeMap = const {};
  List<BilingualStep> _bilingualSteps = const [];

  final List<int> _picked = [];
  int _trial = 0;
  int _solved = 0;
  int _revealed = 0;
  bool _wrong = false;
  int _secLeft = 0;
  GameTimer? _tick;
  bool _finishing = false;
  ({int played, int total, bool passed, bool counted})? _roundOutcome;

  static const _hintsPerGame = 3;
  int _hintsLeft = _hintsPerGame;

  /// Неверные сборки: слово при этом не закрыто, человек собирает его дальше.
  int _wrongTries = 0;
  final _attemptTime = GameAttemptTime();

  /// Новая партия: счёт, подсказки и часы с нуля.
  void _resetCounters() {
    _trial = 0;
    _solved = 0;
    _hintsLeft = _hintsPerGame;
    _wrongTries = 0;
    _attemptTime.restart();
  }

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: widget.courseConfig?.progressId ?? 'anagrams',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final bank = await WordBank.load(_lang);
    final themes = await AnagramWordThemes.load(_lang);
    final courseConfig = widget.courseConfig;
    if (courseConfig != null) {
      final content = await AnagramCourseContent.load(courseConfig);
      final deal = await content.deal(_ladder.level);
      final courseEnded =
          deal == null && await content.isTerminal(_ladder.level);
      if (!mounted) return;
      setState(() {
        _bank = bank;
        _themeMap = themes;
        _courseContent = content;
        _courseDeal = deal;
        _noLearningWords = deal == null;
        _courseEnded = courseEnded;
      });
      _nextWord();
      await _restoreCourseDraft();
      if (mounted && widget.courseAutoStart && deal != null) await _start();
      return;
    }
    final task = GamePreset.str('trailTask');
    if (task.startsWith('language-course/anagrams/')) {
      final course = await LanguageTrailCourse.load();
      final target = GamePreset.str('targetLang', _lang);
      final source = wordTrailAnagramSource(
        course,
        stageKey: task.substring('language-course/'.length),
        baseLanguage: GamePreset.str(
          'sourceLang',
          learningAnchor(widget.state),
        ),
        targetLanguage: target,
        secondLanguage: GamePreset.flag(bilingualKey)
            ? GamePreset.str('lang2', 'es')
            : null,
      );
      _trailPrompts = source.prompts(course);
      _lang = target;
    }
    if (_trailMode || languageLearningPilot) {
      _catalog = await loadLearningVocabulary();
      _languageNames = await LangNames.load();
      await _learning.loadCourse();
    }
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _themeMap = themes;
      if (_trailMode || languageLearningPilot) {
        _bilingual = GamePreset.flag(bilingualKey);
        _secondLang = GamePreset.str('lang2', 'es');
      } else if (!_trailMode) {
        _game = _classicGame();
      }
    });
    if (_trailMode) {
      if (GamePreset.autostart) await _startLearning();
    } else if (languageLearningPilot) {
      if (GamePreset.autostart) await _startLearning();
    } else {
      _attemptTime.restart();   // автозапуск начинает партию сразу, мимо «Старта»
      _nextWord();
    }
  }

  AnagramLevel get _level {
    final deal = _courseDeal;
    return deal == null
        ? AnagramLevel.of(_ladder.level)
        : anagramClassicLevel(deal, _ladder.level);
  }

  List<String> _classicWords() {
    final all = _bank!.classicBank(_level.length);
    if (_theme == 'all' || _themeMap.isEmpty) return all;
    final filtered = [
      for (final word in all)
        if (_themeMap[word.toLowerCase()] == _theme) word,
    ];
    return filtered.length >= 4 ? filtered : all;
  }

  ClassicGame _classicGame() =>
      ClassicGame(bank: _bank!, level: _level, words: _classicWords());

  bool get _bilingualActive =>
      widget.courseConfig == null &&
      (_trailMode ||
          (languageLearningPilot
              ? _learningMultilingual
              : _bilingualSteps.isNotEmpty));
  int get _trialsTotal {
    if (widget.courseConfig != null) return _courseDeal?.targets.length ?? 0;
    return _trailMode || languageLearningPilot
        ? _learningQueue.length
        : (_bilingualActive ? _bilingualSteps.length : _level.trials);
  }

  Future<void> _start() async {
    if (_preparingStart) return;
    _preparingStart = true;
    try {
      if (widget.courseConfig != null) {
        final deal = _courseDeal;
        if (deal == null) {
          final courseEnded = await _courseContent!.isTerminal(_ladder.level);
          if (!mounted) return;
          setState(() {
            _started = false;
            _noLearningWords = true;
            _courseEnded = courseEnded;
          });
          return;
        }
        setState(() => _started = true);
        _attemptTime.restart();
        await _courseContent!.record(deal, _ladder.level);
        if (!mounted) return;
        if (_round == null) _nextWord();
        announceAnagramCourseStart(context);
        _startTimer();
        if (_picked.length == _round!.letters.length) _check();
        return;
      }
      final nextLang = _draftLanguage.of(_lang);
      final changed = nextLang != _lang;
      if (changed) {
        final bank = await WordBank.load(nextLang);
        final themes = await AnagramWordThemes.load(nextLang);
        if (!mounted) return;
        _lang = nextLang;
        _bank = bank;
        _themeMap = themes;
        if (!languageLearningPilot) _game = _classicGame();
      }
      if (_trailMode || languageLearningPilot) {
        await _startLearning();
      } else if (_bilingual) {
        await _startBilingual();
      } else {
        setState(() => _started = true);
        _attemptTime.restart();
        if (changed) {
          _nextWord();
        } else {
          _startTimer();
        }
      }
      if (mounted && _started) await _draftLanguage.save(widget.state, _lang);
    } finally {
      _preparingStart = false;
    }
  }

  Future<void> _startLearning() async {
    if (_learningBusy) return;
    _learningBusy = true;
    final anchor = learningAnchor(widget.state);
    final first = _bilingual && _lang == anchor ? pairFor(anchor).first : _lang;
    final second = secondNotFirst(anchor, first, _secondLang);
    final languages = _bilingual ? [anchor, first, second] : [first];
    try {
      if (_trailMode) {
        _learningMultilingual = false;
        _learningReference = null;
        _learningRun = null;
        _learningQueue = [
          for (final (index, prompt) in _trailPrompts.indexed)
            (
              id: 'trail-$index',
              lang: prompt.language ?? _lang,
              word: prompt.answer,
            ),
        ];
        _resetCounters();
        await _presentLearning();
        return;
      }
      final ready = await prepareLearning(
        context: context,
        store: _learning,
        languages: _bilingual ? [first, second] : [first],
        anchor: anchor,
        vocabulary: _catalog,
        names: _languageNames,
        auto: GamePreset.autostart,
      );
      if (!ready || !mounted) return;
      _learningMultilingual = languages.length > 1;
      _learningReference = _bilingual ? anchor : null;
      _learningRun = learningWorkoutId(_learningMultilingual);
      _learningQueue = learningAnagrams(
        store: _learning,
        vocabulary: _catalog,
        languages: languages,
        primary: first,
        reference: _learningReference,
        level: _level,
        theme: _theme,
        wordThemes: _themeMap,
        runId: _learningRun,
      );
      _resetCounters();
      await _presentLearning();
    } finally {
      _learningBusy = false;
    }
  }

  Future<void> _presentLearning() async {
    while (mounted) {
      final step = _learningStep;
      if (step == null) break;
      if (!_trailMode) {
        final admitted =
            step.lang == _learningReference ||
            await _learning.show((
              lang: step.lang,
              id: step.id,
            ), runId: _learningRun);
        if (!mounted) return;
        if (!admitted) {
          _learningQueue.removeAt(_trial);
          continue;
        }
      }
      final target = step.word.toUpperCase();
      setState(() {
        _round = AnagramRound(
          target: target,
          letters:
              _trailPrompt?.options ??
              shuffleLearningAnagram(target, _learningRandom),
        );
        _started = true;
        _noLearningWords = false;
        _picked.clear();
        _revealed = 0;
        _wrong = false;
        _secLeft = _trailMode ? 0 : _level.wordSec;
      });
      _startTimer();
      return;
    }
    if (!mounted) return;
    if (_trial > 0) {
      await _finishLearning();
    } else {
      setState(() {
        _started = false;
        _round = null;
        _noLearningWords = true;
      });
    }
  }

  Future<void> _advanceLearning({required bool solved}) async {
    final step = _learningStep;
    if (_learningBusy || step == null) return;
    _learningBusy = true;
    _tick?.cancel();
    try {
      if (solved) _solved++;
      if (!_trailMode &&
          step.lang != _learningReference &&
          !LessonUsed.inRound &&
          _revealed == 0 &&
          (!solved || _assembled.toUpperCase() == _round!.target)) {
        await _learning.answerForm((lang: step.lang, id: step.id), solved);
      }
      if (!mounted) return;
      if (_trial + 1 >= _learningQueue.length) {
        await _finishLearning();
      } else {
        _trial++;
        await _presentLearning();
      }
    } finally {
      _learningBusy = false;
    }
  }

  Future<void> _finishLearning() async {
    final total = _learningQueue.length;
    final played = _ladder.level;
    final passed = _solved * 2 >= total;
    setState(() => _finishing = true);
    var counted = false;
    if (passed) {
      counted = await _report(total, passed: true);
    } else {
      await _report(total, passed: false);
    }
    if (!mounted) return;
    setState(() {
      _finishing = false;
      _roundOutcome = (
        played: played,
        total: total,
        passed: passed,
        counted: counted,
      );
    });
  }

  /// Итог партии — те же поля, что у веба (`anagrams.tsx`, `finish`): до 01.01.2027 победа
  /// уходила без них, и в статистике стояло «0 очков, 0 секунд» (8ad58eb1).
  ///
  /// Ошибка — НЕ ВЗЯТОЕ слово, как в вебе; неверные сборки по дороге лежат отдельно.
  /// Шаг зарядки сверяет режим и сложность дословно — у него подпись ставит лестница.
  Future<bool> _report(int total, {required bool passed}) async {
    _attemptTime.stop();
    final missed = total - _solved;
    final details = <String, Object?>{
      'level': _ladder.level,
      'hits': _solved,
      'errors': missed,
      'trials': total,
      'accuracy': total > 0 ? (_solved * 100 / total).round() : 0,
      'hint_uses': _hintsPerGame - _hintsLeft,
      'wrong_tries': _wrongTries,
      if (!_bilingualActive && _level.wordSec > 0) 'word_sec': _level.wordSec,
    };
    final mode = GamePreset.isPreset ? null : 'lvl${_ladder.level}';
    final difficulty = GamePreset.isPreset ? null : '${_level.length} letters';
    if (passed) {
      return _ladder.win(
        score: _solved * 100, timeSeconds: _attemptTime.seconds, errors: missed,
        mode: mode, difficulty: difficulty, details: details,
      );
    }
    await _ladder.fail(
      score: _solved * 100, timeSeconds: _attemptTime.seconds, errors: missed,
      mode: mode, difficulty: difficulty, details: details,
    );
    return false;
  }

  Future<void> _startBilingual() async {
    final native = widget.state.language;
    final first = _lang == native ? pairFor(native).first : _lang;
    final second = secondNotFirst(native, first, _secondLang);
    final game = await BilingualGame.create(
      nativeLang: native,
      firstLang: first,
      secondLang: second,
      triples: (_level.trials / 3).ceil(),
      rnd: _game!.rnd,
    );
    if (!mounted) return;
    _bilingualSteps = game.steps;
    if (!_bilingualActive) {
      setState(() {
        _resetCounters();
        _game = _classicGame();
        _started = true;
      });
      _nextWord();
      return;
    }
    _resetCounters();
    setState(() => _started = true);
    _nextBilingualStep();
  }

  void _nextBilingualStep() {
    final step = _bilingualSteps[_trial];
    final target = step.word.toUpperCase();
    setState(() {
      _round = AnagramRound(
        target: target,
        letters: ClassicGame.shuffleLetters(target, _game!.rnd),
      );
      _picked.clear();
      _revealed = 0;
      _wrong = false;
      _secLeft = 0;
    });
  }

  void _nextWord() {
    final deal = _courseDeal;
    if (deal != null) {
      setState(() {
        _round = anagramCourseRound(deal, _trial);
        _picked.clear();
        _revealed = 0;
        _wrong = false;
        _secLeft = _level.wordSec;
      });
      if (_started) _startTimer();
      return;
    }
    final g = _game;
    if (g == null) return;
    setState(() {
      _round = g.next();
      _picked.clear();
      _revealed = 0;
      _wrong = false;
      _secLeft = _level.wordSec;
    });
    if (_started) _startTimer();
  }

  Future<void> _restoreCourseDraft() async {
    final config = widget.courseConfig;
    final deal = _courseDeal;
    if (config == null || deal == null) return;
    final draft = await CourseDraftStore(
      widget.state,
    ).load(config, deal.mode, _ladder.level);
    if (!mounted || draft == null) return;
    // Черновик чужой раздачи не применяем: вопросы в ней другие.
    if (draft.dealId != null && draft.dealId != deal.id) return;
    final trial = (draft.trial ?? 0).clamp(0, deal.targets.length - 1);
    setState(() {
      _trial = trial;
      _solved = draft.solvedCount ?? 0;
      _round = anagramCourseRound(deal, trial);
      _picked
        ..clear()
        ..addAll(
          draft.picked.where(
            (index) => index >= 0 && index < _round!.letters.length,
          ),
        );
      _revealed = 0;
      _wrong = false;
      _secLeft = _level.wordSec;
    });
  }

  Future<void> _saveCourseDraft() async {
    final config = widget.courseConfig;
    final deal = _courseDeal;
    if (config == null || deal == null) return;
    await CourseDraftStore(widget.state).save(
      config,
      deal.mode,
      _ladder.level,
      CourseDraft(
        picked: List.of(_picked),
        dealId: deal.id,
        trial: _trial,
        solvedCount: _solved,
      ),
    );
  }

  /// Часы идут только там, где лимит есть: уровни 1–6 играются без времени.
  void _startTimer() {
    _tick?.cancel();
    if (_bilingualActive || _level.wordSec <= 0) return;
    _tick = gameInterval(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _secLeft = _secLeft > 0 ? _secLeft - 1 : 0);
      if (_secLeft == 0) _giveUp();
    });
  }

  void _pick(int i) {
    if (_finishing ||
        _roundOutcome != null ||
        _learningBusy ||
        _picked.contains(i)) {
      return;
    }
    setState(() {
      _picked.add(i);
      _wrong = false;
    });
    if (_picked.length == _round!.letters.length) {
      _check();
    } else {
      unawaited(_saveCourseDraft());
    }
  }

  String get _assembled => [for (final i in _picked) _round!.letters[i]].join();

  /// Сдача слова. Принимается ЛЮБОЕ слово банка этой длины, а не только
  /// загаданное: из тех же букв часто складывается другое верное слово.
  void _check() {
    if (_finishing || _roundOutcome != null) return;
    if (_usesLearningQueue) {
      if (_learningBusy) return;
      final step = _learningStep;
      if (step == null) return;
      final word = _assembled.toUpperCase();
      final complete = _picked.length == _round!.letters.length;
      final knownAlternative =
          complete &&
          !_bilingualActive &&
          ((_bank!.locale == step.lang &&
                  _bank!
                      .wordsOfLength(_assembled.runes.length)
                      .any((entry) => entry.toUpperCase() == word)) ||
              _catalog.any((row) => row[step.lang]?.toUpperCase() == word));
      final correct = complete && (word == _round!.target || knownAlternative);
      unawaited(
        _answerFeedback.show(
          'answer',
          correct ? 'answer' : null,
          right: correct,
        ),
      );
      if (correct) {
        unawaited(_advanceLearning(solved: true));
      } else {
        _wrongTries++;
        setState(() => _wrong = true);
      }
      return;
    }
    final g = _game;
    final word = _assembled.toUpperCase();
    final course = widget.courseConfig;
    final correct = course == null
        ? _bilingualActive
              ? word == _round!.target.toUpperCase()
              : g!.accepts(_assembled)
        : word == _round!.target.toUpperCase() ||
              (word.characters.length == _round!.target.characters.length &&
                  madeOfTiles(word, _round!.letters) &&
                  _courseContent!
                      .repositoryFor(_courseDeal!.language)
                      .accepts(word));
    unawaited(
      _answerFeedback.show('answer', correct ? 'answer' : null, right: correct),
    );
    if (correct) {
      _solved++;
      _advance();
    } else {
      _wrongTries++;
      setState(() => _wrong = true);
      unawaited(_saveCourseDraft());
    }
  }

  void _giveUp() {
    if (_usesLearningQueue) {
      unawaited(_advanceLearning(solved: false));
    } else {
      unawaited(_advance());
    }
  }

  Future<void> _advance() async {
    if (_finishing || _roundOutcome != null) return;
    _tick?.cancel();
    final total = _trialsTotal;
    _trial++;
    if (_trial >= total) {
      final played = _ladder.level;
      final passed = _solved * 2 >= total;
      setState(() => _finishing = true);
      // Партия сыграна: половина слов и больше — уровень засчитан.
      var counted = false;
      if (passed) {
        counted = await _report(total, passed: true);
      } else {
        await _report(total, passed: false);
      }
      if (widget.courseConfig != null) {
        // Раунд завершён — победой или проигрышем: черновик середины партии
        // не должен её пережить, иначе «Ещё раз» восстановит конец раздачи.
        await CourseDraftStore(widget.state)
            .clear(widget.courseConfig!, AnagramMode.classic, played);
      }
      if (!mounted) return;
      setState(() {
        _finishing = false;
        _roundOutcome = (
          played: played,
          total: total,
          passed: passed,
          counted: counted,
        );
      });
      return;
    }
    if (_bilingualActive) {
      _nextBilingualStep();
    } else {
      _nextWord();
      // Переход к следующему слову раздачи фиксируем сразу: при повторном
      // входе курс обязан продолжить с этого вопроса, а не с первого.
      unawaited(_saveCourseDraft());
    }
  }

  Future<void> _continueAfterOutcome() async {
    final outcome = _roundOutcome;
    if (_finishing || outcome == null) return;
    // Двойное «Далее» не должно продолжать курс дважды: исход забирается
    // синхронно, до первого await; повторный вызов выходит по _finishing.
    setState(() => _finishing = true);
    if (!outcome.counted || _ladder.lastUnlock?.from != outcome.played) {
      _ladder.selectForSetup(outcome.played);
    }
    LessonUsed.reset();
    if (widget.courseConfig != null) {
      final config = widget.courseConfig!;
      if (await continueAnagramCourse(
        context,
        widget.state,
        config,
        _courseContent!,
        _ladder.level,
        autoStart: widget.courseAutoStart,
      )) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _finishing = false;
        _roundOutcome = null;
        _started = false;
        _round = null;
        _resetCounters();
        _courseDeal = null;
      });
      await _start();
      return;
    }
    if (_trailMode || languageLearningPilot) {
      setState(() {
        _finishing = false;
        _roundOutcome = null;
        _started = false;
        _round = null;
      });
      await _start();
      return;
    }
    if (_bilingualActive) {
      try {
        await _startBilingual();
      } finally {
        if (mounted) {
          setState(() {
            _roundOutcome = null;
            _finishing = false;
          });
        }
      }
      return;
    }
    setState(() {
      _finishing = false;
      _roundOutcome = null;
      _resetCounters();
      _game = _classicGame();
    });
    _nextWord();
  }

  Widget _outcomeView() {
    final result = _roundOutcome;
    if (_finishing || result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final score = '${L.t('hud_correct')}: $_solved/${result.total}';
    if (GamePreset.isWarmup) {
      return LevelResult.adapt(
        ReportOutcomeAdapter(title: L.t('done'), score: score),
      );
    }
    final unlock = _ladder.lastUnlock;
    return LevelResult.rankedRound(
      passed: result.passed,
      countedWin: result.counted,
      playedLevel: result.played,
      ladder: _ladder,
      score: score,
      next: _continueAfterOutcome,
      nextLabel: result.counted && unlock?.from == result.played
          ? L.f('nextLevelBtn', {'n': '${unlock!.to}'})
          : null,
    );
  }

  void _reset() {
    setState(() {
      _picked.clear();
      _wrong = false;
    });
    unawaited(_saveCourseDraft());
  }

  /// Подсказка открывает следующую букву цели и снимает набранное после неё.
  void _hint() {
    if (_learningBusy || _hintsLeft <= 0) return;
    final target = _round!.target.characters.toList();
    if (_revealed >= target.length) return;
    setState(() {
      _hintsLeft--;
      _revealed++;
      _picked.removeWhere((i) => _picked.indexOf(i) >= _revealed);
    });
    unawaited(_saveCourseDraft());
  }

  void _shuffle() {
    if (_learningBusy) return;
    final target = _round!.target;
    setState(() {
      _round = AnagramRound(
        target: target,
        letters: _usesLearningQueue
            ? shuffleLearningAnagram(target, _learningRandom)
            : ClassicGame.shuffleLetters(target, _game?.rnd ?? Random()),
      );
      _picked.clear();
    });
    unawaited(_saveCourseDraft());
  }

  /* ═══════════ РАЗБОР ПО ШАГАМ ═══════════
   *
   * 🔴 БЕЗ ЭТОГО ПЕРЕХВАТ ОТНИМАЛ БЫ РАЗБОР, КОТОРЫЙ В ВЕБЕ УЖЕ ЕСТЬ. Гейт
   * `lesson_census_test.dart` поймал ровно это: нативный экран открывается вместо
   * веб-страницы, а кнопки разбора у него нет — значит функция пропала у игрока,
   * и ни одна проба самого экрана этого не заметила бы.
   *
   * Правило доступности перенесено дословно (`anagrams.tsx:1103`): первые три
   * уровня и не меньше двух шагов. Дальше человек уже знает приёмы, и показ решения
   * только мешает.
   */
  List<TeachStep> get _lessonSteps {
    final round = _round;
    final bank = _bank;
    if (_bilingualActive || round == null || bank == null) return const [];
    if (_usesLearningQueue) {
      if (round.target.runes.length != round.letters.length) return const [];
      return anagramLesson(
        round.target,
        round.letters,
        (length) => [
          if (bank.locale == _lang) ...bank.wordsOfLength(length),
          for (final row in _catalog)
            if (row[_lang] case final word?)
              if (word.runes.length == length) word,
        ],
      );
    }
    return anagramLesson(round.target, round.letters, bank.classicBank);
  }

  Future<void> _openLesson() async {
    final round = _round;
    final steps = _lessonSteps;
    if (round == null || steps.length < 2) return;
    // Партия с показанным решением лестницу не двигает — правило живёт в каркасе
    // (`LevelLadder.win/fail` смотрят на эту отметку).
    LessonUsed.mark();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('anagrams'),
          steps: [
            for (final s in steps)
              // Текст СОБИРАЕТСЯ из словаря теми же ключами, что зовёт экран: в нём
              // три подстановки ({piece}, {n}, {total}), ключом их не передать.
              LessonStep(text: teachStepText(s, L.t), payload: s),
          ],
          board: (context, side, shown) {
            // Показываем ровно то, что собрано к этому шагу: индексы плиток берём из
            // шагов, а не заново — подсветка обязана совпасть с объяснением.
            final placed = <int>[];
            for (var i = 0; i < shown && i < steps.length; i++) {
              placed.addAll(steps[i].place);
            }
            return AnagramBoard(
              target: round.target,
              letters: round.letters,
              textDirection: _roundDirection,
              picked: placed,
              fieldHeight: side,
              revealed: 0,
              wrong: false,
              onPick: (_) {},
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final round = _round;
    if (_bank == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_started) {
      return GameShell(
        title: L.t('anagrams'),
        allowPause: false,
        startAction: GameStartAction(onTap: _start, announceRound: widget.courseConfig == null),
        // A floating notice at the bottom would cover the pinned Start.
        toolbar: !_noLearningWords
            ? null
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    L.t(
                      _courseEnded
                          ? 'anagramCourseEnd'
                          : 'pgStudyNoWordsFitThisRound',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
        onLesson:
            _draftLanguage.of(_lang) == _lang &&
                _ladder.level <= 3 &&
                _lessonSteps.length > 1
            ? _openLesson
            : null,
        hud: [
          HudItem(
            label: L.t('level'),
            value: '${_ladder.level}',
            icon: Icons.flag_outlined,
          ),
        ],
        field: (context, h) => AnagramSetup(
          state: widget.state,
          mode: AnagramMode.classic,
          level: _ladder.level,
          lang: _draftLanguage.of(_lang),
          height: h,
          learning: languageLearningPilot,
          bilingual: _bilingual,
          secondLang: _secondLang,
          hintsOn: _hintsOn,
          theme: _theme,
          onBilingual: (value) => setState(() {
            _bilingual = value;
            _noLearningWords = false;
            _courseEnded = false;
          }),
          onSecondLang: (value) => setState(() {
            _secondLang = value;
            _noLearningWords = false;
            _courseEnded = false;
          }),
          onHints: (value) => setState(() => _hintsOn = value),
          onTheme: (value) => setState(() {
            _theme = value;
            _noLearningWords = false;
            _courseEnded = false;
            if (!languageLearningPilot) {
              _game = _classicGame();
              _round = _game!.next();
            }
          }),
          ladder: _ladder,
          onLanguage: (lang) {
            if (_preparingStart) return;
            setState(() {
              _draftLanguage.value = lang;
              _noLearningWords = false;
            _courseEnded = false;
            });
          },
          onLevel: (level) {
            if (_preparingStart) return;
            setState(() {
              _ladder.selectForSetup(level);
              _noLearningWords = false;
            _courseEnded = false;
              if (!languageLearningPilot) _game = _classicGame();
            });
            if (!languageLearningPilot) _nextWord();
          },
        ),
      );
    }
    if (_roundOutcome != null || _finishing) {
      return GameShell(title: L.t('anagrams'), field: (_, _) => _outcomeView());
    }
    final playing = round!;
    return GameShell(
      title: L.t('anagrams'),
      timeProgress: _level.wordSec > 0 && !_bilingualActive
          ? GameTimeProgress.fromRemaining(
              remainingMs: _secLeft * 1000,
              totalMs: _level.wordSec * 1000,
            )
          : null,
      // Кнопка разбора — только там, где он есть: первые уровни и слово, которое
      // разбирается. Нет шагов — нет и кнопки (каркас скрывает её сам при null).
      onLesson: _ladder.level <= 3 && _lessonSteps.length > 1
          ? _openLesson
          : null,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('round'),
          value: '${_trial + 1}/$_trialsTotal',
          icon: Icons.tag,
        ),
        HudItem(
          label: L.t('hud_correct'),
          value: '$_solved',
          icon: Icons.check_circle_outline,
        ),
        if (_learningStep case final step?)
          HudItem(
            label: L.t('language'),
            value: _languageNames.name(step.lang),
            icon: Icons.translate,
          ),
        if (_level.wordSec > 0 && !_bilingualActive)
          HudItem(
            label: L.t('timeLeftLabel'),
            value: '$_secLeft${L.t('secShort')}',
            icon: Icons.timer_outlined,
          ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: AnagramBoard(
          target: playing.target,
          letters: playing.letters,
          textDirection: _roundDirection,
          picked: _picked,
          fieldHeight: h,
          revealed: _revealed,
          wrong: _wrong,
          hint: widget.courseConfig?.kind == AnagramCourseKind.foreign
              ? _courseDeal?.translations[playing.target.toLowerCase()]
              : _trailPrompt?.text,
          onPick: _pick,
        ),
      ),
      // Служебное — значками под полем: подсказка тратит ресурс, перемешивание
      // трогает игру. Ответ игрока живёт ниже, в липком низу.
      auxRow: AuxBar(
        children: [
          if (_hintsOn)
            AuxAction(
              icon: Icons.lightbulb_outline,
              label: L.t('btn_hint'),
              tint: const Color(0xFFB45309),
              count: _hintsLeft,
              onPressed: _hintsLeft > 0 ? _hint : null,
            ),
          AuxAction(
            icon: Icons.shuffle,
            label: L.t('shuffleBtn'),
            onPressed: _shuffle,
          ),
          AuxAction(
            icon: Icons.skip_next_outlined,
            label: L.t('skip'),
            onPressed: _giveUp,
          ),
          // Выбор режима — иначе остальные три игры анаграмм недостижимы (см. mode_switch.dart).
          if (anagramModeSwitchShown)
            anagramModeAction(context, widget.state, AnagramMode.classic),
        ],
      ),
      toolbar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('anagrams-reset'),
                onPressed: _picked.isEmpty ? null : _reset,
                icon: const Icon(Icons.backspace_outlined),
                label: Text(L.t('clear')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('anagrams-check'),
                onPressed: _picked.isEmpty ? null : _check,
                icon: const Icon(Icons.done),
                label: Text(L.t('check')),
              ),
            ),
          ],
        ),
      ),
      pauseActions: [
        PauseAction(
          label: L.t('shuffleBtn'),
          icon: Icons.shuffle,
          onPressed: _shuffle,
        ),
        PauseAction(
          label: L.t('skip'),
          icon: Icons.skip_next_outlined,
          onPressed: _giveUp,
        ),
        if (!anagramWordLangFromStep())
          anagramWordLangAction(
            context,
            widget.state,
            AnagramMode.classic,
            _lang,
          ),
      ],
    );
  }
}

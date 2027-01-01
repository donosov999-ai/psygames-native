import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'course/catalog.dart';
import 'course/draft_store.dart';
import 'course/model.dart';
import 'course/runtime.dart';
import 'crossword.dart';
import 'crossword_board.dart';
import 'mode_switch.dart';
import 'model.dart';
import 'puzzle_learning.dart';
import 'setup.dart';
import 'teach.dart';
import 'word_lang.dart';

/// Экран «Кроссворд» — третий режим анаграмм.
///
/// Слова из одного набора букв вписаны в сетку и пересекаются: открытая буква —
/// половина соседнего слова. Порядок свободный, лимита времени нет.
class CrosswordScreen extends StatefulWidget {
  const CrosswordScreen({
    super.key,
    required this.state,
    this.locale,
    this.courseConfig,
    this.courseAutoStart = false,
  });

  final SharedState state;
  final AnagramCourseConfig? courseConfig;
  final bool courseAutoStart;

  /// Язык слов. Не задан — [anagramWordLang]; пробы задают его явно.
  final String? locale;

  @override
  State<CrosswordScreen> createState() => _CrosswordScreenState();
}

class _CrosswordScreenState extends State<CrosswordScreen> {
  /// Отклик хода — через общий выключатель «Вибрация» (образец «Матрицы памяти», задача 792432f8).
  late final AppHaptics _haptics = AppHaptics(widget.state);
  late LevelLadder _ladder;
  late String _lang =
      widget.locale ??
      widget.courseConfig?.targetLanguage ??
      anagramWordLang(widget.state, AnagramMode.cross);
  final _draftLanguage = AnagramLanguageDraft();
  WordBank? _bank;
  bool _ready = false;
  bool get _generated =>
      languageLearningPilot && const {'ar', 'zh', 'hi'}.contains(_lang);
  TextDirection? get _gridDirection =>
      _generated && _lang == 'ar' ? TextDirection.rtl : null;
  Crossword? _cw;
  WordPack? _lastPack;
  List<String> _letters = const [];
  bool _started = !languageLearningPilot && GamePreset.autostart;
  bool _starting = false;
  PuzzleLearning? _learning;
  AnagramCourseContent? _courseContent;
  AnagramDeal? _courseDeal;

  final List<int> _picked = [];
  final List<String> _found = [];
  final Map<String, int> _opened = {};
  bool _wrong = false;
  int _hintsUsed = 0;
  int _misses = 0;
  final _attemptTime = GameAttemptTime();
  bool _finishing = false;
  bool _continuing = false;
  int? _completedLevel;
  bool _countedWin = false;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: widget.courseConfig?.progressId ?? 'anagrams_cross',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    await _loadContent();
    if (mounted && (widget.courseAutoStart && _cw != null ||
        languageLearningPilot && GamePreset.autostart)) {
      await _start();
    }
  }

  Future<void> _loadContent() async {
    final courseConfig = widget.courseConfig;
    if (courseConfig != null) {
      final content = await AnagramCourseContent.load(courseConfig);
      final deal = await content.deal(_ladder.level);
      if (!mounted) return;
      setState(() {
        _courseContent = content;
        _courseDeal = deal;
        _learning = null;
        _bank = null;
        _ready = true;
        _deal(personalize: false);
      });
      await _restoreCourseDraft();
      return;
    }
    final bank = _generated ? null : await WordBank.load(_lang);
    _learning = null;
    if (languageLearningPilot && (_generated || bank?.locale == _lang)) {
      final learning = PuzzleLearning(widget.state, _lang);
      await learning.load();
      _learning = learning;
    }
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _ready = true;
      _deal(personalize: false);
    });
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (widget.courseConfig != null) {
        setState(() => _started = _cw != null);
        _attemptTime.restart();
        if (!_started) {
          await showCourseEmpty(
            context,
            _courseContent?.isTerminal(_ladder.level) ?? Future.value(false),
          );
          return;
        }
        await _courseContent!.record(_courseDeal!, _ladder.level);
        if (mounted) announceAnagramCourseStart(context);
        return;
      }
      final nextLang = _draftLanguage.of(_lang);
      if (nextLang != _lang) {
        _lang = nextLang;
        await _loadContent();
        if (!mounted) return;
      }
      final learning = _learning;
      if (learning != null && !await learning.prepare(context)) return;
      if (!mounted) return;
      setState(() {
        if (learning != null) _deal();
        _started = _cw != null;
        _attemptTime.restart();
      });
      if (!_started && _generated) showLearningEmpty(context);
      if (_started) await _draftLanguage.save(widget.state, _lang);
    } finally {
      _starting = false;
    }
  }

  /// Раздача уровня: сетка детерминирована уровнем — тем же, что служит зерном.
  void _deal({bool personalize = true}) {
    final previous = _lastPack;
    final level = _ladder.level;
    final bank = _bank;
    final original = bank?.packForLevel(level);
    if (widget.courseConfig != null) {
      final deal = _courseDeal;
      _lastPack = deal == null
          ? null
          : WordPack(base: deal.tiles.join(), words: deal.targets);
      _cw = deal == null ? null : _courseContent!.catalog.crosswordFor(deal);
      if (deal != null && !_courseContent!.catalog.isConstructible(deal)) {
        _cw = null;
      }
    } else if (_generated) {
      final result = _learning?.dealSharedCrossword(
        level,
        previous: _started ? previous : null,
      );
      _lastPack = result?.pack;
      _cw = result?.grid;
    } else if (original != null) {
      final grids = <WordPack, Crossword>{};
      Crossword grid(WordPack pack) => grids.putIfAbsent(
        pack,
        () => buildCrossword(crossWordsOfLevel(pack, level), level),
      );
      final pack =
          (personalize ? _learning : null)?.deal(
            bank!.ladder(),
            level,
            (pack) => crossWordsOfLevel(pack, level),
            previous: _started ? previous : null,
            confirmedSolutions: (pack) =>
                grid(pack).words.map((word) => word.word),
          ) ??
          original;
      _lastPack = pack;
      _cw = grid(pack);
    }
    final pack = _lastPack;
    _letters = pack == null ? const [] : allWordsLetters(pack, level);
    _picked.clear();
    _found.clear();
    _opened.clear();
    _hintsUsed = 0;
    _misses = 0;
    _attemptTime.restart();
    _wrong = false;
    _finishing = false;
    _completedLevel = null;
    _countedWin = false;
    // Новая сетка — отметка разбора снимается: следующая партия зачётная.
    if (_started || !identical(previous, pack)) LessonUsed.reset();
  }

  int get _hintsLeft => crossHintsAtLevel(_ladder.level) - _hintsUsed;

  String get _draft => [for (final i in _picked) _letters[i]].join();

  Future<void> _restoreCourseDraft() async {
    final config = widget.courseConfig;
    final deal = _courseDeal;
    if (config == null || deal == null) return;
    final draft = await CourseDraftStore(widget.state)
        .load(config, deal.mode, _ladder.level);
    if (!mounted || draft == null) return;
    final targets = deal.targets.map((word) => word.toUpperCase()).toSet();
    setState(() {
      _found
        ..clear()
        ..addAll(
          draft.found.map((word) => word.toUpperCase()).where(targets.contains),
        );
      _opened
        ..clear()
        ..addEntries(
          draft.opened.entries.where(
            (entry) => targets.contains(entry.key.toUpperCase()),
          ),
        );
      _picked
        ..clear()
        ..addAll(
          draft.picked.where((index) => index >= 0 && index < _letters.length),
        );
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
        found: List.of(_found),
        opened: Map.of(_opened),
      ),
    );
  }

  void _pick(int i) {
    if (_finishing || _picked.contains(i)) return;
    setState(() {
      _picked.add(i);
      _wrong = false;
    });
    unawaited(_saveCourseDraft());
  }

  /// Сдача: слово засчитывается, только если оно есть В СЕТКЕ.
  ///
  /// ⚠️ Настоящее слово, которого в сетке нет, здесь не бонус, а промах — в этом
  /// режиме ищут именно размещённые слова, и зачесть постороннее значило бы
  /// сказать человеку «угадал», не открыв ни одной клетки.
  Future<void> _submit() async {
    final cw = _cw;
    if (cw == null || _finishing || _draft.isEmpty) return;
    final word = _draft.toUpperCase();
    if (crosswordHas(cw, word) && !_found.contains(word)) {
      setState(() {
        _found.add(word);
        _picked.clear();
      });
      final complete = crosswordSolved(cw, _found);
      if (complete) _finishing = true;
      complete ? _haptics.win() : _haptics.hit();
      final learning = _learning;
      if (learning != null &&
          !LessonUsed.inRound &&
          !_opened.containsKey(word)) {
        await learning.record(word);
        if (!mounted) return;
      }
      if (complete) {
        final played = _ladder.level;
        final counted = await _report();
        if (widget.courseConfig != null) {
          await CourseDraftStore(widget.state)
              .clear(widget.courseConfig!, AnagramMode.cross, played);
        }
        if (!mounted) return;
        if (!GamePreset.isWarmup && !GamePreset.isTransit) {
          setState(() {
            _completedLevel = played;
            _countedWin = counted;
          });
        } else {
          await _nextRound();
        }
      }
    } else {
      _haptics.miss();
      _misses++;
      setState(() => _wrong = true);
    }
    if (!_finishing) unawaited(_saveCourseDraft());
  }

  /// Итог партии: до 01.01.2027 победа уходила без полей, и в статистике стояло
  /// «0 очков, 0 секунд» (8ad58eb1). Звёзды — правило веба: подсказка стоит как промах.
  /// Шаг зарядки сверяет режим и сложность дословно — у него подпись ставит лестница.
  Future<bool> _report() {
    _attemptTime.stop();
    final level = _ladder.level;
    return _ladder.win(
      score: _found.length * 100,
      timeSeconds: _attemptTime.seconds,
      errors: _misses,
      stars: LevelLadder.starsForErrors(_hintsUsed),
      mode: GamePreset.isPreset ? null : 'lvl$level',
      difficulty: GamePreset.isPreset ? null : '${_found.length} words',
      details: {'level': level, 'hits': _found.length, 'errors': _misses, 'hint_uses': _hintsUsed},
    );
  }

  Future<void> _nextRound() async {
    // Двойное «Далее» не должно продолжать курс дважды: захват синхронный,
    // до первого await; повторный вызов выходит сразу.
    if (_continuing) return;
    _continuing = true;
    try {
      final config = widget.courseConfig;
      if (config != null &&
          await continueAnagramCourse(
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
      if (config != null) _courseDeal = null;
      setState(() {
        if (_completedLevel case final played?
            when !_countedWin || _ladder.lastUnlock?.from != played) {
          _ladder.selectForSetup(played);
        }
        _deal();
        if (_cw == null) _started = false;
      });
      await _restoreCourseDraft();
    } finally {
      _continuing = false;
    }
  }

  void _hint() {
    final cw = _cw;
    if (cw == null || _finishing || _hintsLeft <= 0) return;
    final h = crosswordHint(cw, _found, _opened);
    if (h == null) return;
    setState(() {
      _hintsUsed++;
      _opened[h.word] = h.opened;
    });
    unawaited(_saveCourseDraft());
  }

  void _shuffle() {
    setState(() {
      _letters = [..._letters]..shuffle();
      _picked.clear();
    });
    unawaited(_saveCourseDraft());
  }

  void _clear() {
    setState(() {
      _picked.clear();
      _wrong = false;
    });
    unawaited(_saveCourseDraft());
  }

  /* ═══════════ РАЗБОР ПО ШАГАМ: ПЕРЕСЕЧЕНИЯ ═══════════
   *
   * Приём — в `teach.dart` (`crosswordLesson`): первым самое перекрёстное слово,
   * дальше — где уже открыто больше всего букв. Доступность — как у остальных
   * режимов анаграмм: первые три уровня.
   */
  List<CrossTeachStep> get _lessonSteps {
    final cw = _cw;
    if (cw == null) return const [];
    return crosswordLesson(cw, _letters);
  }

  Future<void> _openLesson() async {
    final cw = _cw;
    final steps = _lessonSteps;
    if (cw == null || steps.length < 2) return;
    LessonUsed.mark();
    final letters = [..._letters];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('anagramCrossword'),
          steps: [
            for (final s in steps)
              LessonStep(text: teachCrossText(s, L.t), payload: s),
          ],
          board: (context, side, shown) {
            // Как у остальных разборов каркаса: на шаге i открыты слова шагов ДО него,
            // а плитки последнего найденного подсвечены на колесе.
            final found = <String>[
              for (var i = 0; i < shown && i < steps.length; i++)
                if (steps[i].word.isNotEmpty) steps[i].word,
            ];
            final last = shown > 0 && shown <= steps.length
                ? steps[shown - 1].place
                : const <int>[];
            return CrosswordBoard(
              crossword: cw,
              textDirection: _gridDirection,
              letters: letters,
              picked: last,
              revealed: crosswordRevealed(cw, found),
              fieldHeight: side,
              onPick: (_) {},
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cw = _cw;
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_started || cw == null) {
      return GameShell(
        title: L.t('anagramCrossword'),
        allowPause: false,
        startAction: GameStartAction(onTap: _start, announceRound: widget.courseConfig == null),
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
          mode: AnagramMode.cross,
          level: _ladder.level,
          lang: _draftLanguage.of(_lang),
          height: h,
          packCount: _bank?.packCount,
          learning: _generated,
          ladder: _ladder,
          onLanguage: (lang) {
            if (!_starting) setState(() => _draftLanguage.value = lang);
          },
          onLevel: (level) {
            if (_starting) return;
            setState(() {
              _ladder.selectForSetup(level);
              _deal(personalize: false);
            });
          },
        ),
      );
    }
    return GameShell(
      title: L.t('anagramCrossword'),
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
          label: L.t('label_found'),
          value: '${_found.length}/${cw.words.length}',
          icon: Icons.check_circle_outline,
        ),
      ],
      field: (context, h) => CrosswordBoard(
        crossword: cw,
        textDirection: _gridDirection,
        letters: _letters,
        picked: _picked,
        revealed: crosswordRevealed(cw, _found, _opened),
        wrong: _wrong,
        translations: _courseDeal?.translations ?? const {},
        fieldHeight: h,
        onPick: _pick,
      ),
      auxRow: AuxBar(
        children: [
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
          // Выбор режима — иначе остальные три игры анаграмм недостижимы (см. mode_switch.dart).
          if (anagramModeSwitchShown)
            anagramModeAction(context, widget.state, AnagramMode.cross),
        ],
      ),
      toolbar: _completedLevel != null
          ? LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _countedWin,
              playedLevel: _completedLevel!,
              ladder: _ladder,
              score:
                  '${L.t('label_found')} · ${_found.length}/${cw.words.length}',
              next: _nextRound,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('crossword-clear'),
                      onPressed: _picked.isEmpty ? null : _clear,
                      icon: const Icon(Icons.backspace_outlined),
                      label: Text(L.t('clear')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('crossword-check'),
                      onPressed: _picked.isEmpty
                          ? null
                          : () {
                              _submit();
                            },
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
        if (!anagramWordLangFromStep())
          anagramWordLangAction(
            context,
            widget.state,
            AnagramMode.cross,
            _lang,
          ),
      ],
    );
  }
}

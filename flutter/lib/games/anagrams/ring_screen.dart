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
import 'mode_switch.dart';
import 'puzzle_learning.dart';
import 'ring.dart';
import 'ring_board.dart';
import 'setup.dart';
import 'teach.dart';
import 'word_lang.dart';

/// Экран «Слово-квадрат» — четвёртый и последний режим анаграмм.
///
/// Четыре слова по краям квадрата из одного банка; соседние делят угол. Трудность
/// растёт не длиной — сторона всегда пять, — а числом ЛОЖНЫХ КАНДИДАТОВ: слов,
/// которые из того же банка почти складываются.
class RingScreen extends StatefulWidget {
  const RingScreen({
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
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen> {
  /// Отклик хода — через общий выключатель «Вибрация» (образец «Матрицы памяти», задача 792432f8).
  late final AppHaptics _haptics = AppHaptics(widget.state);
  late LevelLadder _ladder;
  late String _lang =
      widget.locale ??
      widget.courseConfig?.targetLanguage ??
      anagramWordLang(widget.state, AnagramMode.square);
  final _draftLanguage = AnagramLanguageDraft();
  RingPacks? _packs;
  bool _ready = false;
  bool get _generated =>
      languageLearningPilot &&
      !RingPacks.locales.contains(_lang) &&
      L.locales.contains(_lang);
  Ring? _ring;
  List<String> _letters = const [];
  bool _started = !languageLearningPilot && GamePreset.autostart;
  bool _starting = false;
  PuzzleLearning? _learning;
  AnagramCourseContent? _courseContent;
  AnagramDeal? _courseDeal;

  final List<int> _picked = [];
  final Set<String> _solved = {};
  bool _wrong = false;
  int _hintsUsed = 0;
  int _misses = 0;
  final _attemptTime = GameAttemptTime();
  bool _finishing = false;
  bool _continuing = false;
  int? _completedLevel;
  bool _countedWin = false;

  static const _hintsPerRound = 2;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: widget.courseConfig?.progressId ?? 'anagrams_square',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    await _loadContent();
    if (mounted && (widget.courseAutoStart && _ring != null ||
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
        _packs = null;
        _learning = null;
        _ready = true;
        _deal(personalize: false);
      });
      await _restoreCourseDraft();
      return;
    }
    final packs = _generated ? null : await RingPacks.load(_lang);
    _learning = null;
    if (languageLearningPilot && (_generated || packs?.locale == _lang)) {
      final learning = PuzzleLearning(
        widget.state,
        _lang,
        preserveSpelling: _generated,
      );
      await learning.load();
      _learning = learning;
    }
    if (!mounted) return;
    setState(() {
      _packs = packs;
      _ready = true;
      if (packs != null) {
        _deal(personalize: false);
      } else {
        _ring = null;
      }
    });
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (widget.courseConfig != null) {
        setState(() => _started = _ring != null);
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
        _started = _ring != null;
        _attemptTime.restart();
      });
      if (!_started && _generated) showLearningEmpty(context);
      if (_started) await _draftLanguage.save(widget.state, _lang);
    } finally {
      _starting = false;
    }
  }

  void _deal({bool personalize = true}) {
    final previous = _ring;
    final packs = _packs;
    final level = _ladder.level;
    final learning = personalize ? _learning : null;
    final deal = _courseDeal;
    final ring = widget.courseConfig != null
        ? deal == null
              ? null
              : Ring(
                  top: deal.targets[0],
                  right: deal.targets[1],
                  bottom: deal.targets[2],
                  left: deal.targets[3],
                  bank: List.of(deal.tiles),
                )
        : _generated
        ? learning?.dealSharedRing(level, previous: previous)
        : learning?.deal(
                packs!.ladder,
                level,
                (ring) => ring.words,
                previous: _started ? previous : null,
              ) ??
              packs?.ringForLevel(level);
    _ring = ring;
    _letters = [...?ring?.bank];
    _picked.clear();
    _solved.clear();
    _hintsUsed = 0;
    _misses = 0;
    _attemptTime.restart();
    _wrong = false;
    _finishing = false;
    _completedLevel = null;
    _countedWin = false;
    // Новое кольцо — отметка разбора снимается: следующая партия зачётная.
    if (_started || !identical(previous, ring)) LessonUsed.reset();
  }

  String get _draft => [for (final i in _picked) _letters[i]].join();

  Future<void> _restoreCourseDraft() async {
    final config = widget.courseConfig;
    final deal = _courseDeal;
    if (config == null || deal == null) return;
    final draft = await CourseDraftStore(widget.state)
        .load(config, deal.mode, _ladder.level);
    if (!mounted || draft == null) return;
    setState(() {
      _solved
        ..clear()
        ..addAll(draft.solved.where(Ring.sides.contains));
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
      CourseDraft(picked: List.of(_picked), solved: Set.of(_solved)),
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

  /// Какой стороне принадлежит слово. Одно слово может стоять сразу на двух
  /// сторонах (у симметричных квадратов) — засчитываем первую незакрытую.
  String? _sideOf(String word) {
    final pairs = {
      'top': _ring!.top,
      'right': _ring!.right,
      'bottom': _ring!.bottom,
      'left': _ring!.left,
    };
    for (final e in pairs.entries) {
      if (e.value.toUpperCase() == word && !_solved.contains(e.key)) {
        return e.key;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    final ring = _ring;
    if (ring == null || _finishing || _draft.isEmpty) return;
    final word = _draft.toUpperCase();
    final side = _sideOf(word);
    if (side == null) {
      _haptics.miss();
      _misses++;
      setState(() => _wrong = true);
      return;
    }
    setState(() {
      _solved.add(side);
      _picked.clear();
    });
    _solved.length == 4 ? _haptics.win() : _haptics.hit();
    if (_learning case final learning? when !LessonUsed.inRound) {
      await learning.record(word);
      if (!mounted) return;
    }
    if (_solved.length < 4) unawaited(_saveCourseDraft());
    await _finishIfComplete();
  }

  Future<void> _finishIfComplete() async {
    if (_solved.length != 4 || _finishing) return;
    _finishing = true; // claim the attempt before awaiting storage/report
    final played = _ladder.level;
    final counted = await _report();
    if (widget.courseConfig != null) {
      await CourseDraftStore(widget.state)
          .clear(widget.courseConfig!, AnagramMode.square, played);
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

  /// Итог партии: до 01.01.2027 победа уходила без полей, и в статистике стояло
  /// «0 очков, 0 секунд» (8ad58eb1). Звёзды — правило веба: промах и подсказка стоят одинаково.
  /// Шаг зарядки сверяет режим и сложность дословно — у него подпись ставит лестница.
  Future<bool> _report() {
    _attemptTime.stop();
    final level = _ladder.level;
    return _ladder.win(
      score: (4 - _hintsUsed) * 100,
      timeSeconds: _attemptTime.seconds,
      errors: _misses,
      stars: LevelLadder.starsForErrors(_misses + _hintsUsed),
      mode: GamePreset.isPreset ? null : 'lvl$level',
      difficulty: GamePreset.isPreset ? null : '${4} words',
      details: {'level': level, 'hits': (4 - _hintsUsed), 'errors': _misses, 'hint_uses': _hintsUsed},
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
        _started = _ring != null;
      });
      await _restoreCourseDraft();
    } finally {
      _continuing = false;
    }
  }

  /// Подсказка открывает СТОРОНУ целиком: открывать по букве в квадрате, где
  /// углы общие, значило бы выдавать и соседнее слово наполовину.
  Future<void> _hint() async {
    final ring = _ring;
    if (ring == null || _finishing || _hintsUsed >= _hintsPerRound) return;
    const order = ['top', 'right', 'bottom', 'left'];
    final next = order.firstWhere(
      (s) => !_solved.contains(s),
      orElse: () => '',
    );
    if (next.isEmpty) return;
    setState(() {
      _hintsUsed++;
      _solved.add(next);
    });
    // The full remaining word was revealed, not solved by the player.
    if (_solved.length == 4) LessonUsed.mark();
    if (_solved.length < 4) unawaited(_saveCourseDraft());
    await _finishIfComplete();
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

  /* ═══════════ РАЗБОР ПО ШАГАМ: РЕДКОЕ НАЧАЛО, ПОТОМ УГЛЫ ═══════════
   *
   * Приём и замер, из которого он выбран, — в `teach.dart` (`ringLesson`).
   * Доступность — как у остальных режимов анаграмм: первые три уровня.
   */
  List<RingTeachStep> get _lessonSteps {
    final ring = _ring;
    final packs = _packs;
    if (ring == null) return const [];
    return ringLesson(ring, packs?.dictionary ?? ring.words);
  }

  Future<void> _openLesson() async {
    final ring = _ring;
    final steps = _lessonSteps;
    if (ring == null || steps.length < 2) return;
    LessonUsed.mark();
    final letters = [..._letters];
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('anagramSquare'),
          steps: [
            for (final s in steps)
              LessonStep(
                text: _generated && s.technique == RingTechnique.look
                    ? L.t('pgStudyFourWordsShareCornersThe')
                    : teachRingText(s, L.t),
                payload: s,
              ),
          ],
          board: (context, side, shown) => RingBoard(
            ring: ring,
            letters: letters,
            picked: const [],
            // Как у остальных разборов каркаса: на шаге i стоят стороны шагов ДО него.
            solved: {
              for (var i = 0; i < shown && i < steps.length; i++)
                if (steps[i].side.isNotEmpty)
                  const {
                    't': 'top',
                    'r': 'right',
                    'b': 'bottom',
                    'l': 'left',
                  }[steps[i].side]!,
            },
            wrong: false,
            showDirections: _generated,
            fieldHeight: side,
            onPick: (_) {},
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ring = _ring;
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_started || ring == null) {
      return GameShell(
        title: L.t('anagramSquare'),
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
          mode: AnagramMode.square,
          level: _ladder.level,
          lang: _draftLanguage.of(_lang),
          height: h,
          ringCount: _packs?.rings.length,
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
      title: L.t('anagramSquare'),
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
          value: '${_solved.length}/4',
          icon: Icons.check_circle_outline,
        ),
      ],
      field: (context, h) => RingBoard(
        ring: ring,
        letters: _letters,
        picked: _picked,
        solved: _solved,
        wrong: _wrong,
        showDirections: _generated,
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
            count: _hintsPerRound - _hintsUsed,
            onPressed: !_finishing && _hintsUsed < _hintsPerRound
                ? _hint
                : null,
          ),
          AuxAction(
            icon: Icons.shuffle,
            label: L.t('shuffleBtn'),
            onPressed: _shuffle,
          ),
          // Выбор режима — иначе остальные три игры анаграмм недостижимы (см. mode_switch.dart).
          if (anagramModeSwitchShown)
            anagramModeAction(context, widget.state, AnagramMode.square),
        ],
      ),
      toolbar: _completedLevel != null
          ? LevelResult.rankedRound(
              layout: GameOutcomeLayout.inline,
              passed: true,
              countedWin: _countedWin,
              playedLevel: _completedLevel!,
              ladder: _ladder,
              score: '${L.t('label_found')} · ${_solved.length}/4',
              next: _nextRound,
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('ring-clear'),
                      onPressed: _picked.isEmpty ? null : _clear,
                      icon: const Icon(Icons.backspace_outlined),
                      label: Text(L.t('clear')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('ring-check'),
                      onPressed: _finishing || _picked.isEmpty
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
            AnagramMode.square,
            _lang,
          ),
      ],
    );
  }
}

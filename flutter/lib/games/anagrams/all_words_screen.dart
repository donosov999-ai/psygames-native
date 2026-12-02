import 'package:flutter/material.dart';

import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'all_words_board.dart';
import 'model.dart';
import 'setup.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'puzzle_learning.dart';
import 'teach.dart';
import 'mode_switch.dart';
import 'word_lang.dart';

/// Экран «Все слова» — второй режим анаграмм.
///
/// Из одного набора букв человек ищет ВСЕ слова, которые из него складываются.
/// Число целей и есть трудность: раскладка на шесть закрывается за минуту, на
/// восемнадцать — уже сеанс. Лимита времени здесь нет.
class AllWordsScreen extends StatefulWidget {
  const AllWordsScreen({super.key, required this.state, this.locale});

  final SharedState state;

  /// Язык слов. Не задан — [anagramWordLang]; пробы задают его явно.
  final String? locale;

  @override
  State<AllWordsScreen> createState() => _AllWordsScreenState();
}

class _AllWordsScreenState extends State<AllWordsScreen> {
  /// Отклик хода — через общий выключатель «Вибрация» (образец «Матрицы памяти», задача 792432f8).
  late final AppHaptics _haptics = AppHaptics(widget.state);
  late LevelLadder _ladder;
  late String _lang = widget.locale ?? anagramWordLang(widget.state, AnagramMode.all);
  final _draftLanguage = AnagramLanguageDraft();
  WordBank? _bank;
  bool _ready = false;
  bool get _generated => languageLearningPilot && const {'zh', 'hi'}.contains(_lang);
  WordPack? _pack;
  List<String> _letters = const [];
  bool _started = !languageLearningPilot && GamePreset.autostart;
  bool _starting = false;
  PuzzleLearning? _learning;

  final List<int> _picked = [];
  final List<String> _found = [];
  final List<String> _bonuses = [];
  final Map<String, int> _opened = {};
  bool _wrong = false;
  int _hintsUsed = 0;
  bool _finishing = false;
  int? _completedLevel;
  bool _countedWin = false;

  static const _hintsPerRound = 3;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'anagrams_all', store: SharedLevelStore(widget.state));
    _boot();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    await _loadContent();
    if (mounted && languageLearningPilot && GamePreset.autostart) await _start();
  }

  Future<void> _loadContent() async {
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
        _started = _pack != null;
      });
      if (!_started && _generated) showLearningEmpty(context);
      if (_started) await _draftLanguage.save(widget.state, _lang);
    } finally {
      _starting = false;
    }
  }

  /// Раздача уровня. Раскладка детерминирована уровнем, порядок букв — зерном.
  void _deal({bool personalize = true}) {
    final previous = _pack;
    final level = _ladder.level;
    final bank = _bank;
    final learning = personalize ? _learning : null;
    final original = bank?.packForLevel(level);
    final pack = _generated
        ? _learning?.dealSharedWords(level, previous: _started ? previous : null)
        : learning == null || original == null
        ? original
        : learning.deal(bank!.ladder(), level, (pack) => pack.words,
            previous: _started ? previous : null);
    _pack = pack;
    _letters = pack == null ? const [] : allWordsLetters(pack, _ladder.level);
    _picked.clear();
    _found.clear();
    _bonuses.clear();
    _opened.clear();
    _hintsUsed = 0;
    _wrong = false;
    _finishing = false;
    _completedLevel = null;
    _countedWin = false;
    // Новая раскладка — отметка разбора снимается: следующая партия зачётная.
    if (_started || !identical(previous, pack)) LessonUsed.reset();
  }

  String get _draft => [for (final i in _picked) _letters[i]].join();

  void _pick(int i) {
    if (_finishing || _picked.contains(i)) return;
    setState(() {
      _picked.add(i);
      _wrong = false;
    });
  }

  /// Сдача черновика. Цель — в список, бонус — отдельной строкой, мимо — красным.
  Future<void> _submit() async {
    final pack = _pack;
    if (pack == null || _finishing || _draft.isEmpty) return;
    final word = _draft.toLowerCase();
    final learning = _learning;
    final vocabulary = _bank?.vocabulary();
    final relevant = learning?.isCatalogWord(word) == true;
    final outcome = submitWord(
      pack,
      word,
      _found,
      vocabulary: relevant ? {word} : vocabulary,
    );
    outcome == WordOutcome.target || outcome == WordOutcome.bonus ? _haptics.hit() : _haptics.miss();
    setState(() {
      switch (outcome) {
        case WordOutcome.target:
          _found.add(word);
          _picked.clear();
        case WordOutcome.bonus:
          if (!_bonuses.contains(word)) _bonuses.add(word);
          _picked.clear();
        case WordOutcome.repeat:
        case WordOutcome.miss:
          _wrong = true;
      }
    });
    final complete = allFound(pack, _found);
    if (complete) _finishing = true;
    if (learning != null &&
        (outcome == WordOutcome.target || outcome == WordOutcome.bonus) &&
        !LessonUsed.inRound &&
        !_opened.containsKey(word)) {
      await learning.record(word);
      if (!mounted) return;
    }
    if (complete) {
      _haptics.win();
      final played = _ladder.level;
      final counted = await _ladder.win();
      if (!mounted) return;
      if (!GamePreset.isWarmup && !GamePreset.isTransit) {
        setState(() {
          _completedLevel = played;
          _countedWin = counted;
        });
      } else {
        _nextRound();
      }
    }
  }

  void _nextRound() => setState(() {
    if (_completedLevel case final played?
        when !_countedWin || _ladder.lastUnlock?.from != played) {
      _ladder.selectForSetup(played);
    }
    _deal();
    if (_pack == null) _started = false;
  });

  /// Подсказка приоткрывает ОДНУ букву самого короткого незакрытого слова.
  void _hint() {
    final pack = _pack;
    if (pack == null || _finishing || _hintsUsed >= _hintsPerRound) return;
    final h = allWordsHint(pack, _found, _opened);
    if (h == null) return;
    setState(() {
      _hintsUsed++;
      _opened[h.word] = h.opened;
    });
  }

  void _shuffle() => setState(() {
        _letters = [..._letters]..shuffle();
        _picked.clear();
      });

  void _clear() => setState(() {
        _picked.clear();
        _wrong = false;
      });

  /* ═══════════ РАЗБОР ПО ШАГАМ: СЕМЬИ ПО НАЧАЛУ ═══════════
   *
   * Приём и замер, из которого он выбран, — в `teach.dart` (`allWordsLesson`).
   * Доступность — как у классики: первые три уровня. Дальше человек приём знает,
   * а показ всех слов колеса только отнимает у него поиск.
   */
  List<AllWordsTeachStep> get _lessonSteps {
    final pack = _pack;
    if (pack == null) return const [];
    return allWordsLesson(
      pack.words,
      _letters,
      graphemes: pack.tiles != null,
      allowIndependent: languageLearningPilot,
    );
  }

  Future<void> _openLesson() async {
    final pack = _pack;
    final steps = _lessonSteps;
    if (pack == null || steps.length < 2) return;
    LessonUsed.mark();
    final letters = [..._letters];
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('anagramAllWords'),
        steps: [
          for (final s in steps)
            LessonStep(
              text: s.word.isEmpty && s.n == 0
                  ? L.t('pgStudyTheseWordsHaveNoShared')
                  : teachAllWordsText(s, L.t),
              payload: s,
            ),
        ],
        board: (context, side, shown) {
          // Как у остальных разборов каркаса: на шаге i видно всё, что сделали шаги
          // ДО него. Последнее найденное слово ещё и подсвечено на колесе — видно,
          // из каких плиток оно сложилось.
          final found = <String>[
            for (var i = 0; i < shown && i < steps.length; i++)
              if (steps[i].word.isNotEmpty) steps[i].word,
          ];
          final last = shown > 0 && shown <= steps.length ? steps[shown - 1].place : const <int>[];
          return AllWordsBoard(
            pack: pack,
            letters: letters,
            picked: last,
            found: found,
            opened: const {},
            bonuses: const [],
            wrong: false,
            fieldHeight: side,
            onPick: (_) {},
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pack = _pack;
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_started || pack == null) {
      return GameShell(
        title: L.t('anagramAllWords'),
        allowPause: false,
        startAction: GameStartAction(onTap: _start),
        onLesson: _draftLanguage.of(_lang) == _lang &&
            _ladder.level <= 3 && _lessonSteps.length > 1 ? _openLesson : null,
        hud: [HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined)],
        field: (context, h) => AnagramSetup(
          state: widget.state,
          mode: AnagramMode.all,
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
      title: L.t('anagramAllWords'),
      onLesson: _ladder.level <= 3 && _lessonSteps.length > 1 ? _openLesson : null,
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(
          label: L.t('label_found'),
          value: '${_found.length}/${pack.words.length}',
          icon: Icons.check_circle_outline,
        ),
        if (_bonuses.isNotEmpty)
          HudItem(label: L.t('anagramBonusJar'), value: '${_bonuses.length}', icon: Icons.star_outline),
      ],
      field: (context, h) => AllWordsBoard(
        pack: pack,
        letters: _letters,
        picked: _picked,
        found: _found,
        opened: _opened,
        bonuses: _bonuses,
        wrong: _wrong,
        fieldHeight: h,
        onPick: _pick,
      ),
      auxRow: AuxBar(children: [
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: L.t('btn_hint'),
          tint: const Color(0xFFB45309),
          count: _hintsPerRound - _hintsUsed,
          onPressed: _hintsUsed < _hintsPerRound ? _hint : null,
        ),
        AuxAction(icon: Icons.shuffle, label: L.t('shuffleBtn'), onPressed: _shuffle),
        // Выбор режима — иначе остальные три игры анаграмм недостижимы (см. mode_switch.dart).
        if (anagramModeSwitchShown) anagramModeAction(context, widget.state, AnagramMode.all),
      ]),
      toolbar: _completedLevel != null ? LevelResult.rankedRound(
        layout: GameOutcomeLayout.inline,
        passed: true,
        countedWin: _countedWin,
        playedLevel: _completedLevel!,
        ladder: _ladder,
        score: '${L.t('label_found')} · ${_found.length}/${pack.words.length}',
        next: _nextRound,
      ) : Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('all-words-clear'),
                onPressed: _picked.isEmpty ? null : _clear,
                icon: const Icon(Icons.backspace_outlined),
                label: Text(L.t('clear')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('all-words-check'),
                onPressed: _picked.isEmpty ? null : () { _submit(); },
                icon: const Icon(Icons.done),
                label: Text(L.t('check')),
              ),
            ),
          ],
        ),
      ),
      pauseActions: [
        PauseAction(label: L.t('shuffleBtn'), icon: Icons.shuffle, onPressed: _shuffle),
        if (!anagramWordLangFromStep()) anagramWordLangAction(context, widget.state, AnagramMode.all, _lang),
      ],
    );
  }
}

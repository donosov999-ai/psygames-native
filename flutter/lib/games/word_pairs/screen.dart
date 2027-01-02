/// «ПАРЫ СЛОВ» НА ОБЩЕМ КАРКАСЕ.
///
/// Круг: показ пар с обратным отсчётом → соединение вразнобой → итог.
///
/// 🔴 ПРАВЫЙ СТОЛБЕЦ ПЕРЕМЕШАН, И ЭТО САМО ЗАДАНИЕ. Оставь его в порядке
/// показа — и пары читались бы построчно, без памяти вовсе.
///
/// ⚠️ ВРЕМЯ ОГРАНИЧИВАЕТ ТОЛЬКО ПОКАЗ. Соединение временем не ограничено:
/// число ошибок и так ограничено, а торопить на этапе, где человек вспоминает, —
/// значит мерить скорость пальца вместо памяти.
library;

import 'dart:async';
import 'dart:math' show Random;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/preset_cap.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import '../mnemonics_practice/content.dart';
import 'learning_pairs.dart';
import 'lesson.dart';
import 'model.dart';

class WordPairsScreen extends StatefulWidget {
  const WordPairsScreen({
    super.key,
    required this.state,
    this.content,
    this.mode = 'random',
  });

  final SharedState state;

  /// Подставляется пробой: она не ходит в ассеты.
  final WordPairsContent? content;
  final String mode;

  @override
  State<WordPairsScreen> createState() => _WordPairsScreenState();
}

class _WordPairsScreenState extends State<WordPairsScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  bool _settled = false;
  bool _counted = false;
  WordPairsContent? _content;
  WordPairsSession? _session;

  /// Открыто для пробы: ей нужно знать, какая пара где, чтобы соединять верно.
  WordPairsSession? get session => _session;
  bool _booting = true;
  int _leftMs = 0;
  final _attemptTime = GameAttemptTime();
  GameTimer? _timer;
  bool _starting = false;
  bool _practice = false;
  late final _practiceContent = MnemonicsPracticeContent.load();
  MnemonicsPracticeContent? _eventPractice;
  int _eventRound = 0;
  TrailCheckpoint? _guestResume;
  int? _guestSeed;
  final _recognitionWrites = <Future<void>>[];
  bool get _shared =>
      languageLearningPilot && widget.content == null && _guestSeed == null;
  bool get _study => _shared && _mode == 'translation';
  late final _learning = LearningStore(widget.state, now: DateTime.now);
  List<Map<String, String>> _catalog = const [];
  LangNames _names = LangNames.empty;

  String get _anchor {
    final anchor = learningAnchor(widget.state);
    return anchor != _target ? anchor : (_target == 'en' ? 'ru' : 'en');
  }

  /// Режим и язык перевода. 🔴 До 30.09.2026 режим приходил только параметром, а перехват строит
  /// экран без него — «Перевод» в приложении был НЕДОСТИЖИМ, шаг зарядки с mode=translation
  /// молча играл случайные пары. Теперь: шаг зарядки → иначе выбор на настройке (как в вебе).
  late String _mode = widget.mode;
  String _target = 'en';

  /// Шаг зарядки показывает пары без лимита времени (веб: «ручной pairCount, без лимита»).
  bool _unlimited = false;

  /// Ключ запаса невиданного: свой у каждого режима — иначе игра в один режим
  /// выедала бы материал другого.
  String get _poolKey => 'word_pairs_${_mode}_${L.locale}';

  /// Языки перевода: со словарём и не язык интерфейса.
  List<({String code, String name})> get _targets => [
    for (final l
        in _content?.targetLanguages ?? const <({String code, String name})>[])
      if (_shared || l.code != L.locale) l,
  ];

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'word_pairs',
      store: SharedLevelStore(widget.state),
      maxLevel: 15,
    );
    _guestResume = TrailCheckpoint.current(widget.state, host: 'mnemonics_trail');
    if (_guestResume != null) {
      _guestSeed = int.tryParse(GamePreset.str('mnemonicsSeed'));
      if (_guestSeed == null) _guestResume = null;
    }
    _boot();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saveGuest();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    final content =
        widget.content ??
        WordPairsContent.fromJson(
          await loadJsonAsset('assets/word-pairs.json') as Map,
          _shared || _guestSeed != null
              ? const []
              : await loadJsonAsset('assets/vocab/translation-vocab.json')
                    as List,
        );
    if (_shared) {
      _catalog = await loadLearningVocabulary();
      _names = await LangNames.load();
      await _learning.loadCourse();
    }
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _content = content;
      _booting = false;
      final wanted = GamePreset.str('mode', widget.mode);
      _mode = wanted == 'translation' ? 'translation' : 'random';
      final fallback = L.locale == 'en' ? 'es' : 'en';
      final t = GamePreset.str('targetLang', fallback);
      final codes = _targets.map((l) => l.code).toList();
      _target = codes.contains(t)
          ? t
          : (codes.contains(fallback)
                ? fallback
                : (codes.isEmpty ? fallback : codes.first));
    });
    // Шаг зарядки стартует сам (как в вебе: useAutostartWhenReady).
    if (mounted && GamePreset.autostart) await _start(restore: true);
  }

  /// Запас лежит в общем хранилище каркаса — там же, где его видит веб-половина.
  List<String> _readSeen() =>
      widget.state
          .get(_poolKey)
          ?.split('\u0001')
          .where((x) => x.isNotEmpty)
          .toList() ??
      const [];

  Future<void> _writeSeen(List<String> seen) =>
      widget.state.set(_poolKey, seen.join('\u0001'));

  List<LearningWordPair> _choosePairs(int count, {String? workoutId}) =>
      selectLearningWordPairs(
        vocabulary: _catalog,
        store: _learning,
        anchor: _anchor,
        target: _target,
        count: count,
        workoutId: workoutId,
      );

  List<WordPair> _wordPairs(List<LearningWordPair> chosen) => [
    for (final (index, pair) in chosen.indexed)
      WordPair(id: index, left: pair.left, right: pair.right, wordId: pair.id),
  ];

  List<WordPair> _previewPairs(WordPairsContent content) {
    const count = 2;
    if (_study) {
      // Illustrate both selected languages without consulting or spending the
      // student's review queue.
      final samples = <WordPair>[];
      for (final entry in _catalog) {
        final left = entry[_anchor]?.trim();
        final right = entry[_target]?.trim();
        if (left == null || left.isEmpty || right == null || right.isEmpty) continue;
        if (samples.any((pair) => pair.left == left || pair.right == right)) continue;
        samples.add(WordPair(id: samples.length, left: left, right: right));
        if (samples.length == count) break;
      }
      return samples;
    }
    return WordPairsSession.build(
      content: content,
      locale: L.locale,
      targetLocale: _target,
      mode: _mode,
      level: _ladder.level,
      seen: const [],
      pairCount: count,
      random: Random(600 + _ladder.level),
    ).session.pairs;
  }

  void _openEventPractice(MnemonicsPracticeContent content) {
    if (_starting) return;
    _eventPractice = content;
    _eventRound = 0;
    _playEventRound(content);
  }

  void _playEventRound(MnemonicsPracticeContent content) {
    _timer?.cancel();
    _answerFeedback.clear();
    _attemptTime.restart();
    final pairs = content.eventPairs(_eventRound);
    final round = WordPairsSession(
      pairs: pairs,
      level: 1,
      memorizeMs: 0,
      random: Random(201 + _eventRound),
    );
    // A matched row must never make the whole exercise answerable by row.
    if (round.right.asMap().entries.every((e) => e.value == pairs[e.key].right)) {
      round.right = [...round.right.skip(1), round.right.first];
    }
    setState(() {
      _session = round;
      _unlimited = true;
    });
  }

  void _closeEventPractice() {
    _attemptTime.stop();
    _answerFeedback.clear();
    setState(() {
      _eventPractice = null;
      _session = null;
    });
  }

  Future<void> _start({bool restore = false}) async {
    if (_eventPractice case final content?) {
      _playEventRound(content);
      return;
    }
    if (_starting || _content == null) return;
    _starting = true;
    try {
      await _startRound(restore: restore);
    } finally {
      _starting = false;
    }
  }

  bool _matchesStudy(String target) =>
      _study &&
      _target == target &&
      _learning.profile == widget.state.activeProfile;

  Future<void> _startRound({required bool restore}) async {
    final level = _ladder.level;
    final preset = GamePreset.isPreset;
    final params = wordPairsLevelParams(level);
    final count = preset
        ? capPresetByLevel(
            want: GamePreset.num('pairCount', 10),
            atLevel: params.pairCount,
            atTop: level >= 15,
          )
        : params.pairCount;
    final target = _target;
    final bool study = _study;
    final guest = _guestSeed != null;
    final candidate = restore ? _guestResume?.read() : null;
    final restored = candidate == null ? null : _readGuest(candidate, level);
    final snapshot = restored == null ? null : candidate;
    final WordPairsSession session;
    if (restored != null) {
      session = restored;
    } else if (study) {
      final ready = await prepareLearning(
        context: context,
        store: _learning,
        languages: [target],
        anchor: _anchor,
        vocabulary: _catalog,
        names: _names,
        auto: GamePreset.autostart,
      );
      if (!mounted || !ready || !_matchesStudy(target)) return;
      final workoutId = learningWorkoutId(GamePreset.flag('bilingual'));
      final chosen = _choosePairs(count, workoutId: workoutId);
      if (chosen.isEmpty || GamePreset.isTransit && chosen.length < count) {
        showLearningEmpty(context);
        return;
      }
      final admitted = <LearningWordPair>[];
      for (final pair in chosen) {
        if (!mounted || !_matchesStudy(target)) return;
        if (await _learning.show((
          lang: target,
          id: pair.id,
        ), runId: workoutId)) {
          admitted.add(pair);
        }
      }
      if (!mounted || !_matchesStudy(target)) return;
      if (admitted.isEmpty || GamePreset.isTransit && admitted.length < count) {
        showLearningEmpty(context);
        return;
      }
      session = WordPairsSession(
        pairs: _wordPairs(admitted),
        level: level,
        memorizeMs: params.perPairMs * admitted.length,
      );
    } else {
      final built = WordPairsSession.build(
        content: _content!,
        locale: L.locale,
        targetLocale: target,
        mode: _mode,
        level: level,
        seen: guest ? const [] : _readSeen(),
        pairCount: count,
        random: guest ? Random(_guestSeed!) : null,
      );
      if (!guest) await _writeSeen(built.seen);
      if (!mounted) return;
      session = built.session;
    }
    _answerFeedback.clear();
    _attemptTime.restart(elapsedMs: snapshot?['elapsed'] as int? ?? 0);
    setState(() {
      _session = session;
      _settled = false;
      _counted = false;
      _leftMs = snapshot?['leftMs'] as int? ?? session.memorizeMs;
      _unlimited = preset;
      _practice = study && session.pairs.length < count;
      _recognitionWrites.clear();
    });
    _timer?.cancel();
    _saveGuest();
    if (preset) return; // без лимита: показ кончается кнопкой «Проверить»
    _timer = gameInterval(const Duration(milliseconds: 200), () {
      final s = _session;
      if (!mounted || s == null || s.phase != WordPairsPhase.memorize) {
        _timer?.cancel();
        return;
      }
      // 🔴 Пауза каркаса и разбор — страницы поверх игры: пока экран не текущий, показ не тает.
      // Веб держит это игровыми часами (`gameNow`); до 30.09.2026 здесь отсчёт шёл и под паузой.
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      setState(() => _leftMs -= 200);
      if (_leftMs <= 0) {
        _timer?.cancel();
        setState(s.startMatching);
        _saveGuest();
      }
    });
  }

  WordPairsSession? _readGuest(Map<String, Object?> snapshot, int level) {
    if (snapshot['level'] != level) return null;
    try {
      final pairs = [
        for (final (i, entry) in (snapshot['pairs'] as List).indexed)
          WordPair(id: i, left: entry[0] as String, right: entry[1] as String),
      ];
      final right = List<String>.from(snapshot['right'] as List);
      final matched = Set<int>.from(snapshot['matched'] as List);
      final selectedLeft = snapshot['selectedLeft'] as int?;
      final selectedRight = snapshot['selectedRight'] as String?;
      final time = snapshot['memorizeMs'] as int;
      final left = snapshot['leftMs'] as int;
      final elapsed = snapshot['elapsed'] as int;
      final errors = snapshot['errors'] as int;
      if (pairs.isEmpty || right.length != pairs.length ||
          right.toSet().length != pairs.length ||
          !right.toSet().containsAll(pairs.map((pair) => pair.right)) ||
          matched.length >= pairs.length ||
          matched.any((i) => i < 0 || i >= pairs.length) ||
          (selectedLeft != null && (selectedLeft < 0 || selectedLeft >= pairs.length)) ||
          (selectedRight != null && !right.contains(selectedRight)) ||
          time <= 0 || left > time || elapsed < 0 || errors < 0) {
        return null;
      }
      return WordPairsSession(pairs: pairs, level: level, memorizeMs: time, random: Random(0))
        ..right = right
        ..phase = snapshot['matching'] == true
            ? WordPairsPhase.match : WordPairsPhase.memorize
        ..errors = errors
        ..selectedLeft = selectedLeft
        ..selectedRight = selectedRight
        ..matched.addAll(matched);
    } on TypeError {
      return null;
    } on RangeError {
      return null;
    }
  }

  void _saveGuest() {
    if (_eventPractice != null) return;
    final resume = _guestResume;
    final session = _session;
    if (resume == null || session == null || session.phase == WordPairsPhase.result) return;
    unawaited(resume.save({
      'level': session.level,
      'pairs': [for (final pair in session.pairs) [pair.left, pair.right]],
      'right': session.right,
      'memorizeMs': session.memorizeMs,
      'leftMs': _leftMs,
      'elapsed': _attemptTime.elapsedMs,
      'matching': session.phase == WordPairsPhase.match,
      'matched': session.matched.toList(),
      'errors': session.errors,
      'selectedLeft': session.selectedLeft,
      'selectedRight': session.selectedRight,
    }));
  }

  Future<void> _finish(WordPairsSession s) async {
    _attemptTime.stop();
    if (_eventPractice != null) return;
    if (_guestResume case final resume?) await resume.clear();
    final timeSeconds = _attemptTime.seconds;
    final practice = _practice;
    final mode = _mode;
    final details = _study
        ? <String, Object?>{
            'target_lang': _target,
            'pair_count': s.pairs.length,
            if (practice) 'practice': true,
          }
        : null;
    if (_recognitionWrites.isNotEmpty) await Future.wait(_recognitionWrites);
    if (!mounted || !identical(_session, s)) return;
    var counted = false;
    if (s.passed) {
      counted = await _ladder.win(
        score: s.score,
        timeSeconds: timeSeconds,
        errors: s.errors,
        mode: mode,
        advance: !practice,
        details: details,
      );
    } else {
      await _ladder.fail(
        score: s.score,
        timeSeconds: timeSeconds,
        errors: s.errors,
        mode: mode,
        advance: !practice,
        details: details,
      );
    }
    if (mounted && identical(_session, s)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  void _tap(void Function(WordPairsSession s) action) {
    final s = _session;
    if (s == null || s.phase != WordPairsPhase.match) return;
    final matched = s.matched.length;
    final errors = s.errors;
    setState(() => action(s));
    if (s.matched.length > matched || s.errors > errors) {
      final right = s.matched.length > matched;
      if (right && !LessonUsed.inRound) {
        final id = s.pairs[s.matched.last].wordId;
        if (id != null) {
          _recognitionWrites.add(
            _learning.answer(
              (lang: _target, id: id),
              WordEvidence.recognition,
              true,
            ),
          );
        }
      }
      unawaited(
        _answerFeedback.show('answer', right ? 'answer' : null, right: right),
      );
    }
    if (s.phase == WordPairsPhase.result) {
      _finish(s);
    } else {
      _saveGuest();
    }
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachPairsIntro' => L.t('teachPairsIntro'),
      'teachPairsLinkFirst' => L.t('teachPairsLinkFirst'),
      'teachPairsLink' => L.t('teachPairsLink'),
      'teachPairsCheck' => L.t('teachPairsCheck'),
      'teachPairsMatch' => L.t('teachPairsMatch'),
      _ => L.t('teachPairsDone'),
    };
    for (final e in args.entries) {
      out = out.replaceAll('{${e.key}}', e.value);
    }
    return out;
  }

  /// 🔴 РАЗБОР НУЖЕН ДО ПАРТИИ, А НЕ ПОСЛЕ. Приём запоминания объясняют ПЕРЕД тем,
  /// как показать слова: узнав его после показа, человек уже проиграл раунд.
  /// Поэтому, если партии ещё нет, разбор собирает пары сам — теми же правилами
  /// уровня, какими их соберёт «Начать».
  List<WordPair> _lessonPairs() {
    final s = _session;
    if (s != null) return s.pairs;
    if (_study) return _wordPairs(_choosePairs(showPairs));
    final c = _content;
    if (c == null) return const [];
    return WordPairsSession.build(
      content: c,
      locale: L.locale,
      targetLocale: _target,
      mode: _mode,
      level: _ladder.level,
      seen: _readSeen(),
    ).session.pairs;
  }

  Future<void> _openLesson() async {
    final pairs = _lessonPairs();
    if (pairs.isEmpty) return;
    final steps = wordPairsLessonSteps(say: _teach, pairs: pairs);
    if (steps.isEmpty) return;
    LessonUsed.mark();
    final shown = pairs.take(showPairs).toList();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('wordPairs'),
        steps: steps,
        board: (context, side, i) {
          final card = steps[i.clamp(0, steps.length - 1)].payload as PairsCard;
          final scheme = Theme.of(context).colorScheme;
          final focus = card.pair;
          return ListView(
            shrinkWrap: true,
            children: [
              for (final k in focus == null ? Iterable<int>.generate(shown.length) : [focus])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: card.pair == k ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: DefaultTextStyle(
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: card.pair == k ? FontWeight.w800 : FontWeight.w500,
                          color: card.pair == k ? scheme.onPrimaryContainer : scheme.onSurface,
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Text(shown[k].left, textAlign: TextAlign.end)),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Text('→'),
                            ),
                            Expanded(
                              // The answer stays hidden during recall.
                              child: Text(card.pair == k && !card.open ? '?' : shown[k].right),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = _content;
    if (_booting || c == null) {
      return GameShell(
        title: L.t('wordPairs'),
        field: (context, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final s = _session;
    final home = showPersonalGameHome(s == null);
    final events = _eventPractice;
    return GameShell(
      levelMap: events == null,
      onBack: events == null ? null : _closeEventPractice,
      timeProgress: s != null && s.phase == WordPairsPhase.memorize && !_unlimited
          ? GameTimeProgress.fromRemaining(
              remainingMs: _leftMs,
              totalMs: s.memorizeMs,
            )
          : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: events == null
          ? LevelRuleSpot(
              gameId: 'word_pairs',
              level: _ladder.level,
              state: widget.state,
              calm: s == null ||
                  s.phase == WordPairsPhase.rules ||
                  s.phase == WordPairsPhase.result,
            )
          : null,
      title: events?.text('eventsTitle') ?? L.t('wordPairs'),
      onRules: events?.showRules(
        context,
        titleKey: 'eventsTitle',
        ruleKey: 'eventsRules',
      ),
      onLesson: events == null ? _openLesson : null,
      allowPause: !home,
      startAction: home ? GameStartAction(key: const ValueKey('wp-start'), onTap: _start) : null,
      hud: [
        if (events == null)
          HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined)
        else
          HudItem(
            label: L.t('pgStudyPractice'),
            value: '${_eventRound + 1}/${events.eventRoundCount}',
            icon: Icons.school_outlined,
          ),
        if (events == null && _practice && s != null)
          HudItem(
            label: L.t('pgStudyPractice'),
            value: '${s.pairs.length}',
            icon: Icons.school_outlined,
          ),
        HudItem(
          label: L.t('label_found'),
          value: s == null ? '0' : '${s.matched.length}/${s.pairs.length}',
          icon: Icons.link,
        ),
        HudItem(
          label: events == null && s?.phase == WordPairsPhase.memorize
              ? L.t('timeLeftLabel')
              : L.t('errors'),
          value: s == null
              ? '—'
              : events == null && s.phase == WordPairsPhase.memorize
                  ? (_unlimited ? '—' : '${(_leftMs / 1000).ceil()}')
                  : '${s.errors}',
          icon: events == null ? Icons.timer_outlined : Icons.error_outline,
        ),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _field(context, s, h),
      ),
      auxRow: AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _start),
      ]),
      toolbar: home
          ? null
          : events == null
              ? _toolbar(s)
              : SizedBox(height: 68, child: _toolbar(s)),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _start),
      ],
    );
  }

  Widget _field(BuildContext context, WordPairsSession? s, double h) {
    final scheme = Theme.of(context).colorScheme;
    if (s == null) {
      final targets = _targets;
      final home = showPersonalGameHome(true);
      final samples = home ? _previewPairs(_content!) : const <WordPair>[];
      return _Pad(
        height: h,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (home)
              GameSetupLead.ranked(
                slug: 'word-pairs',
                icon: Icons.link,
                ladder: _ladder,
                preview: samples.isEmpty
                    ? null
                    : Padding(
                        key: ValueKey('wp-setup-${_ladder.level}-$_mode-$_target'),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (i, pair) in samples.indexed) ...[
                              if (i > 0) const SizedBox(height: 6),
                              _MemorizePairTile(pair: pair, compact: true),
                            ],
                          ],
                        ),
                      ),
                onPick: (level) {
                  if (!_starting) setState(() => _ladder.selectForSetup(level));
                },
              ),
            if (home)
              MnemonicsPracticeEntry(
                key: const ValueKey('wp-events-practice'),
                content: _practiceContent,
                titleKey: 'eventsTitle',
                hintKey: 'eventsHint',
                art: 'assets/championship_art/practice-events.webp',
                onStart: _openEventPractice,
              ),
            Text(L.t('desc_word_pairs_rules'), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Text(L.t('mode'), style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                key: const ValueKey('wp-mode-random'),
                label: Text(L.t('label_random_pairs')),
                selected: _mode == 'random',
                onSelected: (_) {
                  if (!_starting) setState(() => _mode = 'random');
                },
              ),
              // Перевод — только если словарь есть хоть на одном языке, кроме языка интерфейса.
              if (targets.isNotEmpty && (_shared || (_content?.vocab.isNotEmpty ?? false)))
                ChoiceChip(
                  key: const ValueKey('wp-mode-translation'),
                  label: Text(L.t('label_translation')),
                  selected: _mode == 'translation',
                  onSelected: (_) {
                    if (!_starting) setState(() => _mode = 'translation');
                  },
                ),
            ]),
            if (_mode == 'translation' && targets.isNotEmpty) ...[
              const SizedBox(height: 12),
              // Выпадающим списком, а не кнопками (Денис 17.09.2026): кнопок было бы одиннадцать.
              Row(children: [
                Flexible(child: Text('${L.t('label_translate')}:')),
                const SizedBox(width: 10),
                DropdownButton<String>(
                  key: const ValueKey('wp-target'),
                  value: targets.any((l) => l.code == _target) ? _target : targets.first.code,
                  items: [
                    for (final l in targets)
                      DropdownMenuItem(value: l.code, key: ValueKey('wp-target-${l.code}'), child: Text(l.name)),
                  ],
                  onChanged: (v) {
                    if (!_starting && v != null) setState(() => _target = v);
                  },
                ),
              ]),
              if (_study)
                Text(
                  L.f('pgStudyReferenceLanguage', {'value1': _names.name(_anchor)}),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ]),
        ),
      );
    }
    if (s.phase == WordPairsPhase.memorize) {
      return _Pad(
        height: h,
        child: CenteredGameField.list(children: [
          Text(
            _eventPractice?.text('eventsStudy') ?? L.t('label_memorize_word_pairs'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final (i, pair) in s.pairs.indexed) ...[
            if (i > 0) const SizedBox(height: 6),
            _MemorizePairTile(pair: pair),
          ],
        ]),
      );
    }
    // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
    if (s.phase == WordPairsPhase.result) {
      if (_eventPractice case final events?) {
        final last = _eventRound + 1 == events.eventRoundCount;
        return SizedBox(
          height: h,
          child: LevelResult.adapt(ReportOutcomeAdapter(
            title: L.t('pgStudyPractice'),
            goalMet: s.passed,
            score: '${L.t('errors')}: ${s.errors}',
            action: GameResultAction(
              key: const ValueKey('wp-events-next'),
              label: L.t(last ? 'restart' : 'nextLabel'),
              icon: last ? Icons.replay : Icons.arrow_forward,
              onTap: () {
                _eventRound = (_eventRound + 1) % events.eventRoundCount;
                _playEventRound(events);
              },
            ),
            moreActions: [
              GameResultAction(
                label: L.t('settings'),
                icon: Icons.tune_outlined,
                onTap: _closeEventPractice,
              ),
            ],
          )),
        );
      }
      return SizedBox(
        height: h,
        child: LevelResult.rankedRound(
          passed: s.passed,
          playedLevel: s.level,
          ladder: _ladder,
          countedWin: _counted,
          settled: _settled,
          personal: !_practice,
          score: '${L.t('errors')}: ${s.errors} · ${L.t('score')}: ${s.score}',
          next: _start,
          settings: () {
            _timer?.cancel();
            setState(() => _session = null);
          },
        ),
      );
    }
    // Соединение: слева — показанные слова, справа — те же пары вразнобой.
    return _Pad(
      height: h,
      child: CenteredGameField(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(children: [
              for (final p in s.pairs)
                _Word(
                  key: ValueKey('wp-left-${p.id}'),
                  text: p.left,
                  done: s.matched.contains(p.id),
                  selected: s.selectedLeft == p.id,
                  onTap: () => _tap((x) => x.tapLeft(p.id)),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(children: [
              for (final word in s.right)
                _Word(
                  key: ValueKey('wp-right-$word'),
                  text: word,
                  done: s.pairs.any((p) => p.right == word && s.matched.contains(p.id)),
                  selected: s.selectedRight == word,
                  onTap: () => _tap((x) => x.tapRight(word)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget? _toolbar(WordPairsSession? s) {
    Widget bar(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: child);
    if (s == null) {
      return bar(FilledButton.icon(
        key: const ValueKey('wp-start'),
        onPressed: _start,
        icon: const Icon(Icons.play_arrow),
        label: Text(L.t('start')),
      ));
    }
    if (s.phase == WordPairsPhase.memorize) {
      // Кнопка рядом с таймером: запомнил раньше — не жди.
      return bar(FilledButton.icon(
        key: const ValueKey('wp-check'),
        onPressed: () {
          _timer?.cancel();
          setState(s.startMatching);
          _saveGuest();
        },
        icon: const Icon(Icons.check_circle_outline),
        label: Text(_eventPractice?.text('eventsRecall') ?? L.t('check')),
      ));
    }
    return null;
  }
}

class _MemorizePairTile extends StatelessWidget {
  const _MemorizePairTile({required this.pair, this.compact = false});

  final WordPair pair;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget word(String text, TextAlign align, {TextStyle? style}) => Expanded(
      child: Text(
        text,
        textAlign: align,
        style: style,
        maxLines: compact ? 2 : null,
        overflow: compact ? TextOverflow.ellipsis : null,
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        word(pair.left, TextAlign.start, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 8),
        Icon(Icons.arrow_forward, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        word(pair.right, TextAlign.end),
      ]),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({super.key, required this.text, required this.done, required this.selected, required this.onTap});

  final String text;
  final bool done;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: done ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: done ? scheme.primaryContainer : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : Colors.transparent,
              width: selected ? 2 : 0,
            ),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              decoration: done ? TextDecoration.lineThrough : null,
              color: done ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height.isFinite ? height : null,
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      );
}

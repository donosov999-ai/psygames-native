import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/audio_host.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/listening_prompt.dart';
import '../../shell/noise.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/voice.dart';
import '../languages/json_asset.dart';
import '../hearing_common/lesson_cue.dart';
import '../hearing_common/setup_example.dart';
import '../hearing_common/setup_notice.dart';
import '../hearing_common/trail_attempt.dart';
import '../languages/lang_names.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'learning_tones.dart';
import 'lesson.dart';
import 'model.dart';

/// «Тоны китайского» — экран раздела «Языки» на Flutter. Правила и сверка с живым
/// TS — в `model.dart` и `test/chinese_tones_test.dart`.
///
/// Звучит односложное слово HSK 1–3: на младших уровнях назвать тон (после ответа
/// виден иероглиф и пиньинь), с шестого — вслепую, с одиннадцатого — слог целиком.
enum CtPhase { config, playing, result }

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFF43F5E);
const Color _accent = Color(0xFFB91C1C);

class ChineseTonesScreen extends StatefulWidget {
  const ChineseTonesScreen({
    super.key,
    required this.state,
    this.clock,
    this.random,
    this.voice,
    this.noise,
  });
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final VoiceLayer? voice;
  final NoiseLayer? noise;

  @override
  State<ChineseTonesScreen> createState() => _ChineseTonesScreenState();
}

class _ChineseTonesScreenState extends State<ChineseTonesScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  List<Map<String, String>> _vocabulary = const [];
  Set<String> _eligibleHanzi = const {};
  List<ZhSyllable> _playableCourseSyllables = const [];
  LangNames _names = LangNames.empty;
  bool _starting = false;
  String? _runId;
  final _learningWrites = <Future<void>>[];
  Map<int, List<ZhSyllable>>? _bank;

  /// Банк заданий партии — тот, что прозвучит на этом устройстве ([ctPlayableBank]).
  /// Разбор берёт полный [_bank]: ему нужна основа во всех четырёх тонах, а таких с записью нет.
  Map<int, List<ZhSyllable>>? _playBank;
  VoiceLayer? _voice;
  NoiseLayer? _noise;
  VoiceBlock? _block;
  late final double Function() _rng = widget.random ?? Random().nextDouble;
  late final _trail = hearingTrailCheckpoint(widget.state);
  bool get _usesCourse => languageLearningPilot && _trail == null;
  String get _stimulus => jsonEncode([
    for (final trial in _trials) [trial.syll.zh, trial.tone, trial.options],
  ]);

  CtPhase _phase = CtPhase.config;
  List<CtTrial> _trials = const [];
  CtLevelParams _params = ctLevelParams(1);
  int _idx = 0;
  int? _answered;
  int _hits = 0, _errors = 0, _replays = 0;
  int _levelPlayed = 1;
  int _startMs = 0;
  bool _passed = false;
  bool _countedWin = false;
  Timer? _advance;
  late final _sound = ListeningPromptController(
    isVisible: () => mounted && (ModalRoute.of(context)?.isCurrent ?? true),
    onChange: () {
      if (mounted) setState(() {});
    },
  );

  int get _now =>
      (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'chinese_tones',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _advance?.cancel();
    _sound.dispose();
    _voice?.cancel();
    _noise?.stop();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final bank = zhBankFromJson(
      await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
    );
    final LearningToneBank? course = _usesCourse
        ? await loadLearningToneBank()
        : null;
    if (course != null) {
      _vocabulary = await loadLearningVocabulary();
      _names = await LangNames.load();
      await _learning.loadCourse();
    }
    final voice = widget.voice ?? await AudioHost.voice(widget.state);
    final noise = widget.noise ?? AudioHost.noise(widget.state);
    // Без китайского голоса упражнение невозможно по построению — говорим об этом.
    final systemVoice = await voice.hasSystemVoice('zh');
    bool hasRecording(String zh) => voice.hasRecording(zh, 'zh');
    final recordedBank = ctPlayableBank(
      bank, systemVoice: false, hasRecording: hasRecording,
    );
    final playBank = _trail != null && recordedBank.values.every((l) => l.isNotEmpty)
        ? recordedBank
        : ctPlayableBank(
      bank,
      systemVoice: systemVoice,
      hasRecording: hasRecording,
    );
    final silent = playBank.values.any((l) => l.isEmpty);
    final block =
        await voice.blockedReason('zh') ?? (silent ? VoiceBlock.noVoice : null);
    if (!mounted) return;
    setState(() {
      if (course != null) {
        _eligibleHanzi = course.eligibleHanzi;
        _playableCourseSyllables = [
          for (final syllable in course.courseSyllables)
            if (systemVoice || hasRecording(syllable.zh)) syllable,
        ];
      }
      _bank = bank;
      _playBank = silent ? bank : playBank;
      _voice = voice;
      _noise = noise;
      _block = block;
    });
    if (mounted && GamePreset.autostart) await _start();
  }

  Future<void> _start() async {
    if (!_canStart) return;
    _starting = true;
    try {
      if (_usesCourse) {
        final ready = await prepareLearning(
          context: context,
          store: _learning,
          languages: ['zh'],
          anchor: learningAnchor(widget.state),
          vocabulary: _vocabulary,
          names: _names,
          auto: GamePreset.autostart,
        );
        if (!ready || !mounted) return;
      }
      _beginRound();
    } finally {
      _starting = false;
    }
  }

  void _beginRound() {
    _advance?.cancel();
    LessonUsed.reset();
    final p = ctLevelParams(_ladder.level);
    final bank = _playBank ?? _bank!;
    _runId = _usesCourse
        ? learningWorkoutId(GamePreset.flag('bilingual'))
        : null;
    final trials = _usesCourse
        ? buildLearningToneTrials(
            bank: bank,
            vocabulary: _vocabulary,
            eligibleHanzi: _eligibleHanzi,
            playableCourseSyllables: _playableCourseSyllables,
            store: _learning,
            params: p,
            random: _rng,
            runId: _runId,
          )
        : buildCtTrials(
            bank, p.trials, p.pinyinMode,
            _trail == null ? _rng : Random(_trail.seed).nextDouble,
          );
    setState(() {
      _params = p;
      _trials = trials;
      final saved = HearingTrailAnswers.read(
        _trail, length: trials.length, stimulus: _stimulus,
      );
      _learningWrites.clear();
      _idx = saved.answered;
      _answered = null;
      _hits = saved.hits;
      _errors = saved.errors;
      _replays = saved.replays;
      _levelPlayed = _ladder.level;
      _startMs = _now - saved.elapsedMs;
      _phase = CtPhase.playing;
    });
    _sayRound();
  }

  void _sayRound() {
    _sound.present(
      ListeningPrompt.speech(
        voice: _voice,
        text: _trials[_idx].syll.zh,
        lang: 'zh',
        rate: _params.rate,
        noise: _noise,
        snrDb: _params.snrDb,
        autoDelay: const Duration(milliseconds: 400),
      ),
    );
  }

  void _replay() {
    if (_phase != CtPhase.playing || _answered != null) return;
    if (_sound.replay()) {
      _replays += 1;
      _saveTrail();
    }
  }

  void _saveTrail() {
    if (_trail == null) return;
    unawaited(HearingTrailAnswers(
      hits: _hits, errors: _errors, replays: _replays,
      elapsedMs: max(0, _now - _startMs),
    ).save(_trail, length: _trials.length, stimulus: _stimulus));
  }

  void _answer(int choice) {
    if (_phase != CtPhase.playing || _answered != null || !_sound.canAnswer) {
      return;
    }
    final trial = _trials[_idx];
    final ok = choice == trial.correctIdx;
    if (trial.wordId case final id? when !LessonUsed.inRound) {
      _learningWrites.add(_record((lang: 'zh', id: id), _runId, ok));
    }
    unawaited(_answerFeedback.show('answer', ok ? 'answer' : null, right: ok));
    setState(() {
      _answered = choice;
      if (ok) {
        _hits += 1;
      } else {
        _errors += 1;
      }
    });
    _saveTrail();
    _advance = Timer(
      Duration(milliseconds: _params.showAfter ? 1100 : 700),
      () {
        if (!mounted) return;
        if (_idx + 1 >= _trials.length) {
          _finish();
          return;
        }
        setState(() {
          _answered = null;
          _idx += 1;
        });
        _sayRound();
      },
    );
  }

  Future<void> _record(WordId card, String? runId, bool right) async {
    if (await _learning.show(card, runId: runId)) {
      await _learning.answerTone(card, right);
    }
  }

  Future<void> _finish() async {
    await Future.wait(_learningWrites);
    await _trail?.clear();
    if (!mounted) return;
    // Цена ошибки растёт с уровнем: две прощаются, потом одна, с одиннадцатого — ни одной.
    final passed = _errors <= _params.maxErrors;
    final details = <String, Object?>{
      'level': _levelPlayed,
      'hits': _hits,
      'errors': _errors,
      'trials': _params.trials,
      'replays': _replays,
    };
    final secs = ((_now - _startMs) / 1000).round();
    final mode = _params.pinyinMode ? 'pinyin' : 'tone';
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        score: ctScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: mode,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    } else {
      await _ladder.fail(
        score: ctScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: mode,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = CtPhase.result;
      });
    }
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachZhIntro' => L.t('teachZhIntro'),
      'teachZhTone1' => L.t('teachZhTone1'),
      'teachZhTone2' => L.t('teachZhTone2'),
      'teachZhTone3' => L.t('teachZhTone3'),
      'teachZhTone4' => L.t('teachZhTone4'),
      'teachZhPair23' => L.t('teachZhPair23'),
      _ => L.t('teachZhDone'),
    };
    args.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }

  final Random _lessonRandom = Random();

  /// 🎓 Разбор по шагам (раздел «Память и слух», `lesson.dart`) вместо демо-карточки: один слог в
  /// четырёх тонах с линиями голоса и пара «второй — третий»; слог текущего задания не берётся.
  /// Идёт партия — разбор делает её незачётной (LessonUsed).
  Future<void> _openLesson() async {
    final bank = _bank;
    if (bank == null) return;
    final playing = _phase == CtPhase.playing && _idx < _trials.length;
    final r = ctLessonCards(
      bank: bank,
      exclude: playing ? _trials[_idx].syll.pinyin : null,
      rnd: _lessonRandom.nextDouble,
    );
    if (playing) LessonUsed.mark();
    _sound.suspend();
    await _voice?.cancel();
    await _noise?.stop();
    final steps = ctLessonSteps(r.cards, _teach);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('chineseTonesShort'),
          steps: steps,
          board: (context, side, i) {
            final card = steps[i.clamp(0, steps.length - 1)].payload as CtCard;
            return KeyedSubtree(
              key: ValueKey('ct-lesson-$i'),
              child: _CtLessonBoard(card: card, voice: _voice, side: side),
            );
          },
        ),
      ),
    );
    await _voice?.cancel();
    if (mounted) {
      _sound.resume(
        needsPrompt: _phase == CtPhase.playing && _answered == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_bank == null) {
      return GameShell(
        title: L.t('chineseTonesShort'),
        field: (c, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final t = _phase == CtPhase.playing ? _trials[_idx] : null;
    final home = showPersonalGameHome(_phase == CtPhase.config);
    return GameShell(
      title: L.t('chineseTonesShort'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(
              key: const Key('ct-start'),
              onTap: _canStart ? _start : null,
            )
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: _openLesson,
      hud: t == null
          ? const []
          : [
              HudItem(
                label: L.t('round'),
                value:
                    '${_idx + 1}/${_trials.length} · ${L.t('label_level_short')}$_levelPlayed',
                icon: Icons.numbers,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$_hits',
                icon: Icons.check,
              ),
            ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          CtPhase.config => _config(context, h, shellOwnsStart: home),
          CtPhase.playing => _playing(context, h, t!),
          CtPhase.result => _result(context, h),
        },
      ),
      // «Повторить звук» — в нижнем тулбаре каркаса, не кнопкой в центре поля: Денис 31.10 — «управление,
      // если тулбар позволяет, идёт в него: тянуться в низ экрана проще, чем в центр» (CHATS_RULES.md §1в).
      auxRow: t == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('ct-replay'),
                  icon: Icons.volume_up,
                  label: L.t('replaySound'),
                  onPressed: _answered == null && !_sound.playing
                      ? _replay
                      : null,
                ),
              ],
            ),
      toolbar: home && _block != null
          ? _voiceWarning()
          : (t == null ? null : _options(context, t)),
    );
  }

  bool get _canStart =>
      !(_starting || ((_usesCourse || _trail != null) && _block != null));

  Widget _voiceWarning() => HearingSetupNotice(
    key: const Key('ct-voice-warning'),
    icon: Icons.volume_off,
    message: _block == VoiceBlock.soundOff
        ? L.t('voiceSoundOff')
        : L.f('voiceMissingLang', {'lang': '中文'}),
  );

  Widget _config(
    BuildContext context,
    double h, {
    required bool shellOwnsStart,
  }) {
    final theme = Theme.of(context);
    final params = ctLevelParams(_ladder.level);
    final sample = shellOwnsStart
        ? buildCtTrials(
            _playBank ?? _bank!,
            1,
            params.pinyinMode,
            Random(403 + _ladder.level).nextDouble,
          ).single
        : null;
    return SizedBox(
      height: h,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'chinese-tones',
              icon: Icons.music_note_outlined,
              ladder: _ladder,
              previewHeight: params.pinyinMode ? 304 : 170,
              preview: HearingSetupExample(
                key: Key('ct-setup-field-${_ladder.level}'),
                prompt: L.t(params.pinyinMode ? 'ctPickPinyin' : 'ctPickTone'),
                options: _options(
                  context,
                  sample!,
                  preview: true,
                  pinyinMode: params.pinyinMode,
                ),
              ),
              onPick: (level) {
                if (!_starting) setState(() => _ladder.selectForSetup(level));
              },
            ),
          Text(L.t('chineseTones'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('ctConfigDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(
            '${L.t('level')} ${_ladder.level}',
            style: theme.textTheme.titleMedium,
          ),
          if (!shellOwnsStart && _block != null) _voiceWarning(),
          const SizedBox(height: 16),
          if (!shellOwnsStart)
            FilledButton(
              key: const Key('ct-start'),
              onPressed: _canStart ? _start : null,
              child: Text(L.t('start')),
            ),
        ],
      ),
    );
  }

  Widget _playing(BuildContext context, double h, CtTrial t) {
    final right = _answered != null && _answered == t.correctIdx;
    return SizedBox(
      height: h,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Как играть — одной строкой на первых уровнях: человек, пришедший из «Зарядки» мимо экрана
            // настроек, иначе видит вопрос и четыре линии без объяснения (отзыв b852842b, fr).
            if (_levelPlayed <= 3) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  L.t('chineseTonesDesc'),
                  key: const Key('ct-howto'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              _params.pinyinMode ? L.t('ctPickPinyin') : L.t('ctPickTone'),
              textAlign: TextAlign.center,
            ),
            ListeningPromptStatus(
              controller: _sound,
              soundOn: _voice?.soundOn() ?? false,
            ),
            // Иероглиф и пиньинь — ПОСЛЕ ответа и только на младших уровнях:
            // раньше времени они превращают слух в чтение.
            if (_params.showAfter && _answered != null) ...[
              const SizedBox(height: 12),
              Text(
                '${t.syll.zh} · ${t.syll.pinyin}',
                key: const Key('ct-reveal'),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: right ? _good : _bad,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result(BuildContext context, double h) => SizedBox(
    height: h,
    child: LevelResult.rankedRound(
      passed: _passed,
      countedWin: _countedWin,
      playedLevel: _levelPlayed,
      ladder: _ladder,
      score:
          '${L.t('hud_correct')}: $_hits / ${_trials.length} · ${L.t('hud_errors')}: $_errors',
      next: () {
        if (_ladder.lastUnlock?.from != _levelPlayed) {
          _ladder.selectForSetup(_levelPlayed);
        }
        unawaited(_start());
      },
      settings: () => setState(() => _phase = CtPhase.config),
    ),
  );

  Widget _options(
    BuildContext context,
    CtTrial t, {
    bool preview = false,
    bool? pinyinMode,
  }) {
    final pinyin = pinyinMode ?? _params.pinyinMode;
    final scheme = Theme.of(context).colorScheme;
    Widget button(int i) => SizedBox(
      height: 64,
      child: FilledButton(
        key: Key('ct-option-$i'),
        onPressed: !preview && _answered == null && _sound.canAnswer
            ? () => _answer(i)
            : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          backgroundColor: scheme.surfaceContainerHighest,
          foregroundColor: scheme.onSurface,
          disabledBackgroundColor: preview
              ? scheme.surfaceContainerHighest
              : _answered == null
              ? null
              : (i == t.correctIdx ? _good : (i == _answered ? _bad : null)),
          disabledForegroundColor: preview
              ? scheme.onSurface
              : _answered != null && (i == t.correctIdx || i == _answered)
              ? Colors.white
              : null,
        ),
        child: Semantics(
          label: pinyin ? t.options[i] : '${L.t('ctTone')} ${i + 1}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pinyin)
                Text(
                  t.options[i],
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                // Знаки ˊ ˋ есть не в каждом шрифте (в Roboto сборки — пустые квадраты): линия тона
                // рисуется сама, той же шкалой, что в разборе.
                Builder(
                  builder: (context) {
                    final ink = IconTheme.of(context).color ?? scheme.onSurface;
                    return CustomPaint(
                      key: Key('ct-option-line-${i + 1}'),
                      size: const Size(46, 28),
                      painter: _ToneLine(
                        contour: ctToneContours[i + 1]!,
                        color: ink,
                        frame: ink.withValues(alpha: 0.3),
                        lit: true,
                        pad: 6,
                        stroke: 4,
                      ),
                    );
                  },
                ),
              if (!pinyin)
                Text('${i + 1}', style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: pinyin
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < t.options.length; i += 1) ...[
                  if (i > 0) const SizedBox(height: 6),
                  SizedBox(width: double.infinity, child: button(i)),
                ],
              ],
            )
          : Row(
              children: [
                for (var i = 0; i < t.options.length; i += 1) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: button(i)),
                ],
              ],
            ),
    );
  }
}

/// Поле разбора: слова карточки с линиями тонов — горит та, о которой речь (на паре — обе). Рамка
/// обязательна: тон — не только форма, но и высота; без шкалы ровная первая и падающая четвёртая
/// читаются одинаково «где-то наверху» (кадр веба 30.09.2026). Карточка со словом звучит сама.
class _CtLessonBoard extends StatefulWidget {
  const _CtLessonBoard({
    required this.card,
    required this.voice,
    required this.side,
  });

  final CtCard card;
  final VoiceLayer? voice;
  final double side;

  @override
  State<_CtLessonBoard> createState() => _CtLessonBoardState();
}

class _CtLessonBoardState extends State<_CtLessonBoard>
    with SingleTickerProviderStateMixin {
  late final LessonCue _cue = LessonCue(this);

  @override
  void initState() {
    super.initState();
    // Как в вебе: через 350 мс знаки по очереди, между ними 300 мс, темп 0,85.
    final words = widget.card.speak;
    _cue.run(
      words.length,
      (i) => widget.voice?.speak(words[i], 'zh', rate: 0.85),
      gap: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.card;
    final lineW = min(
      96.0,
      ((widget.side - 24) / max(4, c.sylls.length)).floorToDouble(),
    );
    // Естественная ширина ряда, ужатая под поле: подписи пиньиня шире линии (замер пробой: +8 px на 4 слогах).
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final s in c.sylls)
            () {
              final lit = c.kind == 'pair' || c.tone == s.tone;
              return Padding(
                key: ValueKey('ct-lesson-syll-${s.tone}'),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(
                      key: ValueKey(
                        'ct-lesson-line-${s.tone}${lit ? '-lit' : ''}',
                      ),
                      size: Size(lineW, (lineW * 0.62).roundToDouble()),
                      painter: _ToneLine(
                        contour: ctToneContours[s.tone]!,
                        color: lit ? _accent : scheme.onSurfaceVariant,
                        frame: scheme.outlineVariant,
                        lit: lit,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.zh,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: lit ? scheme.onSurface : scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${s.pinyin} · ${s.tone}',
                      style: TextStyle(
                        fontSize: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }(),
        ],
      ),
    );
  }
}

/// Линия тона в рамке шкалы: ступени 1–5 снизу вверх, точки равномерно по ширине.
class _ToneLine extends CustomPainter {
  _ToneLine({
    required this.contour,
    required this.color,
    required this.frame,
    required this.lit,
    this.pad = 8,
    this.stroke = 6,
  });

  final List<int> contour;
  final Color color;
  final Color frame;
  final bool lit;
  final double pad;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, 1, size.width - 2, size.height - 2),
        const Radius.circular(8),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = frame,
    );
    final path = Path();
    for (var i = 0; i < contour.length; i += 1) {
      final x = pad + i * (size.width - 2 * pad) / (contour.length - 1);
      final y = pad + (5 - contour[i]) * (size.height - 2 * pad) / 4;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: lit ? 1 : 0.45),
    );
  }

  @override
  bool shouldRepaint(_ToneLine old) =>
      old.color != color || old.lit != lit || old.contour != contour;
}

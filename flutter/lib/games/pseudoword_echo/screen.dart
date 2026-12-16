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
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import '../lexical_decision/learning_trials.dart';
import '../chinese_tones/learning_tones.dart';
import '../chinese_tones/model.dart';
import 'learning_echo.dart';
import '../lexical_decision/model.dart';
import '../hearing_common/lesson_cue.dart';
import '../hearing_common/setup_example.dart';
import '../hearing_common/setup_notice.dart';
import '../hearing_common/trail_attempt.dart';
import 'lesson.dart';
import 'model.dart';

/// «Эхо: псевдослова» — экран раздела «Языки» на Flutter. Правила и сверка с живым
/// TS — в `model.dart` и `test/pseudoword_echo_test.dart`.
///
/// Псевдослово ЗВУЧИТ, на экране — четыре написания; выбрать услышанное. Первый
/// перенесённый экран, который говорит: голос — `AudioHost.voice` (записи →
/// системный голос → честный отказ), шум под словом — `AudioHost.noise`.
enum EchoPhase { config, playing, result }

const Color _accent = Color(0xFF8E2DE2);
const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFF43F5E);

class PseudowordEchoScreen extends StatefulWidget {
  const PseudowordEchoScreen({
    super.key,
    required this.state,
    this.clock,
    this.random,
    this.vocabOverride,
    this.voice,
    this.noise,
  });
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final List<Map<String, String>>? vocabOverride;

  /// Голос и шум подставляются пробой; в приложении — из [AudioHost].
  final VoiceLayer? voice;
  final NoiseLayer? noise;

  @override
  State<PseudowordEchoScreen> createState() => _PseudowordEchoScreenState();
}

class _PseudowordEchoScreenState extends State<PseudowordEchoScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late final _trail = hearingTrailCheckpoint(widget.state);
  bool get _study => languageLearningPilot && widget.vocabOverride == null &&
      _trail == null;
  String get _stimulus => jsonEncode([
    _target, for (final round in _rounds) [round.speech, round.word, round.options],
  ]);
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  List<ZhSyllable> _mandarin = const [];
  bool _starting = false;
  bool _checkingVoice = false;
  List<String> get _languages => _study ? L.locales : echoLangs;
  List<Map<String, String>>? _vocab;
  LdLetters _letters = LdLetters.empty;
  LangNames _names = LangNames.empty;
  VoiceLayer? _voice;
  NoiseLayer? _noise;
  VoiceBlock? _block;
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  EchoPhase _phase = EchoPhase.config;
  String _targetLang = 'en';
  bool _draftLanguage = false;
  bool _noWords = false;
  List<EchoRound> _rounds = const [];
  (String, int)? _sampleKey;
  EchoRound? _sampleRound;
  int _idx = 0;
  String? _answered;
  int _hits = 0;
  int _errors = 0;
  int _levelPlayed = 1;
  EchoLevelParams _params = echoLevelParams(1);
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
  String get _base => widget.state.language;

  /// 🔴 Родной язык — тоже язык задания (решение Дениса 01.10.2026, d0ad03d9). Откат — только
  /// для языка вне списка, как `tgt` веба.
  String get _target => _languages.contains(_targetLang)
      ? _targetLang
      : (_base == 'en' ? 'es' : 'en');

  /// Выбор языка — тот же ключ, что у веба (`psygames_pseudoword_echo_targetlang`).
  static const String _langKey = 'psygames_pseudoword_echo_targetlang';

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'pseudoword_echo',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _advance?.cancel();
    _sound.dispose();
    _voice?.cancel();
    _noise?.stop(); // помеха не переживает выход с экрана
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final vocab =
        widget.vocabOverride ??
        (_study
            ? await loadLearningVocabulary()
            : [
                for (final e in await loadJsonAsset(
                  'assets/vocab/translation-vocab.json',
                ) as List<dynamic>)
                  (e as Map).map((k, v) => MapEntry('$k', '$v')),
              ]);
    if (_study) {
      await _learning.loadCourse();
      final (:eligibleHanzi, :courseSyllables) = await loadLearningToneBank();
      final tones = zhBankFromJson(
        await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
      );
      _mandarin = [
        for (final syllable in tones.values.expand((group) => group))
          if (eligibleHanzi.contains(syllable.zh)) syllable,
        ...courseSyllables,
      ];
    }
    final letters = LdLetters.fromJson(
      await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
    );
    final names = await LangNames.load();
    final voice = widget.voice ?? await AudioHost.voice(widget.state);
    final noise = widget.noise ?? AudioHost.noise(widget.state);
    var lang = GamePreset.str('targetLang', _base == 'en' ? 'es' : 'en');
    if (!GamePreset.isPreset &&
        !_languages.contains(GamePreset.str('targetLang', ''))) {
      final saved = widget.state.get(_langKey);
      if (saved != null && _languages.contains(saved)) lang = saved;
    }
    if (!mounted) return;
    setState(() {
      _vocab = vocab;
      _letters = _study ? learningLdLetters(letters) : letters;
      _names = names;
      _voice = voice;
      _noise = noise;
      _targetLang = lang;
    });
    await _checkVoice();
    if (mounted && GamePreset.autostart) await _start();
  }

  Future<void> _checkVoice() async {
    final target = _target;
    if (_study) setState(() => _checkingVoice = true);
    var blocked = await _voice?.blockedReason(target);
    if (_study &&
        blocked == null &&
        await _voice?.hasSystemVoice(target) != true) {
      blocked = VoiceBlock.noVoice;
    }
    if (mounted && target == _target) {
      setState(() {
        _block = blocked;
        _checkingVoice = false;
      });
    }
  }

  Future<void> _saveLanguage() async {
    if (!_draftLanguage || GamePreset.autostart || GamePreset.isTransit) return;
    _draftLanguage = false;
    await widget.state.set(_langKey, _target);
  }

  Future<void> _pickLang(String code) async {
    if (_starting) return;
    setState(() {
      _targetLang = code;
      _draftLanguage = true;
      _noWords = false;
    });
    await _checkVoice();
  }

  Future<void> _start() async {
    if (_starting ||
        ((_study || _trail != null) && (_block != null || _checkingVoice))) {
      return;
    }
    _starting = true;
    try {
      if (_study) {
        final ready = await prepareLearning(
          context: context,
          store: _learning,
          languages: [_target],
          anchor: learningAnchor(widget.state),
          vocabulary: _vocab!,
          names: _names,
          auto: GamePreset.autostart,
        );
        if (!ready || !mounted) return;
      }
      _beginRound();
      if (_phase == EchoPhase.playing) await _saveLanguage();
    } finally {
      _starting = false;
    }
  }

  List<EchoRound> _makeRounds(
    EchoLevelParams p,
    double Function() random, {
    int? count,
  }) {
    if (_study) {
      final rounds = buildLearningEchoRounds(
        vocabulary: _vocab!,
        store: _learning,
        letters: _letters,
        params: p,
        language: _target,
        random: random,
        mandarin: _mandarin,
      );
      return count == null ? rounds : rounds.take(count).toList();
    }
    return buildEchoRounds(
      vocab: _vocab ?? const [],
      letters: _letters,
      lang: _target,
      count: count ?? p.trials,
      lenMin: p.lenMin,
      lenMax: p.lenMax,
      hardShare: p.hardShare,
      rng: random,
    );
  }

  EchoRound? _setupRound() {
    final key = (_target, _ladder.level);
    if (_sampleKey == key) return _sampleRound;
    final p = echoLevelParams(_ladder.level);
    final random = Random(541 + _ladder.level).nextDouble;
    final rounds = _study
        ? buildLearningEchoRounds(
            vocabulary: _vocab!,
            store: null,
            letters: _letters,
            params: p,
            language: _target,
            random: random,
            mandarin: _mandarin,
            sampleCount: 4,
          )
        : _makeRounds(p, random, count: 4);
    _sampleKey = key;
    return _sampleRound = rounds.firstOrNull;
  }

  void _beginRound() {
    _advance?.cancel();
    LessonUsed.reset();
    final p = echoLevelParams(_ladder.level);
    final rounds = _makeRounds(
      p, _trail == null ? _rng : Random(_trail.seed).nextDouble,
    );
    if (rounds.isEmpty) {
      if (_study) {
        setState(() {
          _noWords = true;
          _phase = EchoPhase.config;
        });
      }
      return;
    }
    setState(() {
      _params = p;
      _noWords = false;
      _rounds = rounds;
      final saved = HearingTrailAnswers.read(
        _trail, length: rounds.length, stimulus: _stimulus,
      );
      _idx = saved.answered;
      _answered = null;
      _hits = saved.hits;
      _errors = saved.errors;
      _levelPlayed = _ladder.level;
      _startMs = _now - saved.elapsedMs;
      _phase = EchoPhase.playing;
    });
    _present();
  }

  /// Сказать слово раунда — с шумом уровня, который гаснет, когда слово прозвучало.
  /// Повтор не штрафуется: это подача задания, а не подсказка.
  void _present() {
    _sound.present(
      ListeningPrompt.speech(
        voice: _voice,
        text: _rounds[_idx].speech,
        lang: _target,
        rate: _params.rate,
        noise: _noise,
        snrDb: _params.snrDb,
      ),
    );
  }

  void _replay() {
    if (_phase == EchoPhase.playing && _answered == null) _sound.replay();
  }

  void _saveTrail() {
    if (_trail == null) return;
    unawaited(HearingTrailAnswers(
      hits: _hits, errors: _errors,
      elapsedMs: max(0, _now - _startMs),
    ).save(_trail, length: _rounds.length, stimulus: _stimulus));
  }

  void _pick(String option) {
    if (_answered != null || _phase != EchoPhase.playing || !_sound.canAnswer) {
      return;
    }
    final ok = option == _rounds[_idx].word;
    unawaited(_answerFeedback.show('answer', ok ? 'answer' : null, right: ok));
    setState(() {
      _answered = option;
      if (ok) {
        _hits += 1;
      } else {
        _errors += 1;
      }
    });
    _saveTrail();
    _advance = Timer(Duration(milliseconds: ok ? 600 : 1300), () {
      if (!mounted) return;
      final next = _idx + 1;
      if (next >= _rounds.length) {
        _finish();
        return;
      }
      setState(() {
        _answered = null;
        _idx = next;
      });
      _present();
    });
  }

  Future<void> _finish() async {
    await _voice?.cancel();
    await _trail?.clear();
    if (!mounted) return;
    final passed = echoPassed(_errors);
    final details = <String, Object?>{
      'level': _levelPlayed,
      'hits': _hits,
      'errors': _errors,
      'trials': _rounds.length,
      'target_lang': _target,
      'word_len': '${_params.lenMin}-${_params.lenMax}',
    };
    final secs = ((_now - _startMs) / 1000).round();
    // Шаг зарядки уровень не трогает: лестница сама не двигается на пресете.
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        score: echoScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: _target,
        difficulty: '$_target · L$_levelPlayed',
        details: details,
      );
    } else {
      await _ladder.fail(
        score: echoScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: _target,
        difficulty: '$_target · L$_levelPlayed',
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = EchoPhase.result;
      });
    }
  }

  /// Правило уровня — объявляется до партии, как у соседних перенесённых экранов.
  /// Ключи целиком: `embed-l10n` вырезает из словаря только те, что видит в исходнике.
  (String, String)? _rule(int level) => level >= 9
      ? (
          L.t('lr_pseudoword_echo_longer8_title'),
          L.t('lr_pseudoword_echo_longer8_rule'),
        )
      : level >= 5
      ? (
          L.t('lr_pseudoword_echo_longer6_title'),
          L.t('lr_pseudoword_echo_longer6_rule'),
        )
      : null;

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachEchoIntro' => L.t('teachEchoIntro'),
      'teachEchoListen' => L.t('teachEchoListen'),
      'teachEchoVowel' => L.t('teachEchoVowel'),
      'teachEchoConsonant' => L.t('teachEchoConsonant'),
      'teachEchoSwap' => L.t('teachEchoSwap'),
      'teachEchoDouble' => L.t('teachEchoDouble'),
      'teachEchoPick' => L.t('teachEchoPick'),
      _ => L.t('teachEchoDone'),
    };
    args.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }

  final Random _lessonRandom = Random();

  /// 🎓 Разбор по шагам (раздел «Память и слух», `lesson.dart`) вместо демо-карточки: свежий раунд
  /// правилами уровня (не текущий — тот назвал бы ответ), ловушки отсеиваются по одной с названием
  /// отличия (`echoLessonExample`: до шести попыток получить слово, отличное от текущего).
  /// Идёт партия — разбор делает её незачётной (LessonUsed).
  Future<void> _openLesson() async {
    final playing = _phase == EchoPhase.playing && _idx < _rounds.length;
    final p = playing ? _params : echoLevelParams(_ladder.level);
    final current = playing ? _rounds[_idx].word : null;
    Map<String, String> speechByOption = const {};
    final example = echoLessonExample(() {
      final sample = _makeRounds(
        p,
        _lessonRandom.nextDouble,
        count: 1,
      ).firstOrNull;
      if (sample == null) return null;
      speechByOption = sample.speechByOption;
      return (word: sample.word, options: sample.options);
    }, current);
    if (example == null) return;
    if (playing) LessonUsed.mark();
    _sound.suspend();
    await _voice?.cancel();
    await _noise?.stop();
    final vowels = _letters.vowels[_target] ?? _letters.vowels['en'] ?? '';
    final r = echoLessonCards(
      word: example.word,
      options: example.options,
      vowels: vowels,
    );
    final steps = echoLessonSteps(r.cards, _teach);
    if (!mounted) return;
    final ex = example;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('pseudowordEcho'),
          steps: steps,
          board: (context, side, i) {
            final card =
                steps[i.clamp(0, steps.length - 1)].payload as EchoCard;
            return KeyedSubtree(
              key: ValueKey('echo-lesson-$i'),
              child: _EchoLessonBoard(
                card: card,
                options: ex.options,
                speechByOption: speechByOption,
                answer: ex.word,
                lang: _target,
                voice: _voice,
                side: side,
              ),
            );
          },
        ),
      ),
    );
    await _voice?.cancel();
    if (mounted) {
      _sound.resume(
        needsPrompt: _phase == EchoPhase.playing && _answered == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_vocab == null) {
      return GameShell(
        title: L.t('pseudowordEcho'),
        field: (c, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final r = _phase == EchoPhase.playing ? _rounds[_idx] : null;
    final home = showPersonalGameHome(_phase == EchoPhase.config);
    return GameShell(
      title: L.t('pseudowordEcho'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(
              key: const Key('echo-start'),
              onTap: _canStart ? _start : null,
            )
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: _openLesson,
      hud: r == null
          ? const []
          : [
              HudItem(
                label: L.t('round'),
                value: '${_idx + 1}/${_rounds.length}',
                icon: Icons.numbers,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$_hits',
                icon: Icons.check,
              ),
              HudItem(
                label: L.t('label_level_short'),
                value: '$_levelPlayed',
                icon: Icons.flag,
              ),
            ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          EchoPhase.config => _config(context, h, shellOwnsStart: home),
          EchoPhase.playing => _playing(context, h),
          EchoPhase.result => _result(context, h),
        },
      ),
      // «Повторить звук» — в нижнем тулбаре каркаса, не кнопкой в центре поля: Денис 31.10 — «управление,
      // если тулбар позволяет, идёт в него: тянуться в низ экрана проще, чем в центр» (CHATS_RULES.md §1в).
      auxRow: r == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('echo-replay'),
                  icon: Icons.volume_up,
                  label: L.t('replaySound'),
                  onPressed: _answered == null && !_sound.playing
                      ? _replay
                      : null,
                ),
              ],
            ),
      toolbar: home
          ? _setupNotice()
          : (r == null ? null : _options(context, r)),
    );
  }

  bool get _canStart =>
      !(_starting || (_study && (_block != null || _checkingVoice)));

  Widget? _setupNotice() {
    if (_block != null) return _voiceWarning();
    if (_noWords) {
      return HearingSetupNotice(
        icon: Icons.info_outline,
        message: L.t('pgStudyNoWordsFitThisRound'),
      );
    }
    return null;
  }

  Widget _voiceWarning() => HearingSetupNotice(
    key: const Key('echo-voice-warning'),
    icon: Icons.warning_amber,
    message: _block == VoiceBlock.soundOff
        ? L.t('voiceSoundOff')
        : L.t('voiceMissing'),
  );

  Widget _config(
    BuildContext context,
    double h, {
    required bool shellOwnsStart,
  }) {
    final theme = Theme.of(context);
    final rule = _rule(_ladder.level);
    final sample = shellOwnsStart ? _setupRound() : null;
    return SizedBox(
      height: h,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'pseudoword-echo',
              icon: Icons.record_voice_over_outlined,
              ladder: _ladder,
              previewHeight: 206,
              preview: HearingSetupExample(
                key: Key('echo-setup-field-$_target-${_ladder.level}'),
                prompt: L.t('pwEchoPickSpelling'),
                options: sample == null
                    ? const SizedBox.shrink()
                    : _options(context, sample, preview: true),
              ),
              onPick: (level) {
                if (_starting) return;
                setState(() {
                  _ladder.selectForSetup(level);
                  _noWords = false;
                });
              },
            ),
          Text(L.t('pseudowordEcho'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('pwEchoConfigDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(L.t('langToTrain'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('echo-lang'),
            keyPrefix: 'echo-lang',
            langs: _languages,
            value: _target,
            label: _names.name,
            onChanged: _pickLang,
          ),
          const SizedBox(height: 4),
          if (!_study)
            Text(
              L.t('pwEchoUnsupportedNote'),
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: 12),
          Text(
            L.t('pwEchoLvlAuto').replaceAll('{n}', '${_ladder.level}'),
            style: theme.textTheme.titleSmall,
          ),
          if (rule != null) ...[
            const SizedBox(height: 8),
            Text(
              rule.$1,
              key: const Key('echo-rule'),
              style: theme.textTheme.titleSmall,
            ),
            Text(rule.$2, style: theme.textTheme.bodySmall),
          ],
          if (!shellOwnsStart) ?_setupNotice(),
          const SizedBox(height: 16),
          if (!shellOwnsStart)
            FilledButton(
              key: const Key('echo-start'),
              onPressed: _canStart ? _start : null,
              child: Text(L.t('start')),
            ),
        ],
      ),
    );
  }

  Widget _playing(BuildContext context, double h) => SizedBox(
    height: h,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L.t('pwEchoPickSpelling'), textAlign: TextAlign.center),
          if (_study && _target == 'zh')
            Text(L.t('pgStudyOptionsAreShownInPinyin')),
          ListeningPromptStatus(
            controller: _sound,
            soundOn: _voice?.soundOn() ?? false,
          ),
        ],
      ),
    ),
  );

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result(BuildContext context, double h) => SizedBox(
    height: h,
    child: LevelResult.rankedRound(
      passed: _passed,
      countedWin: _countedWin,
      playedLevel: _levelPlayed,
      ladder: _ladder,
      score:
          '${L.t('hud_correct')}: $_hits / ${_rounds.length} · ${L.t('hud_errors')}: $_errors',
      next: () {
        if (_ladder.lastUnlock?.from != _levelPlayed) {
          _ladder.selectForSetup(_levelPlayed);
        }
        unawaited(_start());
      },
      settings: () => setState(() => _phase = EchoPhase.config),
    ),
  );

  Widget _options(BuildContext context, EchoRound r, {bool preview = false}) {
    final scheme = Theme.of(context).colorScheme;
    final answered = preview ? null : _answered;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: LayoutBuilder(
        builder: (context, c) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in r.options)
              SizedBox(
                width: (c.maxWidth - 8) / 2,
                height: 56,
                child: FilledButton(
                  key: Key('echo-option-$o'),
                  onPressed: !preview && answered == null && _sound.canAnswer
                      ? () => _pick(o)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: answered == null
                        ? scheme.surfaceContainerHighest
                        : o == r.word
                        ? _good
                        : o == answered
                        ? _bad
                        : scheme.surfaceContainerHighest,
                    foregroundColor:
                        answered != null && (o == r.word || o == answered)
                        ? Colors.white
                        : scheme.onSurface,
                    disabledBackgroundColor: preview
                        ? scheme.surfaceContainerHighest
                        : answered == null
                        ? null
                        : (o == r.word ? _good : (o == answered ? _bad : null)),
                    disabledForegroundColor: preview
                        ? scheme.onSurface
                        : answered != null && (o == r.word || o == answered)
                        ? Colors.white
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(o, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Поле разбора: четыре написания. Разбираемая ловушка обведена, место отличия подчёркнуто; отсеянные
/// бледнеют и зачёркнуты; в ответе услышанное обведено зелёным. Карточка со словом звучит сама.
class _EchoLessonBoard extends StatefulWidget {
  const _EchoLessonBoard({
    required this.card,
    required this.options,
    required this.speechByOption,
    required this.answer,
    required this.lang,
    required this.voice,
    required this.side,
  });

  final EchoCard card;
  final List<String> options;
  final Map<String, String> speechByOption;
  final String answer;
  final String lang;
  final VoiceLayer? voice;
  final double side;

  @override
  State<_EchoLessonBoard> createState() => _EchoLessonBoardState();
}

class _EchoLessonBoardState extends State<_EchoLessonBoard>
    with SingleTickerProviderStateMixin {
  late final LessonCue _cue = LessonCue(this);

  @override
  void initState() {
    super.initState();
    // Как в вебе: через 350 мс, темп 0,85.
    final words = widget.card.speak;
    _cue.run(
      words.length,
      (i) => widget.voice?.speak(
        widget.speechByOption[words[i]] ?? words[i],
        widget.lang,
        rate: 0.85,
      ),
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
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: widget.side,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var k = 0; k < widget.options.length; k += 1)
              () {
                final o = widget.options[k];
                final current = c.kind == 'drop' && c.variant == o;
                final dropped = c.dropped.contains(o) && !current;
                final answer =
                    (c.kind == 'answer' || c.kind == 'done') &&
                    o == widget.answer;
                final r = o.runes.toList();
                final (from, to) = current && c.at != null ? c.at! : (0, 0);
                String part(int a, int b) => String.fromCharCodes(
                  r.sublist(a.clamp(0, r.length), b.clamp(0, r.length)),
                );
                final base = TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                  decoration: dropped ? TextDecoration.lineThrough : null,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Opacity(
                    opacity: dropped ? 0.45 : 1,
                    child: Container(
                      key: ValueKey('echo-lesson-option-$k'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: answer
                            ? Border.all(color: _good, width: 3)
                            : current
                            ? Border.all(color: _accent, width: 3)
                            : Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text.rich(
                        TextSpan(
                          style: base,
                          children: [
                            TextSpan(text: part(0, from)),
                            if (to > from)
                              TextSpan(
                                text: part(from, to),
                                style: const TextStyle(
                                  color: _accent,
                                  decoration: TextDecoration.underline,
                                  decorationColor: _accent,
                                ),
                              ),
                            TextSpan(text: part(to, r.length)),
                          ],
                        ),
                        key: ValueKey('echo-lesson-text-$k'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                );
              }(),
          ],
        ),
      ),
    );
  }
}

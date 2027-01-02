import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

import '../language_championship/dictation_series.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/audio_host.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_mode_page.dart';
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
import '../cloze/model.dart';
import '../cloze/phrase_bank.dart';
import '../hearing_common/setup_notice.dart';
import '../hearing_common/trail_attempt.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_round.dart';
import '../languages/learning_setup.dart';
import '../vocab_srs/typing.dart';
import 'lesson.dart';
import 'model.dart';

/// «Диктант» — экран раздела «Языки» на Flutter. Правила и сверка с живым TS — в
/// `model.dart` и `test/dictation_test.dart`.
///
/// Звучит фраза целиком; на экране она НЕ написана — ненабранные знаки стоят
/// точками. Печатать по памяти на слух; опечатка держит курсор на месте. Три
/// ошибки подряд на одном знаке открывают его слог.
///
/// В личном режиме советуем физическую клавиатуру. Тропа принимает и системную
/// экранную: тот же посимвольный ввод без подсказок, вставки или автозамены.
enum DictationPhase { config, playing, result }

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFF43F5E);

bool _dictationPunctuation(String ch) =>
    isPunct(ch) || '。、「」！？،؛؟'.contains(ch);

bool _desktop() => const {
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
}.contains(defaultTargetPlatform);

class DictationScreen extends StatefulWidget {
  const DictationScreen({
    super.key,
    required this.state,
    this.clock,
    this.random,
    this.voice,
    this.noise,
    this.keyboard,
  });
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final VoiceLayer? voice;
  final NoiseLayer? noise;

  /// Есть ли настоящая клавиатура. Пусто — по платформе.
  final bool? keyboard;

  @override
  State<DictationScreen> createState() => _DictationScreenState();
}

class _DictationScreenState extends State<DictationScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  var _preparing = false;
  var _noWords = false;
  String? _learningRun;
  Map<String, List<ClozePhrase>>? _cloze;
  List<Map<String, String>> _vocab = const [];
  Set<String> _vowels = const {};
  LangNames _names = LangNames.empty;
  VoiceLayer? _voice;
  NoiseLayer? _noise;
  VoiceBlock? _block;
  late final double Function() _rng = widget.random ?? Random().nextDouble;
  late final bool _keyboard = widget.keyboard ?? _desktop();
  late final _trail = hearingTrailCheckpoint(widget.state);
  bool get _usesCourse => languageLearningPilot && _trail == null;
  String get _stimulus => jsonEncode([_target, for (final p in _phrases) p.text]);

  DictationPhase _phase = DictationPhase.config;
  String _targetLang = 'en';
  bool _draftLanguage = false;
  List<DictationPhrase> _phrases = const [];
  DictationLevelParams _params = dictationLevelParams(1);
  int _idx = 0;
  int _done = 0;
  int _chars = 0;
  int _typos = 0;
  int _replays = 0;
  int _levelPlayed = 1;
  int _practiceStage = 0;
  int _startMs = 0;
  bool _passed = false;
  bool _countedWin = false;
  TypingState? _typing;
  int? _errorAt;

  /// Последняя НЕВЕРНАЯ клавиша — видна на месте курсора красным. Без неё человек жмёт клавиши
  /// и не видит ни одной буквы: курсор стоит на ошибке, а знак скрыт точкой (отзыв a23ae078:
  /// «не видно слова под клавиатурой»). Ответа она не раскрывает — это набор самого человека.
  String? _wrongKey;
  int _streakPos = -1, _streak = 0, _revealTo = 0;
  late final _sound = ListeningPromptController(
    isVisible: () => mounted && (ModalRoute.of(context)?.isCurrent ?? true),
    onChange: () {
      if (mounted) setState(() {});
    },
  );

  static const String _langKey = 'psygames_dictation_lang';

  int get _now =>
      (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();
  String get _base => _usesCourse
      ? learningAnchor(widget.state)
      : widget.state.language;
  List<String> get _langs => [
    for (final l in dictationLangs(_cloze ?? const {}, _vocab))
      if (l != _base || _trail != null) l,
  ];
  String get _target {
    final langs = _langs;
    return langs.contains(_targetLang)
        ? _targetLang
        : (langs.isEmpty ? 'en' : langs.first);
  }

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'dictation',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _sound.dispose();
    _voice?.cancel();
    _noise?.stop();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final cloze = await loadClozePhrases(pilot: _usesCourse);
    final vocab = _usesCourse
        ? await loadLearningVocabulary()
        : [
            for (final e in await loadJsonAsset(
              'assets/vocab/translation-vocab.json',
            ) as List<dynamic>)
              (e as Map).map((k, v) => MapEntry('$k', '$v')),
          ];
    if (_usesCourse) await _learning.loadCourse();
    final vowels = {
      for (final v
          in ((await loadJsonAsset('assets/vocab/dictation.json')
                  as Map)['vowels']
              as List))
        '$v',
    };
    final names = await LangNames.load();
    final voice = widget.voice ?? await AudioHost.voice(widget.state);
    final noise = widget.noise ?? AudioHost.noise(widget.state);
    if (!mounted) return;
    setState(() {
      _cloze = cloze;
      _vocab = vocab;
      _vowels = vowels;
      _names = names;
      _voice = voice;
      _noise = noise;
      final langs = dictationLangs(cloze, vocab);
      final fromStep = GamePreset.str('targetLang', '');
      _targetLang = langs.contains(fromStep)
          ? fromStep
          : (_base == 'en' ? 'es' : 'en');
      if (!GamePreset.isPreset && !langs.contains(fromStep)) {
        final saved = widget.state.get(_langKey);
        if (saved != null && langs.contains(saved)) _targetLang = saved;
      }
    });
    await _checkVoice();
    if (mounted && GamePreset.autostart) await _start();
  }

  Future<void> _checkVoice() async {
    final target = _target;
    final b = await _voice?.blockedReason(target);
    if (mounted && target == _target) setState(() => _block = b);
  }

  Future<void> _saveLanguage() async {
    if (!_draftLanguage || GamePreset.autostart || GamePreset.isTransit) return;
    _draftLanguage = false;
    await widget.state.set(_langKey, _target);
  }

  Future<void> _pickLang(String code) async {
    if (_preparing) return;
    setState(() {
      _targetLang = code;
      _noWords = false;
      _draftLanguage = true;
    });
    await _checkVoice();
  }

  Future<void> _startPractice(int stage) async {
    if (!mounted || _target != 'en' || GamePreset.params.isNotEmpty || languageLearningPilot) return;
    final voice = _voice;
    if (voice == null || !voice.soundOn() || !await voice.hasSystemVoice('en')) {
      if (mounted) {
        setState(() {
          _practiceStage = 0;
          _phase = DictationPhase.config;
          _block = voice?.soundOn() == false ? VoiceBlock.soundOff : VoiceBlock.noVoice;
        });
      }
      return;
    }
    if (!mounted) return;
    final fit = [...dictationPracticePhrases(stage)];
    for (var i = fit.length - 1; i > 0; i--) {
      final j = (_rng() * (i + 1)).floor();
      final t = fit[i]; fit[i] = fit[j]; fit[j] = t;
    }
    setState(() {
      _practiceStage = stage;
      _params = dictationLevelParams(1);
      _phrases = fit.take(_params.count).toList();
      _idx = 0; _done = 0; _chars = 0; _typos = 0; _replays = 0;
      _startMs = _now;
      _phase = DictationPhase.playing;
    });
    await _present();
  }

  Future<void> _start() async {
    if (_preparing || !mounted || (_trail != null && _block != null)) return;
    final target = _target;
    final p = dictationLevelParams(_ladder.level);
    final all = buildDictationPhrases(_cloze!, _vocab, target);
    final List<DictationPhrase> fit;
    if (_usesCourse) {
      setState(() => _preparing = true);
      try {
        if (!await prepareLearning(
              context: context,
              store: _learning,
              languages: [target],
              anchor: _base,
              vocabulary: _vocab,
              names: _names,
              auto: GamePreset.autostart,
            ) ||
            !mounted ||
            target != _target) {
          return;
        }
        _learningRun = learningWorkoutId(GamePreset.flag('bilingual'));
        final byWord = <String, DictationPhrase>{};
        final lengthFit = levelPhrases(all, _ladder.level).toSet();
        final alreadyStudied = _learning.read(target).words;
        for (final phrase in all) {
          final id = 'v:${phrase.answerEn}';
          if (lengthFit.contains(phrase)) {
            if (!lengthFit.contains(byWord[id])) byWord[id] = phrase;
          } else if (alreadyStudied.containsKey(id)) {
            byWord.putIfAbsent(id, () => phrase);
          }
        }
        final round = learningRound(
          store: _learning,
          game: 'dictation',
          lang: target,
          catalog: _vocab,
          eligible: byWord.keys.toSet(),
          count: p.count,
          newLimit: _learning.newWordLimit(1, 0, _learningRun),
          rng: _rng,
        );
        fit = [
          for (final id in round.ids)
            round.filler.contains(id) ? dictationFiller(byWord[id]!) : byWord[id]!,
        ];
      } finally {
        if (mounted) setState(() => _preparing = false);
      }
    } else {
      fit = [...levelPhrases(all, _ladder.level)];
      final random = _trail == null ? _rng : Random(_trail.seed).nextDouble;
      for (var i = fit.length - 1; i > 0; i -= 1) {
        final j = (random() * (i + 1)).floor();
        final t = fit[i];
        fit[i] = fit[j];
        fit[j] = t;
      }
    }
    if (fit.isEmpty) {
      setState(() {
        _noWords = true;
        _phase = DictationPhase.config;
      });
      return;
    }
    LessonUsed.reset();
    final saved = _trail?.read();
    setState(() {
      _params = p;
      _noWords = false;
      _phrases = _usesCourse ? fit : fit.take(p.count).toList();
      final progress = saved?['phrase'];
      _idx = saved?['stimulus'] == _stimulus && progress is int &&
          progress >= 0 && progress < _phrases.length ? progress : 0;
      _done = _idx;
      _chars = _phrases.take(_idx).fold(0, (sum, p) => sum + p.length);
      _typos = _savedInt(saved, 'typos');
      _replays = _savedInt(saved, 'replays');
      _levelPlayed = _ladder.level;
      _startMs = _now - _savedInt(saved, 'elapsedMs');
      _phase = DictationPhase.playing;
    });
    await _saveLanguage();
    if (!mounted || _phase != DictationPhase.playing) return;
    await _present(saved: saved);
  }

  int _savedInt(Map<String, Object?>? saved, String key) {
    final value = saved?[key];
    return saved?['stimulus'] == _stimulus && saved?['phrase'] == _idx &&
        value is int && value >= 0 ? value : 0;
  }

  void _saveTrail() {
    final trail = _trail;
    if (trail == null || LessonUsed.inRound) return;
    final st = _typing;
    if (st == null || st.finishedAt != null) return;
    unawaited(trail.save({
      'stimulus': _stimulus, 'phrase': _idx, 'cursor': st.pos,
      'keyErrors': st.errors, 'typos': _typos, 'replays': _replays,
      'elapsedMs': max(0, _now - _startMs),
      'revealTo': _revealTo, 'streak': _streak, 'streakPos': _streakPos,
    }));
  }

  Future<void> _present({Map<String, Object?>? saved}) async {
    if (_usesCourse) {
      _sound.clear();
      setState(() => _typing = null);
      while (_idx < _phrases.length) {
        final phrase = _phrases[_idx];
        final accepted = !phrase.study || await _learning.show((
          lang: _target,
          id: 'v:${phrase.answerEn}',
        ), runId: _learningRun);
        if (!mounted || _phase != DictationPhase.playing) return;
        if (accepted) break;
        setState(() => _phrases.removeAt(_idx));
      }
      if (_idx >= _phrases.length) {
        if (_done > 0) {
          await _finish();
        } else {
          setState(() {
            _noWords = true;
            _phase = DictationPhase.config;
          });
        }
        return;
      }
      // Keep the unadmitted candidates as fallbacks until the last slot.
      if (_idx + 1 == _params.count && _phrases.length > _params.count) {
        _phrases.length = _params.count;
      }
    }
    final phrase = _phrases[_idx];
    setState(() {
      final typing = TypingState.create(
        [phrase.text],
        lenient: true,
        nowMs: () => _now,
        punctuation: _usesCourse ? _dictationPunctuation : isPunct,
      );
      final cursor = _savedInt(saved, 'cursor');
      if (cursor >= typing.pos && cursor < typing.pattern.length) {
        for (var i = typing.pos; i < cursor; i++) {
          typing.marks[i] = Mark.correct;
        }
        typing.pos = cursor;
        typing.errors = _savedInt(saved, 'keyErrors');
      }
      _typing = typing;
      _errorAt = null;
      _wrongKey = null;
      _streak = _savedInt(saved, 'streak');
      _streakPos = _streak == 0 ? -1 : _savedInt(saved, 'streakPos');
      _revealTo = min(typing.pattern.length, _savedInt(saved, 'revealTo'));
    });
    // Пауза на сложных уровнях начинается только после услышанной фразы.
    _sound.present(
      _practiceStage > 0 ? ListeningPrompt(
        autoDelay: const Duration(milliseconds: 450),
        cancelPlayback: _voice?.cancel,
        play: (current) async {
          final voice = _voice;
          if (voice == null || !voice.soundOn() || !current() ||
              !await voice.hasSystemVoice('en') || !current()) {
            return false;
          }
          return voice.backend.speakSystem(phrase.text, voiceBcp47['en']!, _params.rate);
        },
      ) : ListeningPrompt.speech(
        voice: _voice,
        text: phrase.text,
        lang: _target,
        rate: _params.rate,
        noise: _noise,
        snrDb: _params.snrDb,
        autoDelay: const Duration(milliseconds: 450),
        answerDelay: Duration(milliseconds: _params.delayMs),
      ),
    );
    _saveTrail();
  }

  void _replay() {
    if (_phase != DictationPhase.playing) return;
    if (_sound.replay()) {
      _replays += 1;
      _saveTrail();
    }
  }

  void _key(String ch) {
    final st = _typing;
    if (st == null || !_sound.canAnswer || _phase != DictationPhase.playing) {
      return;
    }
    final before = st.errors;
    final r = st.pressChar(ch, blockOnError: true, lenient: true);
    final right = st.errors == before;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() {
      _errorAt = st.errors > before ? st.pos : null;
      _wrongKey = st.errors > before ? ch : null;
      if (st.errors > before) {
        _streak = _streakPos == st.pos ? _streak + 1 : 1;
        _streakPos = st.pos;
        if (_streak >= dictationErrorsBeforeHint) {
          // Подсказка только растёт вперёд: открытое назад не закрываем.
          _revealTo = max(_revealTo, syllableEnd(st.pattern, st.pos, _vowels));
        }
      } else {
        _streakPos = -1;
        _streak = 0;
      }
    });
    if (r.finished) {
      unawaited(_phraseDone(st.errors));
    } else {
      _saveTrail();
    }
  }

  void _backspace() {
    final st = _typing;
    if (st == null || !_sound.canAnswer || _phase != DictationPhase.playing) {
      return;
    }
    setState(() {
      st.backspace();
      _errorAt = null;
      _wrongKey = null;
    });
    _saveTrail();
  }

  Future<void> _phraseDone(int typos) async {
    if (_usesCourse) {
      final word = (lang: _target, id: 'v:${_phrases[_idx].answerEn}');
      _sound.clear();
      setState(() => _typing = null);
      if (_phrases[_idx].study) {
        await _learning.answer(word, WordEvidence.listening, typos == 0);
      }
      if (!mounted) return;
    }
    _chars += _phrases[_idx].length;
    _typos += typos;
    _done += 1;
    if (_idx + 1 >= _phrases.length) {
      if (_practiceStage > 0) {
        final stage = _practiceStage;
        if (stage == 1) {
          await _startPractice(2);
        } else {
          _practiceStage = 0;
          await _start();
        }
        return;
      }
      await _finish();
      return;
    }
    setState(() => _idx += 1);
    await _present();
  }

  Future<void> _finish() async {
    await _trail?.clear();
    if (!mounted) return;
    final secs = (_now - _startMs) / 1000;
    final s = dictationSummary(_chars, _typos, secs);
    // `weak_keys` веб шлёт пустым: слабые знаки там не считаются (30.09.2026) —
    // пишем так же, чтобы статистика половин не расходилась.
    final details = <String, Object?>{
      'level': _levelPlayed,
      'chars': _chars,
      'typos': _typos,
      'cpm': s.cpm,
      'accuracy': s.accuracy,
      'replays': _replays,
      'target_lang': _target,
      'weak_keys': const <String>[],
    };
    var counted = false;
    if (s.passed) {
      counted = await _ladder.win(
        score: s.cpm,
        timeSeconds: secs.round(),
        errors: _typos,
        mode: _target,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    } else {
      await _ladder.fail(
        score: s.cpm,
        timeSeconds: secs.round(),
        errors: _typos,
        mode: _target,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = s.passed;
        _countedWin = counted;
        _phase = DictationPhase.result;
      });
    }
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachDictIntro' => L.t('teachDictIntro'),
      'teachDictListen' => L.t('teachDictListen'),
      'teachDictChunk' => L.t('teachDictChunk'),
      'teachDictStuck' => L.t('teachDictStuck'),
      _ => L.t('teachDictDone'),
    };
    args.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }

  final Random _lessonRandom = Random();

  /// 🎓 Разбор по шагам (раздел «Память и слух», `lesson.dart`) вместо демо-карточки: фраза уровня,
  /// не текущая, кусками по два-три слова (китайская — клаузами), каждый кусок проговаривается.
  /// Идёт партия — разбор делает её незачётной (LessonUsed).
  Future<void> _openLesson() async {
    final cloze = _cloze;
    if (cloze == null) return;
    final pool = [
      for (final p in levelPhrases(
        buildDictationPhrases(cloze, _vocab, _target),
        _ladder.level,
      ))
        p.text,
    ];
    final playing = _phase == DictationPhase.playing && _idx < _phrases.length;
    final r = dictationLessonCards(
      pool: pool,
      lang: _target,
      exclude: playing ? _phrases[_idx].text : null,
      rnd: _lessonRandom.nextDouble,
    );
    if (r == null) return;
    if (playing) LessonUsed.mark();
    _sound.suspend();
    await _voice?.cancel();
    await _noise?.stop();
    final steps = dictationLessonSteps(r.cards, _teach);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('dictation'),
          steps: steps,
          board: (context, side, i) {
            final card =
                steps[i.clamp(0, steps.length - 1)].payload as DictCard;
            return KeyedSubtree(
              key: ValueKey('dict-lesson-$i'),
              child: _DictLessonBoard(
                card: card,
                chunks: r.chunks,
                lang: _target,
                voice: _voice,
                rate: _params.rate,
                side: side,
              ),
            );
          },
        ),
      ),
    );
    await _voice?.cancel();
    if (mounted) _sound.resume(needsPrompt: _phase == DictationPhase.playing);
  }

  @override
  Widget build(BuildContext context) {
    if (_cloze == null) {
      return GameShell(
        title: L.t('dictation'),
        field: (c, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final playing = _phase == DictationPhase.playing;
    final home = showPersonalGameHome(_phase == DictationPhase.config);
    return GameShell(
      title: L.t('dictation'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(
              key: const Key('dict-start'),
              onTap: _canStart ? _start : null,
            )
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: _openLesson,
      hud: !playing
          ? const []
          : [
              HudItem(
                label: L.t('round'),
                value:
                    '${min(_idx + 1, _phrases.length)}/${min(_phrases.length, _params.count)} · ${_practiceStage > 0 ? '${L.t('abName_practice_run')} $_practiceStage/2' : '${L.t('label_level_short')}$_levelPlayed'}',
                icon: Icons.numbers,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$_done',
                icon: Icons.check,
              ),
            ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          DictationPhase.config => _config(context, h, shellOwnsStart: home),
          DictationPhase.playing => _playing(context, h),
          DictationPhase.result => _result(context, h),
        },
      ),
      // «Повторить звук» — в нижнем тулбаре каркаса, не кнопкой в центре поля: Денис 31.10 — «управление,
      // если тулбар позволяет, идёт в него: тянуться в низ экрана проще, чем в центр» (CHATS_RULES.md §1в).
      auxRow: playing
          ? AuxBar(
              children: [
                AuxAction(
                  key: const Key('dict-replay'),
                  icon: Icons.volume_up,
                  label: L.t('replaySound'),
                  onPressed: _sound.playing ? null : _replay,
                ),
              ],
            )
          : null,
      toolbar: playing
          ? _answer(context)
          : home && ((!_keyboard && _trail == null) || _block != null || _noWords)
          ? Column(mainAxisSize: MainAxisSize.min, children: _setupNotices())
          : null,
    );
  }

  List<Widget> _setupNotices() => [
    if (!_keyboard && _trail == null)
      HearingSetupNotice(
        key: const Key('dict-keyboard-warning'),
        icon: Icons.desktop_windows_outlined,
        message: L.t('dictationNeedsKeyboard'),
      ),
    if (_block != null)
      HearingSetupNotice(
        key: const Key('dict-voice-warning'),
        icon: Icons.volume_off,
        message: _block == VoiceBlock.soundOff
            ? L.t('voiceSoundOff')
            : L.f('voiceMissingLang', {'lang': _names.name(_target)}),
      ),
    if (_noWords)
      HearingSetupNotice(
        icon: Icons.info_outline,
        message: L.t('pgStudyThereAreNoPhrasesWith'),
      ),
  ];

  bool get _canStart => !_preparing && (_trail == null || _block == null);

  Widget? _setupField() {
    final phrases = levelPhrases(
      buildDictationPhrases(_cloze!, _vocab, _target),
      _ladder.level,
    );
    if (phrases.isEmpty) return null;
    final sample = phrases[Random(19784 + _ladder.level).nextInt(phrases.length)];
    final typing = TypingState.create(
      [sample.text],
      lenient: true,
      nowMs: () => 0,
      punctuation: languageLearningPilot ? _dictationPunctuation : isPunct,
    );
    return Padding(
      padding: const EdgeInsets.all(14),
      child: FittedBox(
        key: const Key('dict-setup-field'),
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 312,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.headphones_outlined, size: 28),
              const SizedBox(height: 8),
              _DictationPattern(
                state: typing, lang: _target, keyPrefix: 'dict-setup',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _config(
    BuildContext context,
    double h, {
    required bool shellOwnsStart,
  }) {
    final theme = Theme.of(context);
    return SizedBox(
      height: h,
      child: ListView(
        key: const Key('dictation-setup-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'dictation',
              icon: Icons.headphones_outlined,
              ladder: _ladder,
              preview: _setupField(),
              onPick: (level) {
                if (_preparing) return;
                setState(() {
                  _ladder.selectForSetup(level);
                  _noWords = false;
                });
              },
            ),
          if (shellOwnsStart && _target == 'en' && GamePreset.params.isEmpty && !languageLearningPilot)
            OutlinedButton(
              key: const Key('dict-practice'),
              onPressed: _canStart ? () => _startPractice(1) : null,
              child: Text(L.t('abName_practice_run')),
            ),
          Text(L.t('dictation'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('dictationConfigDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(L.t('langToTrain'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('dict-lang'),
            keyPrefix: 'dict-lang',
            langs: _langs,
            value: _target,
            label: _names.name,
            onChanged: (code) {
              if (!_preparing) _pickLang(code);
            },
          ),
          if (_trail == null && !GamePreset.autostart && !GamePreset.isTransit)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                for (final kind in DictationSeriesKind.values)
                  OutlinedButton(
                    key: ValueKey('dictation-series-${kind.name}'),
                    onPressed: () => openGameMode(
                      context,
                      route: kind.route,
                      builder: (_) => DictationSeriesScreen(
                        state: widget.state,
                        kind: kind,
                        voice: widget.voice,
                      ),
                    ),
                    child: Text(kind.title),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            '${L.t('level')} ${_ladder.level}',
            style: theme.textTheme.titleMedium,
          ),
          if (!shellOwnsStart) ..._setupNotices(),
          const SizedBox(height: 16),
          if (!shellOwnsStart)
            FilledButton(
              key: const Key('dict-start'),
              onPressed: _canStart ? _start : null,
              child: Text(L.t('start')),
            ),
        ],
      ),
    );
  }

  Widget _playing(BuildContext context, double h) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SizedBox(
      height: h,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              L.t('dictationTask'),
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            ListeningPromptStatus(
              controller: _sound,
              soundOn: _voice?.soundOn() ?? false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _answer(BuildContext context) {
    final st = _typing;
    if (!_sound.unlocked || st == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Icon(Icons.hourglass_empty, key: Key('dict-wait'), size: 30),
      );
    }
    return _DictationTyping(
      state: st,
      lang: _target,
      errorAt: _errorAt,
      wrongKey: _wrongKey,
      revealTo: _revealTo,
      hint: L.t('dictationHint'),
      onKey: _key,
      onBackspace: _backspace,
      allowComposition: _usesCourse,
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result(BuildContext context, double h) {
    final s = dictationSummary(_chars, _typos, (_now - _startMs) / 1000);
    return SizedBox(
      height: h,
      child: LevelResult.rankedRound(
        passed: _passed,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        score: '${s.cpm} · ${s.accuracy}% · ${L.t('hud_errors')}: $_typos',
        next: () {
          if (_ladder.lastUnlock?.from != _levelPlayed) {
            _ladder.selectForSetup(_levelPlayed);
          }
          unawaited(_start());
        },
        settings: () => setState(() => _phase = DictationPhase.config),
      ),
    );
  }
}

/// ПОЛЕ НАБОРА ДИКТАНТА: ненабранные знаки — точками, ввод принимает ДВИЖОК.
///
/// ⚠️ Скрыта и ТЕКУЩАЯ буква: иначе фразу можно прочитать по знаку, вообще не
/// слушая. Позицию курсора несёт подчёркивание. Поле-приёмник невидимо и после
/// каждого символа сбрасывается — вставка куском не проходит.
class _DictationTyping extends StatefulWidget {
  const _DictationTyping({
    required this.state,
    required this.lang,
    required this.errorAt,
    this.wrongKey,
    required this.revealTo,
    required this.hint,
    required this.onKey,
    required this.onBackspace,
    required this.allowComposition,
  });
  final TypingState state;
  final String lang;
  final int? errorAt;
  final String? wrongKey;
  final int revealTo;
  final String hint;
  final void Function(String) onKey;
  final VoidCallback onBackspace;
  final bool allowComposition;

  @override
  State<_DictationTyping> createState() => _DictationTypingState();
}

class _DictationTypingState extends State<_DictationTyping> {
  // Поле держит один «служебный» знак: его стирание — это Backspace человека.
  static const String _sentinel = '​';
  static const _emptyValue = TextEditingValue(
    text: _sentinel,
    selection: TextSelection.collapsed(offset: 1),
  );
  final _ctrl = TextEditingController.fromValue(_emptyValue);
  final _focus = FocusNode();
  var _composing = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_changed);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    final value = _ctrl.value;
    if (widget.allowComposition &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed) {
      _composing = true;
      return;
    }
    final composed = _composing;
    _composing = false;
    if (value.text == _sentinel) return;
    final text = value.text.replaceAll(_sentinel, '');
    if (text.isEmpty) {
      widget.onBackspace();
    } else if (composed) {
      for (final character in text.characters) {
        final before = widget.state.pos;
        widget.onKey(character);
        if (widget.state.pos == before || widget.state.finishedAt != null) {
          break;
        }
      }
    } else {
      widget.onKey(text.characters.last);
    }
    _ctrl.value = _emptyValue;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _focus.requestFocus(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DictationPattern(
              state: widget.state,
              lang: widget.lang,
              errorAt: widget.errorAt,
              wrongKey: widget.wrongKey,
              revealTo: widget.revealTo,
            ),
            const SizedBox(height: 4),
            Text(
              widget.hint,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            SizedBox(
              height: 1,
              child: TextField(
                key: const Key('dict-input'),
                controller: _ctrl,
                focusNode: _focus,
                autofocus: true,
                showCursor: false,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(color: Colors.transparent, fontSize: 1),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                ),
                textDirection: widget.lang == 'ar' ? TextDirection.rtl : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DictationPattern extends StatelessWidget {
  const _DictationPattern({
    required this.state,
    required this.lang,
    this.errorAt,
    this.wrongKey,
    this.revealTo = 0,
    this.keyPrefix = 'dict',
  });

  final TypingState state;
  final String lang;
  final int? errorAt;
  final String? wrongKey;
  final int revealTo;
  final String keyPrefix;

  Widget _arabicPattern(TypingState state, ColorScheme scheme) {
    final pos = state.pos;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: state.pattern.substring(0, pos),
            style: const TextStyle(color: _good),
          ),
          if (pos < state.pattern.length)
            TextSpan(
              text: pos < revealTo
                  ? state.pattern[pos]
                  : wrongKey ?? (state.pattern[pos] == ' ' ? ' ' : '·'),
              style: TextStyle(
                color: errorAt == null ? scheme.onSurface : _bad,
                decoration: TextDecoration.underline,
              ),
            ),
          if (pos < state.pattern.length)
            TextSpan(
              text: [
                for (var index = pos + 1; index < state.pattern.length; index++)
                  index < revealTo || state.pattern[index] == ' '
                      ? state.pattern[index]
                      : '·',
              ].join(),
            ),
        ],
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 26, color: scheme.onSurfaceVariant),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = state;
    final scheme = Theme.of(context).colorScheme;
    return lang == 'ar'
      ? _arabicPattern(st, scheme)
      : Wrap(
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < st.pattern.length; i += 1)
            Container(
              key: Key('$keyPrefix-char-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 1),
              decoration: i == st.pos
                  ? BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: errorAt != null
                              ? _bad
                              : scheme.onSurface,
                          width: 3,
                        ),
                      ),
                    )
                  : null,
              child: Text(
                i < st.pos && st.marks[i] == Mark.correct
                    ? st.pattern[i]
                    : (i == st.pos &&
                          i >= revealTo &&
                          errorAt != null &&
                          wrongKey != null)
                    ? wrongKey!
                    : (i >= revealTo
                          ? (st.pattern[i] == ' ' ? ' ' : '·')
                          : st.pattern[i]),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  color: i < st.pos && st.marks[i] == Mark.correct
                      ? _good
                      : (i == st.pos && errorAt != null
                            ? _bad
                            : scheme.onSurfaceVariant),
                ),
              ),
            ),
        ],
      );
  }
}

/// Поле разбора: набранные куски, текущий — выделен, остальные — точками. При показе карточка
/// проговаривает свою фразу или кусок тем же голосом, что и партия.
class _DictLessonBoard extends StatefulWidget {
  const _DictLessonBoard({
    required this.card,
    required this.chunks,
    required this.lang,
    required this.voice,
    required this.rate,
    required this.side,
  });

  final DictCard card;
  final List<String> chunks;
  final String lang;
  final VoiceLayer? voice;
  final double rate;
  final double side;

  @override
  State<_DictLessonBoard> createState() => _DictLessonBoardState();
}

class _DictLessonBoardState extends State<_DictLessonBoard> {
  @override
  void initState() {
    super.initState();
    final say = widget.card.speak;
    if (say.isNotEmpty) {
      widget.voice?.speak(
        say.join(widget.lang == 'zh' ? '' : ' '),
        widget.lang,
        rate: widget.rate,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.card;
    final sep = widget.lang == 'zh' ? '' : ' ';
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: widget.side,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var k = 0; k < widget.chunks.length; k += 1)
              Container(
                key: ValueKey('dict-lesson-chunk-$k'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: c.chunk == k
                      ? scheme.primaryContainer
                      : k < c.typed
                      ? scheme.surfaceContainerHighest
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  k < c.typed || c.chunk == k
                      ? widget.chunks[k]
                      : '·' * widget.chunks[k].split(sep).length,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: c.chunk == k
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/audio_host.dart';
import '../../shell/game_preset.dart';
import '../../shell/trail_checkpoint.dart';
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
import '../hearing_common/lesson_cue.dart';
import '../hearing_common/setup_example.dart';
import '../hearing_common/setup_notice.dart';
import 'lesson.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'learning_pairs.dart';
import 'model.dart';

/// «Фонемы: минимальные пары» — экран раздела «Языки» на Flutter. Правила и сверка
/// с живым TS — в `model.dart` и `test/phoneme_pairs_test.dart`.
///
/// Звучит ОДНО слово пары (ship/sheep) — выбрать услышанное из двух написаний.
/// Повтор не штрафуется, только считается.
enum PhPhase { config, playing, result }

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFF43F5E);
const Color _accent = Color(0xFFF7971E);

String? phonemeClipPath(VoiceLayer voice, String word, String lang) {
  final name = voice.samples[lang]?[word];
  if (name == null || !RegExp(r'^[0-9a-f]{16}\.opus$').hasMatch(name)) {
    return null;
  }
  return 'assets/voice/phoneme-pairs/$lang-${name.replaceFirst('.opus', '.m4a')}';
}

Future<bool> _sayPhoneme(
  VoiceLayer voice,
  String word,
  String lang,
  double rate,
  bool Function() current,
) => voice.speak(
  word,
  lang,
  rate: rate,
  stillCurrent: current,
  bundledAsset: phonemeClipPath(voice, word, lang),
);

class PhonemePairsScreen extends StatefulWidget {
  const PhonemePairsScreen({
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
  State<PhonemePairsScreen> createState() => _PhonemePairsScreenState();
}

class _PhonemePairsScreenState extends State<PhonemePairsScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  List<Map<String, String>> _vocabulary = const [];
  bool _starting = false;
  bool _voiceChecking = false;
  String? _runId;
  final _learningWrites = <Future<void>>[];
  PhData? _data;
  LangNames _names = LangNames.empty;
  VoiceLayer? _voice;
  NoiseLayer? _noise;
  VoiceBlock? _block;
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  late final _trail = switch (GamePreset.str('ladderGame')) {
    'hearing_trail' || 'languages_hub_trail' =>
      TrailCheckpoint.current(widget.state, host: GamePreset.str('ladderGame')),
    _ => null,
  };
  bool get _usesCourse => languageLearningPilot && _trail == null;

  PhPhase _phase = PhPhase.config;
  String _targetLang = 'en';
  bool _draftLanguage = false;
  List<PhTrial> _trials = const [];
  PhLevelParams _params = phLevelParams(1);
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

  static const String _langKey = 'psygames_phoneme_pairs_targetlang';

  int get _now =>
      (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();
  String get _base => languageLearningPilot
      ? learningAnchor(widget.state)
      : widget.state.language;
  String get _target {
    if (_trail != null || languageLearningPilot || _targetLang != _base) return _targetLang;
    return _base == 'en' ? 'es' : 'en';
  }

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'phoneme_pairs',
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
    final original = PhData.fromJson(
      await loadJsonAsset('assets/vocab/phoneme-pairs.json') as Map,
    );
    final data = _usesCourse
        ? await extendLearningPhonemePairs(original)
        : original;
    if (_usesCourse) {
      _vocabulary = await loadLearningVocabulary();
      await _learning.loadCourse();
    }
    final names = await LangNames.load();
    final voice = widget.voice ?? await AudioHost.voice(widget.state);
    final noise = widget.noise ?? AudioHost.noise(widget.state);
    final fromStep = GamePreset.str('targetLang', '');
    var lang = data.pairs.containsKey(fromStep)
        ? fromStep
        : (_base == 'en' ? 'es' : 'en');
    if (!GamePreset.isPreset && !data.pairs.containsKey(fromStep)) {
      final saved = widget.state.get(_langKey);
      if (saved != null && data.pairs.containsKey(saved)) lang = saved;
    }
    if (!mounted) return;
    setState(() {
      _data = data;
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
    if (languageLearningPilot) setState(() => _voiceChecking = true);
    final b = await _voice?.blockedReason(target);
    if (mounted && target == _target) {
      setState(() {
        _block = b;
        _voiceChecking = false;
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
    });
    await _checkVoice();
  }

  Future<void> _start() async {
    if (_starting || _phase == PhPhase.playing || _voiceChecking) {
      return;
    }
    _starting = true;
    try {
      final voice = _voice;
      if (voice == null) return;
      final target = _target;
      final block = await voice.blockedReason(target);
      if (!mounted || target != _target || _phase == PhPhase.playing) return;
      setState(() => _block = block);
      if (block != null) return;
      if (_usesCourse) {
        final ready = await prepareLearning(
          context: context,
          store: _learning,
          languages: [_target],
          anchor: _base,
          vocabulary: _vocabulary,
          names: _names,
          auto: GamePreset.autostart,
        );
        if (!ready || !mounted) return;
      }
      _beginRound();
      if (_phase == PhPhase.playing) await _saveLanguage();
    } finally {
      _starting = false;
    }
  }

  void _beginRound() {
    _advance?.cancel();
    LessonUsed.reset();
    final data = _data!;
    final p = phLevelParams(_ladder.level);
    final target = _target;
    final all = data.pairs[target] ?? data.pairs['en']!;
    final pool = phPool(all, p.easyOnly);
    _runId = _usesCourse
        ? learningWorkoutId(GamePreset.flag('bilingual'))
        : null;
    final trials = _usesCourse
        ? buildLearningPhTrials(
            pool: pool,
            count: p.trials,
            language: target,
            vocabulary: _vocabulary,
            store: _learning,
            random: _rng,
            runId: _runId,
          )
        : buildPhTrials(
            pool,
            p.trials,
            _trail == null ? _rng : Random(_trail.seed).nextDouble,
          );
    final saved = _trail?.read();
    final hits = saved?['hits'];
    final errors = saved?['errors'];
    final canResume = hits is int &&
        errors is int &&
        hits >= 0 &&
        errors >= 0 &&
        hits + errors < trials.length;
    setState(() {
      _params = p;
      _trials = trials;
      _learningWrites.clear();
      _hits = canResume ? hits : 0;
      _errors = canResume ? errors : 0;
      _idx = _hits + _errors;
      _answered = null;
      _replays = 0;
      _levelPlayed = _ladder.level;
      _startMs = _now;
      _phase = PhPhase.playing;
    });
    _sayRound();
  }

  /// Слово звучит через 400 мс после показа пробы — как в вебе.
  void _sayRound() {
    final voice = _voice;
    final word = _trials[_idx].spoken;
    final lang = _target;
    _sound.present(
      ListeningPrompt.speech(
        voice: voice,
        text: word,
        lang: lang,
        rate: _params.rate,
        bundledAsset: voice == null ? null : phonemeClipPath(voice, word, lang),
        noise: _noise,
        snrDb: _params.snrDb,
        autoDelay: const Duration(milliseconds: 400),
      ),
    );
  }

  void _replay() {
    if (_phase != PhPhase.playing || _answered != null) return;
    if (_sound.replay()) _replays += 1;
  }

  void _answer(int choice) {
    if (_phase != PhPhase.playing || _answered != null || !_sound.canAnswer) {
      return;
    }
    final trial = _trials[_idx];
    final ok = choice == trial.correctIdx;
    if (trial.wordId case final id? when !LessonUsed.inRound) {
      _learningWrites.add(_record((lang: _target, id: id), _runId, ok));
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
    final trail = _trail;
    if (trail != null && !LessonUsed.inRound && _idx + 1 < _trials.length) {
      unawaited(trail.save({'hits': _hits, 'errors': _errors}));
    }
    final delay = _params.showWord ? 1100 : (_params.blind ? 450 : 700);
    _advance = Timer(Duration(milliseconds: delay), () {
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
    });
  }

  Future<void> _record(WordId card, String? runId, bool right) async {
    if (await _learning.show(card, runId: runId)) {
      await _learning.answer(card, WordEvidence.listening, right);
    }
  }

  Future<void> _finish() async {
    await Future.wait(_learningWrites);
    await _trail?.clear();
    if (!mounted) return;
    final passed = _errors <= _params.maxErrors;
    final details = <String, Object?>{
      'level': _levelPlayed,
      'hits': _hits,
      'errors': _errors,
      'trials': _params.trials,
      'target_lang': _target,
      'replays': _replays,
    };
    final secs = ((_now - _startMs) / 1000).round();
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        score: phScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: _target,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    } else {
      await _ladder.fail(
        score: phScore(_hits, _errors),
        timeSeconds: secs,
        errors: _errors,
        mode: _target,
        difficulty: 'L$_levelPlayed',
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = PhPhase.result;
      });
    }
  }

  /// Тексты разбора — из словаря, теми же ключами, что зовёт веб-учитель.
  String _teach(String key, Map<String, String> args) {
    var out = switch (key) {
      'teachPhIntro' => L.t('teachPhIntro'),
      'teachPhSpot' => L.t('teachPhSpot'),
      'teachPhVowel' => L.t('teachPhVowel'),
      'teachPhProbe' => L.t('teachPhProbe'),
      'teachPhAnswerSpot' => L.t('teachPhAnswerSpot'),
      'teachPhAnswerVowel' => L.t('teachPhAnswerVowel'),
      _ => L.t('teachPhDone'),
    };
    args.forEach((k, v) => out = out.replaceAll('{$k}', v));
    return out;
  }

  final Random _lessonRandom = Random();

  /// 🎓 Разбор по шагам (раздел «Память и слух», `lesson.dart`) вместо демо-карточки: две пары из пула
  /// уровня, не текущая; где пара расходится — и проба «слушайте только это место».
  /// Идёт партия — разбор делает её незачётной (LessonUsed).
  Future<void> _openLesson() async {
    final data = _data;
    if (data == null) return;
    final playing = _phase == PhPhase.playing && _idx < _trials.length;
    final all = data.pairs[_target] ?? data.pairs['en']!;
    final pool = phPool(
      all,
      playing ? _params.easyOnly : phLevelParams(_ladder.level).easyOnly,
    );
    final r = phLessonCards(
      pool: pool,
      lang: _target,
      exclude: playing ? _trials[_idx].words : null,
      pinyin: data.pinyin,
      rnd: _lessonRandom.nextDouble,
    );
    if (playing) LessonUsed.mark();
    _sound.suspend();
    await _voice?.cancel();
    await _noise?.stop();
    final steps = phLessonSteps(r.cards, _teach);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('phonemePairsShort'),
          steps: steps,
          board: (context, side, i) {
            final card = steps[i.clamp(0, steps.length - 1)].payload as PhCard;
            return KeyedSubtree(
              key: ValueKey('ph-lesson-$i'),
              child: _PhLessonBoard(
                card: card,
                lang: _target,
                pinyin: data.pinyin,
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
        needsPrompt: _phase == PhPhase.playing && _answered == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return GameShell(
        title: L.t('phonemePairsShort'),
        field: (c, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final t = _phase == PhPhase.playing ? _trials[_idx] : null;
    final home = showPersonalGameHome(_phase == PhPhase.config);
    return GameShell(
      title: L.t('phonemePairsShort'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(
              key: const Key('ph-start'),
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
          PhPhase.config => _config(context, h, shellOwnsStart: home),
          PhPhase.playing => _playing(context, h, t!),
          PhPhase.result => _result(context, h),
        },
      ),
      // «Повторить звук» — в нижнем тулбаре каркаса, не кнопкой в центре поля: Денис 31.10 — «управление,
      // если тулбар позволяет, идёт в него: тянуться в низ экрана проще, чем в центр» (CHATS_RULES.md §1в).
      auxRow: t == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('ph-replay'),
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
          : (t == null ? null : _pair(context, t)),
    );
  }

  bool get _canStart =>
      !(_starting ||
          _voiceChecking ||
          (languageLearningPilot && _block != null));

  Widget _voiceWarning() => HearingSetupNotice(
    key: const Key('ph-voice-warning'),
    icon: Icons.volume_off,
    message: _block == VoiceBlock.soundOff
        ? L.t('voiceSoundOff')
        : L.f('voiceMissingLang', {'lang': _names.name(_target)}),
  );

  Widget _config(
    BuildContext context,
    double h, {
    required bool shellOwnsStart,
  }) {
    final theme = Theme.of(context);
    final pool = phPool(
      _data!.pairs[_target] ?? _data!.pairs['en']!,
      phLevelParams(_ladder.level).easyOnly,
    );
    final sample = shellOwnsStart && pool.isNotEmpty
        ? buildPhTrials(pool, 1, Random(253 + _ladder.level).nextDouble).single
        : null;
    return SizedBox(
      height: h,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'phoneme-pairs',
              icon: Icons.hearing,
              ladder: _ladder,
              previewHeight: 224,
              preview: HearingSetupExample(
                key: Key('ph-setup-field-$_target-${_ladder.level}'),
                prompt: L.t('phPairsPickHint'),
                options: sample == null
                    ? const SizedBox.shrink()
                    : _pair(context, sample, preview: true),
              ),
              onPick: (level) {
                if (!_starting) setState(() => _ladder.selectForSetup(level));
              },
            ),
          Text(L.t('phonemePairs'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('phPairsConfigDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(L.t('langToTrain'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('ph-lang'),
            keyPrefix: 'ph-lang',
            langs: [
              for (final l in _data!.langs)
                if (languageLearningPilot || l != _base) l,
            ],
            value: _target,
            label: _names.name,
            onChanged: _pickLang,
          ),
          const SizedBox(height: 12),
          Text(L.t('level'), style: theme.textTheme.titleSmall),
          Text(
            L.t('phPairsLvlAuto').replaceAll('{n}', '${_ladder.level}'),
            style: theme.textTheme.bodySmall,
          ),
          if (!shellOwnsStart && _block != null) _voiceWarning(),
          const SizedBox(height: 16),
          if (!shellOwnsStart)
            FilledButton(
              key: const Key('ph-start'),
              onPressed: _canStart ? _start : null,
              child: Text(L.t('start')),
            ),
        ],
      ),
    );
  }

  Widget _playing(BuildContext context, double h, PhTrial t) {
    final right = _answered != null && _answered == t.correctIdx;
    return SizedBox(
      height: h,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L.t('phPairsPickHint'), textAlign: TextAlign.center),
            ListeningPromptStatus(
              controller: _sound,
              soundOn: _voice?.soundOn() ?? false,
              errorKey: const Key('ph-playback-error'),
            ),
            if (_params.showWord && _answered != null) ...[
              const SizedBox(height: 12),
              Text(
                L.t('phPairsPlayed').replaceAll('{w}', t.spoken),
                key: const Key('ph-played'),
                style: TextStyle(
                  fontSize: 20,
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
      settings: () => setState(() => _phase = PhPhase.config),
    ),
  );

  Widget _pair(BuildContext context, PhTrial t, {bool preview = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 2; i += 1) ...[
            if (i > 0) const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton(
                key: Key('ph-word-$i'),
                onPressed: !preview && _answered == null && _sound.canAnswer
                    ? () => _answer(i)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.surfaceContainerHighest,
                  foregroundColor: scheme.onSurface,
                  // Слепой режим — ни цвета, ни подсветки: верность только звуком.
                  disabledBackgroundColor: preview
                      ? scheme.surfaceContainerHighest
                      : !_params.blind && _answered != null
                      ? (i == t.correctIdx
                            ? _good
                            : (i == _answered ? _bad : null))
                      : null,
                  disabledForegroundColor: preview
                      ? scheme.onSurface
                      : !_params.blind &&
                            _answered != null &&
                            (i == t.correctIdx || i == _answered)
                      ? Colors.white
                      : null,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.wordAt(i),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if ((_data!.pinyin[t.wordAt(i)] ?? '').isNotEmpty)
                      Text(
                        _data!.pinyin[t.wordAt(i)]!,
                        style: const TextStyle(fontSize: 13),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Поле разбора: оба слова пары, место расхождения подчёркнуто (у китайского — в пиньине), на пробе —
/// значок звука, в ответе прозвучавшее обведено. Карточка со словами звучит сама: разбор про слух.
class _PhLessonBoard extends StatefulWidget {
  const _PhLessonBoard({
    required this.card,
    required this.lang,
    required this.pinyin,
    required this.voice,
    required this.side,
  });

  final PhCard card;
  final String lang;
  final Map<String, String> pinyin;
  final VoiceLayer? voice;
  final double side;

  @override
  State<_PhLessonBoard> createState() => _PhLessonBoardState();
}

class _PhLessonBoardState extends State<_PhLessonBoard>
    with SingleTickerProviderStateMixin {
  late final LessonCue _cue = LessonCue(this);

  @override
  void initState() {
    super.initState();
    // Как в вебе: через 350 мс слова по очереди, между ними 450 мс, темп 0,9.
    final words = widget.card.speak;
    _cue.run(words.length, (i) async {
      final voice = widget.voice;
      if (voice != null) {
        await _sayPhoneme(voice, words[i], widget.lang, 0.9, () => mounted);
      }
    }, gap: const Duration(milliseconds: 450));
  }

  @override
  void dispose() {
    _cue.dispose();
    super.dispose();
  }

  TextSpan _marked(String text, PhSpan? s, TextStyle base, Color accent) {
    if (s == null) return TextSpan(text: text, style: base);
    final r = text.runes.toList();
    String part(int from, int to) =>
        String.fromCharCodes(r.sublist(min(from, r.length), min(to, r.length)));
    return TextSpan(
      style: base,
      children: [
        TextSpan(text: part(0, s.$1)),
        TextSpan(
          text: part(s.$1, s.$2),
          style: TextStyle(
            color: accent,
            decoration: TextDecoration.underline,
            decorationColor: accent,
          ),
        ),
        TextSpan(text: part(s.$2, r.length)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.card;
    final pair = c.pair;
    if (pair == null) {
      return Icon(
        Icons.hearing,
        size: (widget.side * 0.3).roundToDouble(),
        color: _accent,
      );
    }
    final zh = widget.lang == 'zh';
    final words = [pair.$1, pair.$2];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: widget.side,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (c.kind == 'probe') ...[
              Icon(
                Icons.volume_up,
                key: const ValueKey('ph-lesson-probe'),
                size: 30,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
            ],
            for (var i = 0; i < 2; i += 1) ...[
              if (i > 0) const SizedBox(width: 10),
              Flexible(
                child: Container(
                  key: ValueKey('ph-lesson-word-$i'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: c.kind == 'answer' && c.sounding == i
                        ? Border.all(color: _good, width: 3)
                        : Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text.rich(
                        zh
                            ? TextSpan(
                                text: words[i],
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                              )
                            : _marked(
                                words[i],
                                i == 0 ? c.diff?.a : c.diff?.b,
                                TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                                _accent,
                              ),
                        key: ValueKey('ph-lesson-text-$i'),
                      ),
                      if (zh)
                        Text.rich(
                          _marked(
                            widget.pinyin[words[i]] ?? '',
                            i == 0 ? c.diff?.a : c.diff?.b,
                            TextStyle(
                              fontSize: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                            _accent,
                          ),
                          key: ValueKey('ph-lesson-pinyin-$i'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

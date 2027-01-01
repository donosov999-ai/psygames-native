import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/audio_host.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import '../languages/bilingual.dart';
import '../languages/fresh_pool.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/pronunciation.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_round.dart';
import '../languages/learning_setup.dart';
import 'model.dart';
import 'bank.dart';

const _pilot =
    languageLearningPilot &&
    !bool.fromEnvironment('PSYGAMES_LANGUAGE_SKIP_CLOZE');

/// «Cloze: фразы» — экран раздела «Языки» на Flutter. Правила и сверка с живым
/// TS — в `model.dart` и `test/cloze_test.dart`.
enum ClozePhase { config, playing, result }

/// Время вышло: сентинел, не совпадающий ни с одним вариантом — подсвечивается
/// только верный ответ, как в вебе.
const String clozeTimeoutPick = '⏰';

class ClozeScreen extends StatefulWidget {
  const ClozeScreen({
    super.key,
    required this.state,
    this.clock,
    this.random,
    this.vocabOverride,
    this.phrasesOverride,
    this.voice,
  });
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final List<Map<String, String>>? vocabOverride;
  final Map<String, List<ClozePhrase>>? phrasesOverride;
  final VoiceLayer? voice;

  @override
  State<ClozeScreen> createState() => _ClozeScreenState();
}

class _ClozeScreenState extends State<ClozeScreen> {
  late LevelLadder _ladder;
  bool _starting = false;
  String? _learningRun;
  bool _recall = false;
  final _typed = TextEditingController();
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  List<Map<String, String>>? _vocab;
  Map<String, List<ClozePhrase>> _phrases = const {};
  LangNames _names = LangNames.empty;
  late final double Function() _rng = widget.random ?? Random().nextDouble;
  late final _feedback = AnswerFeedback(
    widget.state,
    adapter: spokenAnswerFeedback,
  );

  ClozePhase _phase = ClozePhase.config;
  String _targetLang = 'en';
  bool _bilingual = false;
  String _wantedSecond = 'es';

  List<ClozeRound> _rounds = const [];
  int _idx = 0;
  String? _picked;
  int _correct = 0;
  int _errors = 0;
  int _rtSum = 0;
  int _shownAtMs = 0;
  int _startMs = 0;
  int _timeLimitMs = 0;
  int _levelPlayed = 1;
  int _secondsLeft = 0;
  bool _passed = false;
  bool _countedWin = false;
  Timer? _deadline;
  Timer? _tick;
  int _run = 0;
  int? _reviewOpenedAtMs;
  int _reviewMs = 0;
  bool _finishing = false;
  WordPronunciations _ipa = const {};
  VoiceLayer? _voice;
  Future<void>? _voiceStop;
  int _voiceTicket = 0;
  bool _listening = false;
  String? _voiceMessage;

  int get _now =>
      (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();
  String get _baseLang =>
      _pilot ? learningAnchor(widget.state) : widget.state.language;
  String get _second {
    final second = secondNotFirst(_baseLang, _targetLang, _wantedSecond);
    if (!_pilot || _langs.contains(second)) return second;
    return _langs.where((lang) => lang != _targetLang).firstOrNull ?? second;
  }

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: 'cloze',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _clearTimers();
    _stopVoice();
    unawaited(_feedback.dispose());
    _typed.dispose();
    super.dispose();
  }

  void _clearTimers() {
    _deadline?.cancel();
    _tick?.cancel();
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
    final phrases =
        widget.phrasesOverride ?? await loadClozeBank(includeLearning: _pilot);
    final names = await LangNames.load();
    final ipa = await loadWordPronunciations();
    if (!mounted) return;
    setState(() {
      _vocab = vocab;
      _phrases = phrases;
      _names = names;
      _ipa = ipa;
      _targetLang = GamePreset.str(
        'targetLang',
        _baseLang == 'en' ? 'es' : 'en',
      );
      if (_pilot && !_langs.contains(_targetLang) && _langs.isNotEmpty) {
        _targetLang = _langs.first;
      }
      _bilingual = GamePreset.str(bilingualKey) == '1';
      _wantedSecond = GamePreset.str('lang2', pairFor(_baseLang)[1]);
    });
    if (mounted && GamePreset.autostart) await _start();
  }

  /// Языки, на которых у cloze вообще есть фразы (корпус есть не у всех двенадцати).
  List<String> get _langs => [
    for (final l in _phrases.keys)
      if (l != _baseLang) l,
  ];

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      await _startRound();
    } finally {
      _starting = false;
    }
  }

  Future<void> _startRound() async {
    _run += 1;
    _feedback.clear();
    final p = clozeLevelParams(_ladder.level);
    // Шаг зарядки играет своим числом раундов и БЕЗ лимита времени — как веб.
    final rounds = GamePreset.isPreset
        ? GamePreset.num('rounds', 10)
        : p.rounds;
    final pair = [_targetLang, _second];
    final byLang = <String, List<ClozePhrase>>{};
    final langs = _bilingual ? pair : [_targetLang];
    _learningRun = _pilot ? learningWorkoutId(_bilingual) : null;
    if (GamePreset.autostart) _recall = false;
    final vocabulary = _vocab ?? const <Map<String, String>>[];
    if (_pilot &&
        !await prepareLearning(
          context: context,
          store: _learning,
          languages: langs,
          anchor: _baseLang,
          vocabulary: vocabulary,
          names: _names,
          auto: GamePreset.autostart,
        )) {
      return;
    }
    if (!mounted) return;
    for (final (index, l) in langs.indexed) {
      final seen = readSeen(widget.state, clozeSeenPool(l));
      final order = clozeOrderPhrases(
        _phrases[l] ?? const [],
        seen,
        rounds,
        _rng,
      );
      if (_pilot) {
        final firstByWord = <String, ClozePhrase>{};
        for (final phrase in order.ordered) {
          firstByWord.putIfAbsent('v:${phrase.answerEn}', () => phrase);
        }
        final round = learningRound(
          store: _learning,
          game: 'cloze',
          lang: l,
          catalog: vocabulary,
          eligible: {
            for (final word in vocabulary)
              if ((word[l] ?? '').isNotEmpty &&
                  firstByWord.containsKey(vocabularyId(word)))
                vocabularyId(word)!,
          },
          count: rounds,
          newLimit: _learning.newWordLimit(langs.length, index, _learningRun),
          rng: _rng,
        );
        byLang[l] = [
          for (final id in round.ids)
            if (round.filler.contains(id))
              ClozePhrase(
                firstByWord[id]!.text,
                firstByWord[id]!.answerEn,
                study: false,
              )
            else
              firstByWord[id]!,
        ];
      } else {
        await writeSeen(widget.state, clozeSeenPool(l), order.seen);
        byLang[l] = order.ordered;
      }
    }
    final built = buildClozeRounds(
      byLang: byLang,
      rounds: rounds,
      bilingual: _bilingual,
      pair: pair,
      vocab: _vocab ?? const [],
      rng: _rng,
    );
    final start = _pilot ? await _nextPlayable(built, 0) : 0;
    if (!mounted) return;
    if (start > 0) built.removeRange(0, start);
    if (built.isEmpty) {
      if (_pilot) showLearningEmpty(context);
      return;
    }
    setState(() {
      _rounds = built;
      _idx = 0;
      _picked = null;
      _reviewOpenedAtMs = null;
      _reviewMs = 0;
      _voiceMessage = null;
      _correct = 0;
      _errors = 0;
      _countedWin = false;
      _rtSum = 0;
      _levelPlayed = _ladder.level;
      _timeLimitMs = GamePreset.isPreset || _recall ? 0 : p.timeLimitMs;
      _startMs = _now;
      _phase = ClozePhase.playing;
    });
    _arm();
  }

  /// Взвести лимит на фразу. 0 — без лимита (шаг зарядки).
  void _arm() {
    _clearTimers();
    _shownAtMs = _now;
    _typed.clear();
    if (_timeLimitMs <= 0) return;
    setState(() => _secondsLeft = (_timeLimitMs / 1000).ceil());
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      final left = ((_shownAtMs + _timeLimitMs - _now) / 1000).ceil();
      setState(() => _secondsLeft = max(0, left));
    });
    _deadline = Timer(Duration(milliseconds: _timeLimitMs), _onTimeout);
  }

  /// Не успел в лимит: ошибка и тот же разбор, что после обычного ответа.
  Future<void> _onTimeout() async {
    if (!mounted || _picked != null) return;
    _tick?.cancel();
    final run = _run, idx = _idx;
    _rtSum += _timeLimitMs;
    setState(() {
      _errors += 1;
      _picked = clozeTimeoutPick;
    });
    await _recordLearning(_rounds[idx], false);
    await _feedback.show(clozeTimeoutPick, _rounds[idx].answer, right: false);
    if (mounted && run == _run && idx == _idx && _picked == clozeTimeoutPick) {
      _afterAnswer();
    }
  }

  Future<void> _pick(String option) async {
    if (_picked != null || _feedback.busy || _phase != ClozePhase.playing) {
      return;
    }
    _deadline?.cancel();
    _tick?.cancel();
    final run = _run, idx = _idx;
    _rtSum += _now - _shownAtMs;
    final ok =
        option.trim().toLowerCase() == _rounds[idx].answer.trim().toLowerCase();
    setState(() {
      _picked = option;
      if (ok) {
        _correct += 1;
      } else {
        _errors += 1;
      }
    });
    await _recordLearning(_rounds[idx], ok);
    await _feedback.show(option, _rounds[idx].answer, right: ok);
    if (mounted && run == _run && idx == _idx && _picked == option) {
      _afterAnswer();
    }
  }

  void _afterAnswer() {
    // Scheduled rounds retain their original pace and never offer narration.
    if (GamePreset.autostart ||
        !wordPronunciationLanguages.contains(_rounds[_idx].lang)) {
      _next();
      return;
    }
    setState(() => _reviewOpenedAtMs = _now);
  }

  Future<void> _listen(ClozeRound round) async {
    if (_reviewOpenedAtMs == null || _listening || _finishing) return;
    final ticket = ++_voiceTicket;
    final route = ModalRoute.of(context);
    bool isRelevant() => mounted && ticket == _voiceTicket;
    bool canSpeak() => isRelevant() && (route?.isCurrent ?? true);
    setState(() {
      _listening = true;
      _voiceMessage = null;
    });
    try {
      final voice = _voice ??=
          widget.voice ?? await AudioHost.voice(widget.state);
      await _voiceStop;
      if (!canSpeak()) return;
      final played = await voice.speak(
        round.completedText,
        round.lang,
        stillCurrent: canSpeak,
        requireSystemVoice: true,
      );
      if (!played && canSpeak()) {
        _voiceMessage = L.t(
          voice.soundOn() ? 'srsPronunciationUnavailable' : 'voiceSoundOff',
        );
      }
    } catch (_) {
      if (canSpeak()) _voiceMessage = L.t('srsPronunciationUnavailable');
    } finally {
      if (isRelevant()) setState(() => _listening = false);
    }
  }

  void _stopVoice() {
    _voiceTicket++;
    final voice = _voice;
    if (_listening && voice != null) {
      _voiceStop = _cancelVoice(voice, _voiceStop);
    }
    _listening = false;
  }

  Future<void> _cancelVoice(VoiceLayer voice, Future<void>? previous) async {
    try {
      await previous;
      await voice.cancel();
    } catch (_) {
      // Optional narration must not interrupt navigation.
    }
  }

  void _continueAfterReview() {
    final opened = _reviewOpenedAtMs;
    if (opened == null || _finishing) return;
    _reviewMs += max(0, _now - opened);
    _stopVoice();
    _next();
  }

  Future<void> _recordLearning(ClozeRound round, bool correct) async {
    if (!_pilot || round.wordId == null) return;
    await _learning.answer(
      (lang: round.lang, id: round.wordId!),
      _recall ? WordEvidence.recall : WordEvidence.recognition,
      correct,
    );
  }

  Future<int> _nextPlayable(List<ClozeRound> rounds, int start) async {
    var index = start;
    while (mounted && index < rounds.length) {
      final round = rounds[index];
      final id = round.wordId;
      if (id == null ||
          await _learning.show((
            lang: round.lang,
            id: id,
          ), runId: _learningRun)) {
        return index;
      }
      index++;
    }
    return index;
  }

  Future<void> _next() async {
    if (!mounted) return;
    final rounds = _rounds;
    final next = _idx + 1;
    final playable = _pilot ? await _nextPlayable(rounds, next) : next;
    if (!mounted || !identical(rounds, _rounds)) return;
    if (playable > next) rounds.removeRange(next, playable);
    if (next >= rounds.length) {
      await _finish();
      return;
    }
    setState(() {
      _idx = next;
      _picked = null;
      _reviewOpenedAtMs = null;
      _voiceMessage = null;
    });
    _arm();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    _clearTimers();
    final total = _rounds.length;
    final accuracy = total > 0 ? _correct / total : 0.0;
    final passed = total > 0 && accuracy >= clozePassAccuracy;
    final details = <String, Object?>{
      'level': _levelPlayed,
      'target_lang': _bilingual ? '$_targetLang+$_second' : _targetLang,
      'rounds': total,
      'accuracy': accuracy,
      'mean_rt_ms': total > 0 ? (_rtSum / total).round() : 0,
      'time_limit_ms': _timeLimitMs,
    };
    final score = _correct, errors = _errors;
    final secs = (max(0, _now - _startMs - _reviewMs) / 1000).round();
    final mode = GamePreset.isPreset ? 'preset' : 'lvl$_levelPlayed';
    final diff = '$_targetLang · $total';
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        // Раунд из пары фраз — повторение, а не уровень.
        advance: !_pilot || total >= minLearningLevelRounds,
        score: score,
        timeSeconds: secs,
        errors: errors,
        mode: mode,
        difficulty: diff,
        details: details,
      );
    } else {
      await _ladder.fail(
        score: score,
        timeSeconds: secs,
        errors: errors,
        mode: mode,
        difficulty: diff,
        details: details,
      );
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = ClozePhase.result;
        _finishing = false;
        _reviewOpenedAtMs = null;
      });
    }
  }

  /// Разбор до партии: первая фраза корпуса этого языка и её ответ из словаря.
  List<DemoTrial> _demoTrials() {
    final ph = (_phrases[_targetLang] ?? const <ClozePhrase>[]);
    for (final f in ph) {
      for (final w in _vocab ?? const <Map<String, String>>[]) {
        if (w['en'] == f.answerEn && (w[_targetLang] ?? '').isNotEmpty) {
          // ⚠️ Стимул — ЦЕЛАЯ ФРАЗА, а не слово: текстом карточки она шла бы
          // шрифтом до 44 и вылезала снизу (замер пробой: на 121 px). Виджетом
          // `art` карточка ужимает её целиком, сохраняя перенос строк.
          return [
            DemoTrial(
              text: f.text,
              art: SizedBox(
                width: 300,
                child: Text(
                  f.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              sub: L.t('clozeHint'),
              answer: w[_targetLang],
              rule: L.t('clozeIntroDesc'),
            ),
          ];
        }
      }
    }
    return [DemoTrial(text: '', rule: L.t('clozeIntroDesc'))];
  }

  @override
  Widget build(BuildContext context) {
    if (_vocab == null) {
      return GameShell(
        title: L.t('cloze'),
        field: (c, h) => const Center(child: CircularProgressIndicator()),
      );
    }
    final r = _phase == ClozePhase.playing ? _rounds[_idx] : null;
    final reviewing = r != null && _reviewOpenedAtMs != null;
    final home = showPersonalGameHome(_phase == ClozePhase.config);
    return GameShell(
      title: L.t('cloze'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(key: const Key('cloze-start'), onTap: _start)
          : null,
      onBack: () {
        _stopVoice();
        Navigator.of(context).maybePop();
      },
      onLesson: () =>
          openDemoLesson(context, title: L.t('cloze'), trials: _demoTrials()),
      hud: r == null
          ? const []
          : [
              if (_bilingual)
                HudItem(
                  label: L.t('bilingualMode'),
                  value: pairPill(r.lang, [_targetLang, _second]),
                  icon: Icons.translate,
                ),
              HudItem(
                label: L.t('round'),
                value: '${_idx + 1}/${_rounds.length}',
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
              if (_timeLimitMs > 0 && !reviewing)
                HudItem(
                  label: L.t('timeLeftLabel'),
                  value: '$_secondsLeft ${L.t('secShort')}',
                  icon: Icons.timer_outlined,
                ),
            ],
      field: (context, h) => switch (_phase) {
        ClozePhase.config => _config(context, h, shellOwnsStart: home),
        ClozePhase.playing =>
          reviewing ? _review(context, h, r) : _phrase(context, h, r!),
        ClozePhase.result => _result(context, h),
      },
      toolbar: r == null
          ? null
          : reviewing
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton(
                key: const Key('cloze-next'),
                onPressed: _finishing ? null : _continueAfterReview,
                child: Text(L.t('nextLabel')),
              ),
            )
          : _options(context, r),
    );
  }

  Widget? _setupField() {
    final phrases = (_phrases[_targetLang] ?? const <ClozePhrase>[])
        .where((phrase) => phrase.text.contains('___'))
        .toList();
    if (phrases.isEmpty) return null;
    final rng = Random(19781 + _ladder.level);
    final example = phrases[rng.nextInt(phrases.length)];
    return Padding(
      padding: const EdgeInsets.all(14),
      child: FittedBox(
        key: const Key('cloze-setup-field'),
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 260,
          child: _phraseText(
            example.text, _targetLang, key: const Key('cloze-setup-text'),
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
    final p = clozeLevelParams(_ladder.level);
    final langs = _langs;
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
                  slug: 'cloze',
                  icon: Icons.edit_note_outlined,
                  art: 'assets/game_icons/cloze.webp',
                  ladder: _ladder,
                  preview: _setupField(),
                  onPick: (level) =>
                      setState(() => _ladder.selectForSetup(level)),
                ),
              Text(L.t('cloze'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                L.t('clozeDesc'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                '${L.t('level')} ${_ladder.level}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                L
                    .t('clozeLvlParams')
                    .replaceAll('{n}', '${p.rounds}')
                    .replaceAll(
                      '{w}',
                      (p.timeLimitMs / 1000).toStringAsFixed(
                        p.timeLimitMs % 1000 == 0 ? 0 : 1,
                      ),
                    ),
                key: const Key('cloze-level-params'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Text(L.t('language')),
              const SizedBox(height: 6),
              LangDropdown(
                key: const Key('cloze-lang'),
                keyPrefix: 'cloze-lang',
                langs: langs,
                value: _targetLang,
                label: _names.name,
                onChanged: (v) => setState(() => _targetLang = v),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('cloze-bilingual'),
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
                  key: const Key('cloze-lang2'),
                  keyPrefix: 'cloze-lang2',
                  langs: seconds,
                  value: _second,
                  label: _names.name,
                  onChanged: (v) => setState(() => _wantedSecond = v),
                ),
              const SizedBox(height: 24),
              if (_pilot)
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    key: const Key('cloze-recall'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.t('pgStudyTypeTheAnswer')),
                    value: _recall,
                    onChanged: (value) => setState(() => _recall = value),
                  ),
                ),
              if (!shellOwnsStart)
                FilledButton(
                  key: const Key('cloze-start'),
                  onPressed: _start,
                  child: Text(L.t('start')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _phraseText(String text, String lang, {required Key key}) => Text(
    text,
    key: key,
    textAlign: TextAlign.center,
    textDirection: lang == 'ar' ? TextDirection.rtl : null,
    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
  );

  Widget _phrase(BuildContext context, double h, ClozeRound r) => SizedBox(
    height: h,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _phraseText(
              r.text,
              r.lang,
              key: const Key('cloze-text'),
            ),
            const SizedBox(height: 12),
            Text(
              _recall ? L.t('pgStudyTypeTheMissingWord') : L.t('clozeHint'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _review(BuildContext context, double h, ClozeRound round) {
    final theme = Theme.of(context);
    final ipa = wordIpaFor(_ipa, round.lang, round.answer);
    return SizedBox(
      height: h,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                round.completedText,
                key: const Key('cloze-completed-phrase'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Text(
                round.answer,
                key: const Key('cloze-reviewed-word'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (ipa != null)
                Text(
                  ipa,
                  key: const Key('cloze-ipa'),
                  style: theme.textTheme.bodyLarge,
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('cloze-listen-phrase'),
                onPressed: _listening || _finishing
                    ? null
                    : () => _listen(round),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(
                  L.t('clozeListenPhrase'),
                  textAlign: TextAlign.center,
                ),
              ),
              if (_voiceMessage case final message?)
                Semantics(
                  liveRegion: true,
                  child: Text(message, textAlign: TextAlign.center),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  /// 🔴 Денис 12.11: «Дальше» после уровня — сразу следующая партия, не настройки.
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
      settings: () => setState(() => _phase = ClozePhase.config),
    ),
  );

  Widget _options(BuildContext context, ClozeRound r) {
    if (_recall) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: _picked != null
            ? Text(r.answer, textAlign: TextAlign.center)
            : Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('cloze-recall-input'),
                      controller: _typed,
                      textDirection: r.lang == 'ar' ? TextDirection.rtl : null,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (value) {
                        if (value.trim().isNotEmpty) _pick(value);
                      },
                      decoration: InputDecoration(
                        labelText: L.t('pgStudyYourAnswer'),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (_typed.text.trim().isNotEmpty) _pick(_typed.text);
                    },
                    child: Text(L.t('pgStudyCheck')),
                  ),
                ],
              ),
      );
    }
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
                child: AnswerMark(
                  feedback: _feedback,
                  value: o,
                  child: FilledButton(
                    key: Key('cloze-option-$o'),
                    onPressed: _picked == null ? () => _pick(o) : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(o, maxLines: 2),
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

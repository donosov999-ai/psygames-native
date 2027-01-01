import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import '../languages/trail/guest_checkpoint.dart';
import 'learning_fluency.dart';
import 'model.dart';

/// «Беглость речи» (COWAT) — экран раздела «Языки» на Flutter. Правила и сверка
/// с живым TS — в `model.dart` и `test/phonemic_fluency_test.dart`.
///
/// Провала нет по устройству: сколько слов назвал, столько назвал. Лестница здесь —
/// СЧЁТЧИК ПРОХОЖДЕНИЙ: буква берётся из нормативного набора, иначе прошлые
/// результаты человека перестали бы сравниваться.
enum PhonemicPhase { config, playing, result }

const Color _accent = Color(0xFF16A085);
const Color _ok = Color(0xFF22C55E);
const Color _no = Color(0xFFF43F5E);

class PhonemicFluencyScreen extends StatefulWidget {
  const PhonemicFluencyScreen({super.key, required this.state, this.clock, this.random, this.dataOverride});
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final PhonemicData? dataOverride;

  @override
  State<PhonemicFluencyScreen> createState() => _PhonemicFluencyScreenState();
}

class _PhonemicFluencyScreenState extends State<PhonemicFluencyScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _runs;
  late LevelLadder _practiceRuns;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  LearningFluency? _fluency;
  FluencyPractice? _practice;
  late bool _study = languageLearningPilot &&
      widget.dataOverride == null &&
      GamePreset.str('pfMode') != 'letter';
  bool _settingMode = false;
  bool _starting = false;
  bool _settled = false;
  late final _trail = languageGameCheckpoint(widget.state);
  final _languageDrafts = <bool, String>{};
  String? _runId;
  final _formWrites = <Future<void>>[];

  LevelLadder get _activeRuns => _study ? _practiceRuns : _runs;
  List<String> get _availableLanguages =>
      _study ? _names.languages.keys.toList() : _data!.wordLangs;
  String get _studyLangKey =>
      SharedState.gamePreferenceKey('phonemic_fluency_study_lang');
  PhonemicData? _data;
  LangNames _names = LangNames.empty;
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  PhonemicPhase _phase = PhonemicPhase.config;
  String _wordLang = 'en';
  int _duration = 60;
  bool _autoPick = true;
  String _letter = '';
  final List<PhonemicSaid> _said = [];
  final _input = TextEditingController();
  int _startMs = 0;
  int _remaining = 60;
  int _runPlayed = 1;
  GameTimer? _tick;

  int get _now => (widget.clock ?? gameNow)();

  /// Общий ключ выбора языка слов; смена профиля его не сбрасывает.
  String get _wordLangKey => SharedState.gamePreferenceKey('phonemic_fluency_wordlang');

  List<String> get _pool => _data?.poolFor(_wordLang) ?? const [];

  @override
  void initState() {
    super.initState();
    _input.addListener(_saveTrail);
    _runs = LevelLadder(gameId: 'phonemic_fluency', store: SharedLevelStore(widget.state));
    _practiceRuns = LevelLadder(
      gameId: 'phonemic_fluency_vocabulary',
      sessionType: 'phonemic_fluency',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _saveTrail();
    _tick?.cancel();
    _input.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _activeRuns.load();
    final data =
        widget.dataOverride ??
        PhonemicData.fromJson(
          await loadJsonAsset('assets/vocab/phonemic-fluency.json') as Map,
        );
    final names = await LangNames.load();
    if (languageLearningPilot && widget.dataOverride == null && _trail == null) {
      _fluency = await LearningFluency.load(await loadLearningVocabulary());
      await _learning.loadCourse();
    }
    if (!mounted) return;
    setState(() {
      _data = data;
      _names = names;
      _wordLang = _startingLanguage();
      final d = GamePreset.num('duration', 60);
      _duration = phonemicDurations.contains(d) ? d : phonemicDurations.first;
    });
    if (mounted && GamePreset.autostart) await _start();
  }

  String _startingLanguage() {
    final saved = widget.state.get(_study ? _studyLangKey : _wordLangKey);
    final target = GamePreset.str('targetLang', '');
    final languages = _availableLanguages;
    if (languages.contains(target)) return target;
    final draft = _languageDrafts[_study];
    if (languages.contains(draft)) return draft!;
    if (languages.contains(saved)) return saved!;
    return phonemicDefaultWordLang(widget.state.language, languages);
  }

  Future<void> _chooseMode(bool study) async {
    if (_starting || _settingMode || _study == study) return;
    setState(() {
      _settingMode = true;
      _study = study;
      _wordLang = _startingLanguage();
      _letter = '';
    });
    try {
      await _activeRuns.load();
    } finally {
      if (mounted) setState(() => _settingMode = false);
    }
  }

  void _pickWordLang(String lang) {
    if (_settingMode || _starting) return;
    setState(() {
      _wordLang = lang;
      _languageDrafts[_study] = lang;
      if (!_pool.contains(_letter)) _letter = '';
    });
  }

  Future<void> _saveLanguageDraft() async {
    if (GamePreset.autostart || _languageDrafts[_study] != _wordLang) return;
    await widget.state.set(_study ? _studyLangKey : _wordLangKey, _wordLang);
    _languageDrafts.remove(_study);
  }

  Future<void> _start() async {
    if (_starting || _settingMode) return;
    _starting = true;
    try {
      if (_study) {
        final fluency = _fluency!;
        final ready = await prepareLearning(
          context: context,
          store: _learning,
          languages: [_wordLang],
          anchor: learningAnchor(widget.state),
          vocabulary: fluency.vocabulary,
          names: _names,
          auto: GamePreset.autostart,
        );
        if (!ready || !mounted) return;
        _runId = learningWorkoutId(GamePreset.flag('bilingual'));
        final practice = fluency.prepare(
          _wordLang,
          _learning,
          runId: _runId,
          random: _rng,
        );
        await _saveLanguageDraft();
        if (!mounted) return;
        _beginRound(topic: practice);
      } else {
        final pool = _pool;
        if (pool.isEmpty) return;
        final random = _trail == null ? _rng : Random(_trail.seed).nextDouble;
        final letter = _autoPick
            ? pool[(random() * pool.length).floor()]
            : (_letter.isNotEmpty ? _letter : pool.first);
        await _saveLanguageDraft();
        if (!mounted) return;
        _beginRound(letter: letter);
      }
    } finally {
      _starting = false;
    }
  }

  void _beginRound({String letter = '', FluencyPractice? topic}) {
    _tick?.cancel();
    _input.clear();
    final prior = _trail?.read();
    final saved = prior?['letter'] == letter &&
        prior?['language'] == _wordLang && prior?['duration'] == _duration ? prior : null;
    final elapsed = saved?['elapsed'];
    final start = _now - (elapsed is int ? elapsed.clamp(0, _duration * 1000) : 0);
    setState(() {
      _letter = letter;
      _practice = topic;
      _formWrites.clear();
      _said.clear();
      if (saved?['words'] case final List rows) {
        final script = _data!.scripts[phonemicScriptFor(_wordLang)]!;
        for (final row in rows) {
          if (row case [final String word, final int ts]) {
            final verdict = phonemicJudge(word, letter, script, _said);
            _said.add(PhonemicSaid(word, start + ts, verdict.valid, verdict.reason));
          }
        }
      }
      if (saved?['draft'] case final String text) _input.text = text;
      _remaining = max(0, _duration - ((_now - start) / 1000).floor());
      _settled = false;
      _runPlayed = _activeRuns.level;
      _startMs = start;
      _phase = PhonemicPhase.playing;
    });
    if (saved?['lesson'] == true) LessonUsed.mark();
    _saveTrail();
    _tick = gameInterval(const Duration(milliseconds: 200), () {
      if (!mounted) {
        _tick?.cancel();
        return;
      }
      final left = _duration - ((_now - start) / 1000).floor();
      setState(() => _remaining = max(0, left));
      if (left <= 0) {
        _tick?.cancel();
        _finish();
      }
    });
  }

  void _saveTrail() {
    final trail = _trail;
    if (trail == null || _phase != PhonemicPhase.playing) return;
    unawaited(trail.save({
      'letter': _letter, 'language': _wordLang, 'duration': _duration,
      'elapsed': max(0, _now - _startMs), 'draft': _input.text,
      'words': [for (final w in _said) [w.word, w.ts - _startMs]],
      'lesson': LessonUsed.inRound,
    }));
  }

  void _submit() {
    final raw = _practice == null
        ? _input.text.trim().toLowerCase()
        : fluencyForm(_input.text);
    _input.clear();
    if (raw.isEmpty || _phase != PhonemicPhase.playing) return;
    final topic = _practice;
    final PhonemicVerdict verdict;
    if (topic == null) {
      final script = _data!.scripts[phonemicScriptFor(_wordLang)]!;
      verdict = phonemicJudge(raw, _letter, script, _said);
    } else if (_said.any((entry) => entry.valid && entry.word == raw)) {
      verdict = const PhonemicVerdict(false, 'repetition');
    } else {
      verdict = topic.accepts(raw)
          ? const PhonemicVerdict(true)
          : const PhonemicVerdict(false, 'outside_topic');
    }
    unawaited(
      _answerFeedback.show(
        'answer',
        verdict.valid ? 'answer' : null,
        right: verdict.valid,
      ),
    );
    setState(
      () => _said.add(PhonemicSaid(raw, _now, verdict.valid, verdict.reason)),
    );
    _saveTrail();
    if (topic != null && verdict.valid && !LessonUsed.inRound) {
      final card = topic.unambiguousCard(raw);
      final lang = _wordLang;
      if (card != null &&
          (topic.selected.contains(card) ||
              _learning.read(lang).words.containsKey(card))) {
        _formWrites.add(_record((lang: lang, id: card), _runId));
      }
    }
  }

  Future<void> _record(WordId card, String? runId) async {
    if (await _learning.show(card, runId: runId)) {
      await _learning.answerForm(card, true);
    }
  }

  Future<void> _finish() async {
    final s = phonemicSummary(_said, _startMs, _duration);
    setState(() => _phase = PhonemicPhase.result);
    await _trail?.clear();
    if (!mounted) return;
    // `passed` веб не пишет НАМЕРЕННО: провала нет, подход засчитан завершением.
    final practice = _practice;
    final submission = _activeRuns.win(
      score: s.validWords.length * 10,
      timeSeconds: _duration,
      errors: practice == null
          ? s.repetitions + s.wrongLetter + s.tooShort
          : _said.where((entry) => !entry.valid).length,
      mode: practice == null ? '${_duration}s' : 'vocabulary-${_duration}s',
      // Машинное значение: от языка интерфейса не зависит.
      difficulty: practice == null
          ? 'letter-$_letter'
          : 'topic-${practice.topic}',
      details: {
        'level': _runPlayed,
        'word_count': s.validWords.length,
        'repetitions': s.repetitions,
        'wrong_letter': s.wrongLetter,
        'too_short': s.tooShort,
        'mean_inter_word_sec': double.parse(s.meanInter.toStringAsFixed(2)),
        'first_half_count': s.firstHalf,
        'second_half_count': s.secondHalf,
        if (practice == null) 'letter': _letter,
        if (practice != null) 'topic': practice.topic,
        if (practice != null)
          'outside_topic': _said
              .where((entry) => entry.reason == 'outside_topic')
              .length,
        if (practice != null) 'target_lang': _wordLang,
        'words_list': [for (final w in s.validWords) w.word],
      },
    );
    await Future.wait([submission, ..._formWrites]);
    if (mounted) setState(() => _settled = true);
  }

  String _topicName(String topic) => switch (topic) {
    'animals' => L.t('catVocab_animals'),
    'food' => L.t('catVocab_food'),
    'nature' => L.t('catVocab_nature'),
    'home' => L.t('catVocab_home'),
    'places' => L.t('catVocab_places'),
    _ => L.t('pgStudyTechnology'),
  };

  String get _practiceHint => L.t('pgStudyRecallPsygamesDictionaryWordsOn');

  /// Разбор до партии: буква задания и слово, которое засчитается.
  List<DemoTrial> _demoTrials() {
    if (_study) {
      return [
        DemoTrial(
          text: _topicName('animals'),
          sub: _practiceHint,
          rule: _practiceHint,
        ),
      ];
    }
    final pool = _pool;
    final letter = pool.isEmpty ? '' : pool.first;
    return [
      DemoTrial(
        text: letter,
        sub: L.t('phonemicHint').replaceAll('{L}', letter),
        rule: L.t('phonemicIntroDesc'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return GameShell(title: L.t('phonemic'), field: (c, h) => const Center(child: CircularProgressIndicator()));
    }
    final valid = _said.where((w) => w.valid).length;
    final home = showPersonalGameHome(_phase == PhonemicPhase.config);
    // Правило игры говорит про букву; по теме — своё.
    return GameRuleText(text: _study ? _practiceHint : null, child: GameShell(
      title: L.t('phonemic'),
      levelMap: false,
      allowPause: !home,
      startAction: home
          ? GameStartAction(key: const Key('pf-start'), onTap: _settingMode ? null : _start)
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: () => openDemoLesson(context, title: L.t('phonemic'), trials: _demoTrials()),
      hud: _phase == PhonemicPhase.playing
          ? [
              HudItem(label: L.t('timeLeftLabel'), value: '$_remaining${L.t('secShort')}', icon: Icons.timer_outlined),
              HudItem(label: L.t('hud_words'), value: '$valid', icon: Icons.text_fields),
            ]
          : const [],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          PhonemicPhase.config => _config(context, h, shellOwnsStart: home),
          PhonemicPhase.playing => _playing(context, h),
          PhonemicPhase.result => _result(context, h, valid),
        },
      ),
      toolbar: _phase == PhonemicPhase.playing ? _answer() : null,
    ));
  }

  Widget _choice(Key key, String label, bool selected, VoidCallback onTap) => ChoiceChip(
        key: key,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      );

  Widget _config(BuildContext context, double h, {required bool shellOwnsStart}) {
    final theme = Theme.of(context);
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
            GameSetupLead(
              slug: 'phonemic-fluency',
              icon: Icons.record_voice_over_outlined,
              preview: _promptExample(),
              previewHeight: 188,
            ),
          Text(L.t('phonemic'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          if (!_study)
            Text(L.t('phonemicDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (_fluency != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _choice(
                  const Key('pf-vocabulary-mode'),
                  L.t('pgStudyByTopic'),
                  _study,
                  () => _chooseMode(true),
                ),
                _choice(
                  const Key('pf-letter-mode'),
                  L.t('pgStudyByLetter'),
                  !_study,
                  () => _chooseMode(false),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(L.t('wordLangLabel'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('pf-lang'),
            keyPrefix: 'pf-lang',
            langs: _availableLanguages,
            value: _wordLang,
            label: _study ? _names.name : _names.label,
            onChanged: _pickWordLang,
          ),
          const SizedBox(height: 12),
          Text(L.t('duration'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in const [60, 90, 120])
                _choice(
                  Key('pf-dur-$d'),
                  '${d}s',
                  _duration == d,
                  () => setState(() => _duration = d),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_study)
            Text(_practiceHint, style: theme.textTheme.bodySmall)
          else ...[
            Text(L.t('hud_letter'), style: theme.textTheme.titleSmall),
            CheckboxListTile(
              key: const Key('pf-autopick'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _autoPick,
              title: Text(L.t('phonemicAutoPick')),
              onChanged: (v) => setState(() => _autoPick = v ?? true),
            ),
            if (!_autoPick)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final l in _pool.take(8))
                    _choice(
                      Key('pf-letter-$l'),
                      l,
                      _letter == l,
                      () => setState(() => _letter = l),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Text(L.t('phonemicRules'), style: theme.textTheme.bodySmall),
          ],
          if (!shellOwnsStart) ...[
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('pf-start'),
              onPressed: _start,
              child: Text(L.t('start')),
            ),
          ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _promptExample() {
    final label = _study ? _topicName('animals')
        : (!_autoPick && _letter.isNotEmpty ? _letter : (_pool.firstOrNull ?? ''));
    return CompactGameExample(
      key: Key('pf-setup-field-${_study ? 'topic' : 'letter'}-$_wordLang'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _promptCard(label, byTopic: _study, preview: true),
          const SizedBox(height: 8),
          Text(_promptHint(label, byTopic: _study), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('${L.t('duration')}: $_duration ${L.t('secShort')}'),
        ],
      ),
    );
  }

  String _promptHint(String label, {required bool byTopic}) =>
      (byTopic ? L.t('phonemicTopicHint') : L.t('phonemicHint'))
          .replaceAll('{L}', label);

  Widget _promptCard(String label, {required bool byTopic, bool preview = false}) => Container(
    width: byTopic ? 240 : 96,
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      border: Border.all(color: _accent, width: 3),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          byTopic ? L.t('pgStudyTopic') : L.t('hud_letter'),
          style: const TextStyle(fontSize: 12),
        ),
        Text(
          label,
          key: Key('${preview ? 'pf-setup' : 'pf'}-${byTopic ? 'topic' : 'letter'}'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: byTopic ? 23 : 40, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );

  Widget _playing(BuildContext context, double h) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final topic = _practice;
    final label = topic == null ? _letter : _topicName(topic.topic);
    return SizedBox(
      height: h,
      child: CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _promptCard(label, byTopic: topic != null),
          const SizedBox(height: 8),
          Text(
            _promptHint(label, byTopic: topic != null),
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 8),
          if (_said.isNotEmpty) ...[
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in _said.reversed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (w.valid ? _ok : _no).withValues(alpha: 0.13),
                      border: Border.all(color: w.valid ? _ok : _no),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${w.word}${_mark(w)}',
                      style: TextStyle(
                        color: w.valid ? _ok : _no,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Знак причины отказа — те же, что в вебе: повтор ↻, чужая буква ✗, коротко ‹.
  String _mark(PhonemicSaid w) => w.valid
      ? ''
      : switch (w.reason) {
          'repetition' => ' ↻',
          'wrong_letter' => ' ✗',
          'too_short' => ' ‹',
          _ => '',
        };

  Widget _answer() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('pf-input'),
            controller: _input,
            textDirection: _wordLang == 'ar' ? TextDirection.rtl : null,
            autocorrect: false,
            textCapitalization: TextCapitalization.none,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              isDense: true,
              hintText: _practice == null
                  ? L
                        .t('phonemicPlaceholder')
                        .replaceAll('{L}', _letter.toLowerCase())
                  : L.t('pgStudyTypeAWord'),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('pf-add'),
            style: FilledButton.styleFrom(backgroundColor: _accent),
            onPressed: _submit,
            child: Text('+ ${L.t('phonemicAdd')}'),
          ),
        ),
      ],
    ),
  );

  /// Completed attempts have a durable counter, but it does not unlock
  /// difficulty. Show the measured words without promising a new level.
  Widget _result(BuildContext context, double h, int valid) => SizedBox(
        height: h,
        child: _trail != null
            ? LevelResult.rankedRound(
                passed: true, playedLevel: _runPlayed,
                ladder: _activeRuns, settled: _settled, countedWin: false,
                score: '${L.t('hud_words')}: $valid',
                next: _start,
              )
            : LevelResult.adapt(ReportOutcomeAdapter(
          title: L.t('done'),
          score: '${L.t('hud_words')}: $valid',
          action: _settled && !GamePreset.isWarmup && !GamePreset.isTransit ? GameResultAction(
            key: const Key('level-result-next'),
            label: L.t('retry'),
            icon: Icons.replay,
            onTap: _start,
          ) : null,
          moreActions: [
            if (_settled && !GamePreset.isWarmup && !GamePreset.isTransit)
              GameResultAction(
                key: const Key('level-result-settings'),
                label: L.t('settings'),
                icon: Icons.tune_rounded,
                onTap: () => setState(() => _phase = PhonemicPhase.config),
              ),
          ],
        )),
      );
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../languages/bilingual.dart';
import '../languages/json_asset.dart';
import '../languages/lang_names.dart';
import '../languages/lang_picker.dart';
import '../languages/learning_course.dart';
import '../languages/learning_profile.dart';
import '../languages/learning_setup.dart';
import 'learning_trials.dart';
import 'model.dart';

/// «Слово или нет?» (лексическое решение) — экран раздела «Языки» на Flutter.
/// Правила и сверка с живым TS — в `model.dart` и `test/lexical_decision_test.dart`.
enum LdPhase { config, playing, result }

const Color _accent = Color(0xFF0EA5E9);
const Color _good = Color(0xFF34D399);
const Color _bad = Color(0xFFF43F5E);

class LexicalDecisionScreen extends StatefulWidget {
  const LexicalDecisionScreen({super.key, required this.state, this.clock, this.random, this.vocabOverride});
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final List<Map<String, String>>? vocabOverride;

  @override
  State<LexicalDecisionScreen> createState() => _LexicalDecisionScreenState();
}

class _LexicalDecisionScreenState extends State<LexicalDecisionScreen> {
  late LevelLadder _ladder;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  bool _starting = false;
  String? _learningRun;
  late final _feedback = AnswerFeedback(widget.state);

  /// «По норме?» — своя лестница (ключ `lexical_decision_norm`, как у веба), партия — тем же
  /// типом `lexical_decision` с режимом `norm<N>`.
  late LevelLadder _normLadder;
  Map<String, List<NsForm>> _ns = const {};
  bool _normWanted = false;

  /// Режим идущей партии: выбор на экране настройки во время партии не меняется.
  bool _normPlay = false;
  List<Map<String, String>>? _vocab;
  LangNames _names = LangNames.empty;
  LdLetters _letters = LdLetters.empty;
  Set<String> _ldLangs = const {};
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  LdPhase _phase = LdPhase.config;
  String _targetLang = 'en';
  bool _bilingual = false;
  String _wantedSecond = 'es';

  List<LdTrial> _trials = const [];
  int _idx = 0;

  /// Выбор на текущей пробе: `true` — «слово», `false` — «не слово». По дедлайну
  /// ставится НЕВЕРНЫЙ ответ, чтобы карточка подсветилась красным, как в вебе.
  bool? _picked;
  int _correct = 0;
  int _errors = 0;
  int _hits = 0, _falseAlarms = 0, _misses = 0, _rejections = 0, _timeouts = 0;
  int _rtSum = 0, _rtCount = 0;
  int _shownAtMs = 0;
  int _startMs = 0;
  int _windowMs = 0;
  int _levelPlayed = 1;
  bool _passed = false;
  bool _countedWin = false;
  Timer? _deadline;
  Timer? _advance;

  int get _now => (widget.clock ?? () => DateTime.now().millisecondsSinceEpoch)();
  String get _baseLang => widget.state.language;

  /// 🔴 Родной язык — тоже язык задания (решение Дениса 01.10.2026, d0ad03d9): раньше он
  /// отсекался, и англоязычный игрок никогда не получал английский. Откат — только для языка
  /// без словаря, как `tgt` веба.
  String get _target =>
      _ldLangs.isEmpty || _ldLangs.contains(_targetLang) ? _targetLang : (_baseLang == 'en' ? 'es' : 'en');
  String get _second {
    final second = secondNotFirst(_baseLang, _target, _wantedSecond);
    if (!languageLearningPilot || _ldLangs.contains(second)) return second;
    return _langs.where((lang) => lang != _target).firstOrNull ?? second;
  }

  /// 🔴 «По норме?» (d0ad03d9) — только у языков с данными ненормативных форм и только
  /// одноязычный: норма у каждого языка своя.
  bool get _normAvailable => _ns[_target]?.isNotEmpty ?? false;
  bool get _norm => _normWanted && _normAvailable;
  LevelLadder get _lad => _norm ? _normLadder : _ladder;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'lexical_decision', store: SharedLevelStore(widget.state));
    _normLadder = LevelLadder(
        gameId: 'lexical_decision_norm', store: SharedLevelStore(widget.state), sessionType: 'lexical_decision');
    _boot();
  }

  @override
  void dispose() {
    _clearTimers();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  void _clearTimers() {
    _deadline?.cancel();
    _advance?.cancel();
  }

  Future<void> _boot() async {
    await _ladder.load();
    await _normLadder.load();
    if (languageLearningPilot && widget.vocabOverride == null) {
      await _learning.loadCourse();
    }
    final vocab =
        widget.vocabOverride ??
        (languageLearningPilot
            ? await loadLearningVocabulary()
            : [
                for (final e in await loadJsonAsset(
                  'assets/vocab/translation-vocab.json',
                ) as List<dynamic>)
                  (e as Map).map((k, v) => MapEntry('$k', '$v')),
              ]);
    final names = await LangNames.load();
    final letters = LdLetters.fromJson(
      await loadJsonAsset('assets/vocab/pseudoword-letters.json') as Map,
    );
    final ns = nsFormsFromJson(
      await loadJsonAsset('assets/vocab/nonstandard-forms.json') as Map,
    );
    final langs = <String>{for (final w in vocab) ...w.keys};
    if (!mounted) return;
    setState(() {
      _vocab = vocab;
      _names = names;
      _letters = languageLearningPilot ? learningLdLetters(letters) : letters;
      _ns = ns;
      _normWanted = GamePreset.str('ldMode') == 'norm';
      _ldLangs = languageLearningPilot
          ? {
              for (final l in names.languages.keys)
                if (langs.contains(l)) l,
            }
          : {
              for (final l in langs)
                if (ldProducesPseudowords(vocab, letters, l)) l,
            };
      _targetLang = GamePreset.str(
        'targetLang',
        _baseLang == 'en' ? 'es' : 'en',
      );
      _bilingual = GamePreset.str(bilingualKey) == '1';
      _wantedSecond = GamePreset.str('lang2', pairFor(_baseLang)[1]);
    });
    if (mounted && GamePreset.autostart) await _start();
  }

  /// 🔴 Только языки, на которых псевдослова правда строятся, — в порядке `LANGUAGES`.
  /// Раньше в вебе выбор шёл из всех двенадцати, и на французском игра была пустой.
  List<String> get _langs => [
    for (final l
        in (_names.languages.isEmpty ? _ldLangs : _names.languages.keys))
      if (_ldLangs.contains(l)) l,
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
    _clearTimers();
    _feedback.clear();
    final norm = _norm;
    final ladder = _lad;
    final p = ldLevelParams(ladder.level);
    // Шаг зарядки — прежний темп без дедлайна и своё число проб, как в вебе.
    final count = GamePreset.isPreset ? GamePreset.num('trials', 30) : p.trials;
    final List<LdTrial> trials;
    if (norm) {
      trials = [
        for (final x in ldBuildNormTrials(
          _ns,
          target: _target,
          level: ladder.level,
          count: count,
          rng: _rng,
        ))
          LdTrial(x.text, x.isNorm, _target, ns: x.item),
      ];
    } else if (languageLearningPilot) {
      final languages = _bilingual ? [_target, _second] : [_target];
      final vocabulary = _vocab ?? const <Map<String, String>>[];
      final ready = await prepareLearning(
        context: context,
        store: _learning,
        languages: languages,
        anchor: learningAnchor(widget.state),
        vocabulary: vocabulary,
        names: _names,
        auto: GamePreset.autostart,
      );
      if (!ready ||
          !mounted ||
          languages.first != _target ||
          (_bilingual
              ? languages.length != 2 || languages.last != _second
              : languages.length != 1) ||
          _norm) {
        return;
      }
      _learningRun = learningWorkoutId(_bilingual);
      trials = buildLearningLexicalTrials(
        store: _learning,
        vocabulary: vocabulary,
        letters: _letters,
        languages: languages,
        count: count,
        runId: _learningRun,
        random: _rng,
      );
      final start = await _nextPlayable(trials, 0);
      if (!mounted) return;
      if (start > 0) trials.removeRange(0, start);
      if (trials.isEmpty) showLearningEmpty(context);
    } else {
      trials = buildLexicalTrials(
        vocab: _vocab ?? const [],
        letters: _letters,
        target: _target,
        second: _second,
        bilingual: _bilingual,
        count: count,
        rng: _rng,
      );
    }
    if (trials.isEmpty) return;
    setState(() {
      _trials = trials;
      _idx = 0;
      _picked = null;
      _correct = 0;
      _errors = 0;
      _countedWin = false;
      _hits = _falseAlarms = _misses = _rejections = _timeouts = 0;
      _rtSum = _rtCount = 0;
      _levelPlayed = ladder.level;
      _normPlay = norm;
      _windowMs = GamePreset.isPreset ? 0 : p.windowMs;
      _startMs = _now;
      _phase = LdPhase.playing;
    });
    _present();
  }

  /// Показ пробы: момент показа + дедлайн уровня (0 — без дедлайна).
  void _present() {
    _shownAtMs = _now;
    if (_windowMs > 0) {
      _deadline = Timer(Duration(milliseconds: _windowMs), _onTimeout);
    }
  }

  /// Не успел в окно: ошибка, а на СЛОВЕ ещё и пропуск. Время реакции не пишется.
  void _onTimeout() {
    if (!mounted || _picked != null || _phase != LdPhase.playing) return;
    final t = _trials[_idx];
    setState(() {
      _errors += 1;
      _timeouts += 1;
      if (t.isWord) _misses += 1;
      _picked = !t.isWord;
    });
    _respond(_picked!, t.isWord, ok: false);
  }

  void _answer(bool saysWord) {
    if (_picked != null || _phase != LdPhase.playing || _feedback.busy) return;
    _deadline?.cancel();
    final t = _trials[_idx];
    _rtSum += _now - _shownAtMs;
    _rtCount += 1;
    final ok = saysWord == t.isWord;
    setState(() {
      _picked = saysWord;
      if (ok) {
        _correct += 1;
        if (t.isWord) {
          _hits += 1;
        } else {
          _rejections += 1;
        }
      } else {
        _errors += 1;
        if (t.isWord) {
          _misses += 1;
        } else {
          _falseAlarms += 1;
        }
      }
    });
    _respond(saysWord, t.isWord, ok: ok);
  }

  Future<void> _respond(bool picked, bool correct, {required bool ok}) async {
    final trials = _trials;
    final index = _idx;
    final trial = trials[index];
    final id = trial.wordId;
    await Future.wait([
      _feedback.show(picked, correct, right: ok),
      if (id != null) _learning.answerForm((lang: trial.lang, id: id), ok),
    ]);
    if (!mounted ||
        !identical(trials, _trials) ||
        index != _idx ||
        _picked != picked) {
      return;
    }
    // В режиме нормы оставляем время прочитать правильную форму и правило после общего отклика.
    final extra = _normPlay ? (ok ? 300 : 1800) : 0;
    if (extra == 0) {
      _next();
    } else {
      _advance = Timer(Duration(milliseconds: extra), _next);
    }
  }

  Future<int> _nextPlayable(List<LdTrial> trials, int start) async {
    var next = start;
    while (mounted && next < trials.length) {
      final trial = trials[next];
      final id = trial.wordId;
      if (id == null ||
          await _learning.show((
            lang: trial.lang,
            id: id,
          ), runId: _learningRun)) {
        return next;
      }
      next++;
    }
    return next;
  }

  Future<void> _next() async {
    if (!mounted) return;
    final trials = _trials;
    final next = languageLearningPilot && !_normPlay
        ? await _nextPlayable(trials, _idx + 1)
        : _idx + 1;
    if (!mounted || !identical(trials, _trials)) return;
    if (next > _idx + 1) trials.removeRange(_idx + 1, next);
    if (_idx + 1 >= trials.length) {
      await _finish();
      return;
    }
    setState(() {
      _idx++;
      _picked = null;
    });
    _present();
  }

  Future<void> _finish() async {
    _clearTimers();
    final total = _trials.length;
    final accuracy = total > 0 ? _correct / total : 0.0;
    // Шаг зарядки уровень не трогает, и веб пишет его партию непройденной.
    final passed = !GamePreset.isPreset && accuracy >= ldPassAccuracy;
    final details = <String, Object?>{
      'level': _levelPlayed,
      'kind': _normPlay ? 'norm' : 'word',
      'target_lang': _target,
      'trials': total,
      'window_ms': _windowMs,
      'timeouts': _timeouts,
      'hits': _hits,
      'false_alarms': _falseAlarms,
      'misses': _misses,
      'correct_rejections': _rejections,
      'accuracy': accuracy,
      'mean_rt_ms': _rtCount > 0 ? (_rtSum / _rtCount).round() : 0,
    };
    final secs = ((_now - _startMs) / 1000).round();
    final mode = '${_normPlay ? 'norm' : 'lvl'}$_levelPlayed';
    final diff = '$_target · $total';
    final ladder = _normPlay ? _normLadder : _ladder;
    var counted = false;
    if (passed) {
      counted = await ladder.win(score: _correct, timeSeconds: secs, errors: _errors, mode: mode, difficulty: diff, details: details);
    } else {
      await ladder.fail(score: _correct, timeSeconds: secs, errors: _errors, mode: mode, difficulty: diff, details: details);
    }
    if (mounted) {
      setState(() {
        _passed = passed;
        _countedWin = counted;
        _phase = LdPhase.result;
      });
    }
  }

  /// Разбор до партии: настоящее слово языка и псевдослово из него же. В режиме «По норме?» —
  /// пара текущей ступени: ненормативная форма с правилом, потом её норма.
  List<DemoTrial> _demoTrials() {
    if (_norm) {
      final tiers = ldNormTiers(_normLadder.level);
      final pair = _ns[_target]!.firstWhere((x) => tiers.contains(x.tier), orElse: () => _ns[_target]!.first);
      final ruleKey = ldNsRuleKey(pair.rule);
      return [
        DemoTrial(
          text: pair.form,
          sub: L.t('ldNormHint'),
          answer: L.t('ldNotNormBtn'),
          rule: '${L.t('ldNormShouldBe').replaceAll('{norm}', pair.norm)}. ${ruleKey == null ? '' : L.t(ruleKey)}',
        ),
        DemoTrial(text: pair.norm, sub: L.t('ldNormHint'), answer: L.t('ldNormBtn'), rule: L.t('ldModeNormDesc')),
      ];
    }
    final vocab = _vocab ?? const <Map<String, String>>[];
    final words = ldRealWords(vocab, _target);
    if (words.isEmpty) return [DemoTrial(text: '', rule: L.t('lexicalDecisionIntroDesc'))];
    List<String> pseudo;
    try {
      final random = Random(7).nextDouble;
      pseudo = languageLearningPilot
          ? learningPseudowords(words, _letters, _target, 1, random)
          : ldPseudowords(vocab, _letters, _target, 1, random);
    } on StateError {
      pseudo = const [];
    }
    return [
      DemoTrial(text: words.first, sub: L.t('ldHint'), answer: L.t('ldWordBtn'), rule: L.t('lexicalDecisionIntroDesc')),
      if (pseudo.isNotEmpty)
        DemoTrial(text: pseudo.first, sub: L.t('ldHint'), answer: L.t('ldNonwordBtn'), rule: L.t('lexicalDecisionIntroDesc')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_vocab == null) {
      return GameShell(title: L.t('lexicalDecision'), field: (c, h) => const Center(child: CircularProgressIndicator()));
    }
    final t = _phase == LdPhase.playing ? _trials[_idx] : null;
    final home = showPersonalGameHome(_phase == LdPhase.config);
    // Метка языка нужна везде, где язык выбран НЕ человеком на этом экране:
    // в билингво и в шаге зарядки (замечание Дениса 10.09.2026).
    final showLang = (_bilingual && !_normPlay) || GamePreset.isPreset;
    return GameShell(
      title: L.t('lexicalDecision'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(key: const Key('ld-start'), onTap: _start)
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: () => openDemoLesson(context, title: L.t('lexicalDecision'), trials: _demoTrials()),
      hud: t == null
          ? const []
          : [
              if (showLang)
                HudItem(
                  label: L.t('bilingualMode'),
                  value: pairPill(t.lang, _bilingual ? [_target, _second] : const []),
                  icon: Icons.translate,
                ),
              HudItem(label: L.t('round'), value: '${_idx + 1}/${_trials.length}', icon: Icons.numbers),
              HudItem(label: L.t('hud_correct'), value: '$_correct', icon: Icons.check),
              HudItem(label: L.t('hud_errors'), value: '$_errors', icon: Icons.close),
            ],
      field: (context, h) => switch (_phase) {
        LdPhase.config => _config(context, h, shellOwnsStart: home),
        LdPhase.playing => _prompt(context, h, t!, showLang),
        LdPhase.result => _result(context, h),
      },
      toolbar: t == null ? null : _buttons(),
    );
  }

  ((String, String, bool, bool, int), LdTrial?)? _setupTrial;

  Widget? _setupField() {
    final level = _lad.level;
    final choice = (_target, _second, _bilingual, _norm, level);
    var sample = _setupTrial;
    if (sample == null || sample.$1 != choice) {
      final rng = Random(19782 + level).nextDouble;
      final LdTrial? trial;
      if (_norm) {
        final norm = ldBuildNormTrials(
          _ns, target: _target, level: level, count: 2, rng: rng,
        ).firstOrNull;
        trial = norm == null ? null : LdTrial(norm.text, norm.isNorm, _target);
      } else {
        trial = buildLexicalTrials(
          vocab: _vocab ?? const [],
          letters: _letters,
          target: _target,
          second: _second,
          bilingual: _bilingual,
          count: 2,
          rng: rng,
        ).firstOrNull;
      }
      sample = _setupTrial = (choice, trial);
    }
    final trial = sample.$2;
    if (trial == null) return null;
    return Padding(
      key: const Key('ld-setup-field'),
      padding: const EdgeInsets.all(12),
      child: _wordCard(trial, vertical: 24),
    );
  }

  Widget _config(BuildContext context, double h, {required bool shellOwnsStart}) {
    final p = ldLevelParams(_lad.level);
    final langs = _langs;
    final seconds = [for (final l in langs) if (l != _target) l];
    final theme = Theme.of(context);
    // Пауза и окно победы берут «текущую» лестницу: это лестница режима, который на экране,
    // а не та, что загрузилась последней. Режим меняют и кнопка, и язык, поэтому место одно.
    _lad.activateForCurrentScreen();
    return SizedBox(
      height: h,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'lexical-decision',
              icon: Icons.rule_outlined,
              art: 'assets/game_icons/lexical_decision.webp',
              ladder: _lad,
              preview: _setupField(),
              onPick: (level) => setState(() => _lad.selectForSetup(level)),
            ),
          Text(L.t('lexicalDecision'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('lexicalDecisionDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          // 🔴 Переключатель ВЫШЕ выбора языка: список языков длинный, и под ним
          // переключатель уходил ниже сгиба (замер кадром 10.09.2026).
          if (_normAvailable) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in const [false, true])
                ChoiceChip(
                  key: Key(n ? 'ld-mode-norm' : 'ld-mode-word'),
                  label: Text(n ? L.t('ldModeNorm') : L.t('lexicalDecision')),
                  selected: _norm == n,
                  onSelected: (_) => setState(() => _normWanted = n),
                ),
            ]),
            if (_norm) ...[
              const SizedBox(height: 6),
              Text(L.t('ldModeNormDesc'), key: const Key('ld-mode-norm-desc'), style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
          ],
          if (!_norm)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('ld-bilingual'),
                contentPadding: EdgeInsets.zero,
                title: Text(L.t('bilingualMode')),
                subtitle: Text(_names.bilingualDesc(_target, _second), style: theme.textTheme.bodySmall),
                value: _bilingual,
                onChanged: (v) => setState(() => _bilingual = v),
              ),
            ),
          if (_bilingual && !_norm)
            LangDropdown(
              key: const Key('ld-lang2'),
              keyPrefix: 'ld-lang2',
              langs: seconds,
              value: _second,
              label: _names.name,
              onChanged: (v) => setState(() => _wantedSecond = v),
            ),
          const SizedBox(height: 12),
          Text('${_names.name(_baseLang)} →', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LangDropdown(
            key: const Key('ld-lang'),
            keyPrefix: 'ld-lang',
            langs: langs,
            value: _target,
            label: _names.name,
            onChanged: (l) => setState(() => _targetLang = l),
          ),
          const SizedBox(height: 16),
          Text('${L.t('level')} ${_lad.level}', style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          Text(
            L.t('trialsWindowParams').replaceAll('{n}', '${p.trials}').replaceAll('{w}', (p.windowMs / 1000).toStringAsFixed(1)),
            key: const Key('ld-level-params'),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (_norm)
            Text(
              L.t('ldNormTiers').replaceAll('{t}', [for (final n in ldNormTiers(_lad.level)) L.t(ldNormTierKeys[n - 1])].join(' · ')),
              key: const Key('ld-norm-tiers'),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          Text(L.t('passCorrect80Window'), style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          if (_lad.level > 1)
            Center(
              child: TextButton(
                key: const Key('ld-reset-level'),
                onPressed: () => setState(() => _lad.selectForSetup(1)),
                child: Semantics(label: L.t('a11yResetLevel'), child: const Text('↺ 1')),
              ),
            ),
          const SizedBox(height: 16),
          if (!shellOwnsStart)
            FilledButton(key: const Key('ld-start'), onPressed: _start, child: Text(L.t('start'))),
          ],
        ),
      ),
    );
  }

  Widget _wordCard(LdTrial t, {bool live = false, double vertical = 56}) {
    final shown = live && _picked != null;
    final right = shown && _picked == t.isWord;
    return Builder(builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        key: Key(live ? 'ld-card' : 'ld-setup-card'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: vertical, horizontal: 20),
        decoration: BoxDecoration(
          color: shown ? (right ? _good : _bad) : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            t.text,
            key: Key(live ? 'ld-word' : 'ld-setup-word'),
            textDirection: t.lang == 'ar' ? TextDirection.rtl : null,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: shown ? Colors.white : scheme.onSurface),
          ),
        ),
      );
    });
  }

  Widget _prompt(BuildContext context, double h, LdTrial t, bool showLang) {
    final shown = _picked != null;
    final switched = _idx > 0 && _trials[_idx - 1].lang != t.lang;
    return SizedBox(
      height: h,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _wordCard(t, live: true),
            if (showLang) LanguageBadge(label: _names.label(t.lang), switched: switched, accent: _accent),
            // «По норме?»: после ответа — как по норме и почему (правило пары).
            if (shown && t.ns != null) ...[
              const SizedBox(height: 12),
              Text(
                t.isWord
                    ? L.t('ldNormIsStandard').replaceAll('{form}', t.ns!.form)
                    : L.t('ldNormShouldBe').replaceAll('{norm}', t.ns!.norm),
                key: const Key('ld-norm-why'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(ldNsRuleKey(t.ns!.rule) == null ? '' : L.t(ldNsRuleKey(t.ns!.rule)!),
                  key: const Key('ld-norm-rule'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ],
            const SizedBox(height: 16),
            Text(_normPlay ? L.t('ldNormHint') : L.t('ldHint'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  Widget _result(BuildContext context, double h) {
    final mean = _rtCount > 0 ? (_rtSum / _rtCount).round() : null;
    final ladder = _normPlay ? _normLadder : _ladder;
    return SizedBox(
      height: h,
      child: LevelResult.rankedRound(
        passed: _passed,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: ladder,
        score: '${L.t('hud_correct')}: $_correct / ${_trials.length} · ${L.t('hud_errors')}: $_errors',
        details: Text(mean == null ? '${L.t('meanReaction')}: —' : '${L.t('meanReaction')}: $mean ${L.t('msShort')}',
            textAlign: TextAlign.center),
        next: () {
          if (!_countedWin || ladder.lastUnlock?.from != _levelPlayed) {
            ladder.selectForSetup(_levelPlayed);
          }
          unawaited(_start());
        },
        settings: () => setState(() => _phase = LdPhase.config),
      ),
    );
  }

  Widget _buttons() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          Expanded(
              child: _big(const Key('ld-yes'), Icons.check, _normPlay ? L.t('ldNormBtn') : L.t('ldWordBtn'), _good, true,
                  () => _answer(true))),
          const SizedBox(width: 10),
          Expanded(
              child: _big(const Key('ld-no'), Icons.close, _normPlay ? L.t('ldNotNormBtn') : L.t('ldNonwordBtn'), _bad, false,
                  () => _answer(false))),
        ]),
      );

  Widget _big(Key key, IconData icon, String label, Color color, bool value, VoidCallback onTap) => AnswerMark(
        feedback: _feedback,
        value: value,
        radius: 16,
        child: SizedBox(
          height: 76,
          child: FilledButton(
            key: key,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            // Не выключается на подсветке: выключенная кнопка мигала бы серым между
            // пробами. Второе нажатие отсекает сам `_answer`.
            onPressed: onTap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 28),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      );
}

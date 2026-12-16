import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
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
import 'learning_story.dart';
import 'model.dart';

/// «Story Recall» — экран раздела «Языки» на Flutter. Правила и сверка с живым TS —
/// в `model.dart` и `test/story_recall_test.dart`.
///
/// Партия: чтение → счёт в уме → немедленный пересказ → счёт подольше → отложенный
/// пересказ. Провала нет по устройству: пересказ доводят до конца, и уровень
/// засчитывается завершением, как в вебе.
enum StoryPhase { config, reading, distractor1, recall1, distractor2, recall2, result }

const Color _ready = Color(0xFF22C55E);

class StoryRecallScreen extends StatefulWidget {
  const StoryRecallScreen({super.key, required this.state, this.clock, this.random, this.storiesOverride});
  final SharedState state;
  final int Function()? clock;
  final double Function()? random;
  final List<Story>? storiesOverride;

  @override
  State<StoryRecallScreen> createState() => _StoryRecallScreenState();
}

class _StoryRecallScreenState extends State<StoryRecallScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late final _trail = languageGameCheckpoint(widget.state);
  bool _restoring = false;
  int _mathIndex = 0;
  int? _deadline;
  List<Story>? _stories;
  bool get _study => languageLearningPilot && widget.storiesOverride == null &&
      _trail == null;
  late final _learning = LearningStore(
    widget.state,
    now: () => DateTime.fromMillisecondsSinceEpoch(_now),
  );
  Map<String, List<LearningStory>> _studyStories = const {};
  List<Map<String, String>> _vocabulary = const [];
  LangNames _names = LangNames.empty;
  LearningStory? _studyStory;
  String _studyLanguage = 'en';
  List<String> _activeCards = const [];
  bool _starting = false;
  late final double Function() _rng = widget.random ?? Random().nextDouble;

  StoryPhase _phase = StoryPhase.config;
  Story? _story;
  int _remaining = 0;
  GameTimer? _tick;

  StoryMath _math = const StoryMath(1, 1, true);
  int _mathScore = 0;
  final _mathInput = TextEditingController();
  final _recall1 = TextEditingController();
  final _recall2 = TextEditingController();
  int _hits1 = 0;
  int _hits2 = 0;
  int _levelPlayed = 1;
  bool _settled = false;
  bool _countedWin = false;

  int get _now => (widget.clock ?? gameNow)();
  late final _trailLang = GamePreset.str('targetLang', 'en');
  String get _lang => _study ? _studyLanguage :
      (_trail == null ? widget.state.language : _trailLang);
  String get _text => _studyStory?.text ?? _story!.textFor(_lang);
  int get _keywordCount =>
      _studyStory?.ids.length ?? storyKeys(_story!.keywordsFor(_lang)).length;
  int _matches(String answer) =>
      _studyStory?.matches(answer).length ??
      countStoryMatches(answer, _story!.keywordsFor(_lang));

  @override
  void initState() {
    super.initState();
    for (final controller in [_mathInput, _recall1, _recall2]) {
      controller.addListener(_saveTrail);
    }
    _ladder = LevelLadder(gameId: 'story_recall', store: SharedLevelStore(widget.state), maxLevel: storyMaxLevel);
    _boot();
  }

  @override
  void dispose() {
    _saveTrail();
    _tick?.cancel();
    _mathInput.dispose();
    _recall1.dispose();
    _recall2.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    final stories =
        widget.storiesOverride ??
        [
          for (final s
              in ((await loadJsonAsset('assets/vocab/story-recall.json')
                      as Map)['stories']
                  as List))
            Story.fromJson(s as Map),
        ];
    if (_study) {
      _vocabulary = await loadLearningVocabulary();
      _studyStories = await LearningStory.load(_vocabulary);
      _names = await LangNames.load();
      await _learning.loadCourse();
      final preferred = GamePreset.str('targetLang', widget.state.language);
      if (_studyStories.containsKey(preferred)) _studyLanguage = preferred;
    }
    if (!mounted) return;
    setState(() => _stories = stories);
    if (GamePreset.autostart) await _start();
  }

  /// Фаза со счётом секунд: остаток считается от начала фазы, а не тиками —
  /// тик может опоздать, время нет.
  void _runPhase(StoryPhase phase, int seconds, VoidCallback onEnd, {int? leftMs}) {
    _tick?.cancel();
    final deadline = _now + (leftMs?.clamp(0, seconds * 1000) ?? seconds * 1000);
    _deadline = deadline;
    setState(() {
      _phase = phase;
      _remaining = max(0, ((deadline - _now) / 1000).ceil());
    });
    _saveTrail();
    _tick = gameInterval(const Duration(milliseconds: 200), () {
      if (!mounted) {
        _tick?.cancel();
        return;
      }
      final left = ((deadline - _now) / 1000).ceil();
      setState(() => _remaining = max(0, left));
      if (left <= 0) {
        _tick?.cancel();
        _deadline = null;
        onEnd();
      }
    });
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      final int seconds;
      if (_study) {
        final lang = _lang;
        final ready = await prepareLearning(
          context: context,
          store: _learning,
          languages: [lang],
          anchor: learningAnchor(widget.state),
          vocabulary: _vocabulary,
          names: _names,
          auto: GamePreset.autostart,
        );
        if (!ready || !mounted || _lang != lang) return;
        final runId = learningWorkoutId(GamePreset.flag('bilingual'));
        final selection = selectLearningStory(
          _studyStories[lang]!,
          _learning,
          _vocabulary,
          _rng,
          runId: runId,
        );
        final admitted = <String>[];
        for (final card in selection.cards) {
          if (!mounted) return;
          if (await _learning.show((lang: lang, id: card), runId: runId)) {
            admitted.add(card);
          }
        }
        if (!mounted) return;
        _activeCards = admitted;
        _studyStory = selection.story;
        seconds = selection.story.readSeconds;
      } else {
        final stories = _stories ?? const <Story>[];
        if (stories.isEmpty) return;
        final random = _trail == null ? _rng : Random(_trail.seed).nextDouble;
        final story = stories[(random() * stories.length).floor()];
        _story = story;
        seconds = story.readSeconds;
      }
      _restoring = true;
      _recall1.clear();
      _recall2.clear();
      _mathInput.clear();
      setState(() {
        _hits1 = 0;
        _hits2 = 0;
        _mathScore = 0;
        _mathIndex = 0;
        _settled = false;
        _countedWin = false;
        _levelPlayed = _ladder.level;
      });
      if (!_restoreTrail(seconds)) {
        _runPhase(
          StoryPhase.reading,
          readSecondsFor(seconds, _ladder.level),
          _startDistractor1,
        );
      }
      _restoring = false;
      _saveTrail();
    } finally {
      _starting = false;
    }
  }

  bool _restoreTrail(int seconds) {
    final saved = _trail?.read();
    if (saved == null || saved['text'] != _text || saved['language'] != _lang ||
        saved['level'] != _levelPlayed) {
      return false;
    }
    final phase = StoryPhase.values.asNameMap()[saved['phase']];
    if (phase == null || phase == StoryPhase.config || phase == StoryPhase.result) {
      return false;
    }
    int number(String key) => switch (saved[key]) {
      final int value when value >= 0 => value,
      _ => 0,
    };
    String draft(String key) => saved[key] is String ? saved[key] as String : '';
    _hits1 = number('hits1').clamp(0, _keywordCount);
    _mathScore = number('mathScore');
    _mathIndex = number('mathIndex');
    _recall1.text = draft('recall1');
    _recall2.text = draft('recall2');
    _mathInput.text = draft('math');
    if (saved['lesson'] == true) LessonUsed.mark();
    final left = number('left');
    switch (phase) {
      case StoryPhase.reading:
        _runPhase(phase, readSecondsFor(seconds, _levelPlayed), _startDistractor1, leftMs: left);
      case StoryPhase.distractor1 || StoryPhase.distractor2:
        _math = _mathAt(_mathIndex);
        final total = phase == StoryPhase.distractor1 ? storyDistractor1Sec : storyDistractor2Sec;
        _runPhase(phase, distractorSecondsFor(total, _levelPlayed), _skipDistractor, leftMs: left);
      case StoryPhase.recall1 || StoryPhase.recall2:
        setState(() => _phase = phase);
      case StoryPhase.config || StoryPhase.result:
        return false;
    }
    return true;
  }

  void _saveTrail() {
    final trail = _trail;
    if (trail == null || _story == null || _restoring ||
        _phase == StoryPhase.config || _phase == StoryPhase.result) {
      return;
    }
    final now = _now;
    unawaited(trail.save({
      'language': _lang, 'level': _levelPlayed, 'text': _text,
      'phase': _phase.name, 'left': max(0, (_deadline ?? now) - now),
      'hits1': _hits1, 'mathScore': _mathScore, 'mathIndex': _mathIndex,
      'recall1': _recall1.text, 'recall2': _recall2.text, 'math': _mathInput.text,
      'lesson': LessonUsed.inRound,
    }));
  }

  /// 🔴 Чтение можно закончить раньше — подписанной кнопкой. Отчёт 3c7b98c5
  /// (26.09.2026): «И где кнопка проверить? Или автопереход дальше».
  void _finishReading() {
    _tick?.cancel();
    _startDistractor1();
  }

  void _nextMath() {
    _math = _mathAt(++_mathIndex);
    _mathInput.clear();
  }

  StoryMath _mathAt(int index) => nextStoryMath(
    _trail == null ? _rng : Random(_trail.seed ^ (index * 131)).nextDouble,
  );

  void _startDistractor1() {
    _nextMath();
    _runPhase(StoryPhase.distractor1, distractorSecondsFor(storyDistractor1Sec, _ladder.level),
        _skipDistractor);
  }

  void _startDistractor2() {
    _nextMath();
    _runPhase(StoryPhase.distractor2, distractorSecondsFor(storyDistractor2Sec, _ladder.level),
        _skipDistractor);
  }

  void _submitMath() {
    final right = int.tryParse(_mathInput.text.trim()) == _math.answer;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    if (right) _mathScore += 1;
    setState(_nextMath);
    _saveTrail();
  }

  /// «Готов к пересказу»: помеху можно закончить раньше, как в вебе.
  void _skipDistractor() {
    _tick?.cancel();
    _deadline = null;
    setState(() => _phase = _phase == StoryPhase.distractor1 ? StoryPhase.recall1 : StoryPhase.recall2);
    _saveTrail();
  }

  void _submitRecall1() {
    _hits1 = _matches(_recall1.text);
    unawaited(_answerFeedback.show('answer', _hits1 > 0 ? 'answer' : null, right: _hits1 > 0));
    _startDistractor2();
  }

  Future<void> _submitRecall2() async {
    if (_phase != StoryPhase.recall2) return;
    final answer = _recall2.text;
    final lang = _lang;
    final hits = _matches(answer);
    final remembered = _studyStory?.matches(answer) ?? const <String>{};
    final recalledCards = LessonUsed.inRound
        ? const <String>[]
        : _activeCards.where(remembered.contains).toList();
    unawaited(
      _answerFeedback.show(
        'answer',
        hits > 0 ? 'answer' : null,
        right: hits > 0,
      ),
    );
    final total = _keywordCount;
    final immediate = total > 0 ? _hits1 / total : 0.0;
    final delayed = total > 0 ? hits / total : 0.0;
    final retention = immediate > 0 ? delayed / immediate : 0.0;
    double r3(double v) => double.parse(v.toStringAsFixed(3));
    setState(() {
      _hits2 = hits;
      _phase = StoryPhase.result;
    });
    await _trail?.clear();
    if (!mounted) return;
    // `passed` веб не пишет НАМЕРЕННО: провала нет, уровень засчитан завершением.
    final counted = await _ladder.win(
      score: ((_hits1 + hits) * 50).round(),
      timeSeconds: 0,
      errors: total - hits,
      mode: 'standard',
      difficulty: 'medium',
      details: {
        'level': _levelPlayed,
        'n_keywords': total,
        'immediate_recall_count': _hits1,
        'delayed_recall_count': hits,
        'immediate_recall_pct': r3(immediate),
        'delayed_recall_pct': r3(delayed),
        'retention_rate': r3(retention),
        'distractor_score': _mathScore,
        if (_study) 'target_lang': lang,
      },
    );
    for (final card in recalledCards) {
      await _learning.answerForm((lang: lang, id: card), true);
    }
    if (mounted) {
      setState(() {
        _settled = true;
        _countedWin = counted;
      });
    }
  }

  /// Разбор до партии: рассказ целиком и то, что засчитывается, — ключевые детали.
  List<DemoTrial> _demoTrials() {
    final legacy = (_stories ?? const <Story>[]).firstOrNull;
    final study = _study ? _studyStories[_lang]?.firstOrNull : null;
    final text = study?.text ?? legacy?.textFor(_lang);
    if (text == null) return [DemoTrial(text: '', rule: L.t('storyIntroDesc'))];
    final keywords = study?.examples ?? storyKeys(legacy!.keywordsFor(_lang));
    return [
      DemoTrial(
        text: text,
        // ⚠️ Стимул — целый рассказ: текстом карточки он шёл бы крупным шрифтом и
        // вылезал снизу. Виджетом `art` карточка ужимает его целиком.
        art: SizedBox(
          width: 300,
          child: Text(
            text,
            textDirection: _lang == 'ar' ? TextDirection.rtl : null,
            style: const TextStyle(fontSize: 15, height: 1.35),
          ),
        ),
        sub: L.t('storyReadHint'),
        answer: keywords.take(6).join(', '),
        rule: L.t('storyIntroDesc'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_stories == null) {
      return GameShell(title: L.t('story'), field: (c, h) => const Center(child: CircularProgressIndicator()));
    }
    final isDistractor = _phase == StoryPhase.distractor1 || _phase == StoryPhase.distractor2;
    final isRecall = _phase == StoryPhase.recall1 || _phase == StoryPhase.recall2;
    final home = showPersonalGameHome(_phase == StoryPhase.config);
    return GameShell(
      title: L.t('story'),
      allowPause: !home,
      startAction: home
          ? GameStartAction(key: const Key('story-start'), onTap: _start)
          : null,
      onBack: () => Navigator.of(context).maybePop(),
      onLesson: () => openDemoLesson(context, title: L.t('story'), trials: _demoTrials()),
      hud: switch (_phase) {
        StoryPhase.reading => [
            HudItem(label: L.t('storyReadPhase'), value: '$_remaining${L.t('secShort')}', icon: Icons.menu_book),
          ],
        StoryPhase.distractor1 || StoryPhase.distractor2 => [
            HudItem(
              label: _phase == StoryPhase.distractor1 ? L.t('storyDistractor1') : L.t('storyDistractor2'),
              value: '$_remaining${L.t('secShort')}',
              icon: Icons.timer_outlined,
            ),
            HudItem(label: L.t('hud_correct'), value: '$_mathScore', icon: Icons.check),
          ],
        _ => const [],
      },
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          StoryPhase.config => _config(context, h, shellOwnsStart: home),
          StoryPhase.reading => _reading(context, h),
          StoryPhase.distractor1 || StoryPhase.distractor2 => _distractor(context, h),
          StoryPhase.recall1 || StoryPhase.recall2 => _recallField(context, h),
          StoryPhase.result => _result(context, h),
        },
      ),
      toolbar: _phase == StoryPhase.reading
          ? _bar([
              FilledButton(key: const Key('story-read-done'), onPressed: _finishReading, child: Text(L.t('storyReadDone'))),
            ])
          : isDistractor
              ? _bar([
                  FilledButton(key: const Key('story-math-ok'), onPressed: _submitMath, child: const Text('OK')),
                  FilledButton.icon(
                    key: const Key('story-ready'),
                    style: FilledButton.styleFrom(backgroundColor: _ready, foregroundColor: Colors.white),
                    onPressed: _skipDistractor,
                    icon: const Icon(Icons.check),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(L.t('storyReadyRecall'))),
                  ),
                ])
              : isRecall
                  ? _bar([
                      FilledButton(
                        key: const Key('story-done'),
                        onPressed: _phase == StoryPhase.recall1 ? _submitRecall1 : _submitRecall2,
                        child: Text(L.t('storyDone')),
                      ),
                    ])
                  : null,
    );
  }

  Widget _bar(List<Widget> buttons) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(children: [
          for (var i = 0; i < buttons.length; i += 1) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: SizedBox(height: 52, child: buttons[i])),
          ],
        ]),
      );

  Widget _config(BuildContext context, double h, {required bool shellOwnsStart}) {
    final theme = Theme.of(context);
    return SizedBox(
      height: h,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (shellOwnsStart)
            GameSetupLead.ranked(
              slug: 'story-recall',
              icon: Icons.menu_book_outlined,
              preview: _storyExample(context),
              previewHeight: 178,
              ladder: _ladder,
              onPick: (level) => setState(() => _ladder.selectForSetup(level)),
            ),
          Text(L.t('story'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(L.t('storyDesc'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(L.t('storyInfo'), style: theme.textTheme.titleSmall),
          Text(L.t('storyInfoBody'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (_study) ...[
            Text(L.t('langToTrain'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            LangDropdown(
              key: const Key('story-learning-language'),
              keyPrefix: 'story-language',
              langs: _names.languages.keys
                  .where(_studyStories.containsKey)
                  .toList(),
              value: _studyLanguage,
              label: _names.name,
              onChanged: (lang) {
                if (!_starting) setState(() => _studyLanguage = lang);
              },
            ),
            const SizedBox(height: 12),
          ],
          Text(
            '${L.t('level')} ${_ladder.level}',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (!shellOwnsStart) ...[
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('story-start'),
              onPressed: _start,
              child: Text(L.t('start')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _storyExample(BuildContext context) {
    final stories = _stories ?? const <Story>[];
    final study = _studyStories[_lang];
    final level = _ladder.level;
    final courseStory = study != null && study.isNotEmpty
        ? study[(level - 1) % study.length] : null;
    final story = stories.isEmpty ? null : stories[(level - 1) % stories.length];
    final text = courseStory?.text ?? story?.textFor(_lang) ?? '';
    final excerpt = text.characters.take(96).toString().trimRight();
    final seconds = readSecondsFor(courseStory?.readSeconds ?? story?.readSeconds ?? 20, level);
    return LayoutBuilder(
      key: Key('story-recall-setup-field-$_lang-$level'),
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: box.maxWidth,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _readingCard(context, excerpt == text ? excerpt : '$excerpt…',
                    key: const Key('story-setup-excerpt')),
                const SizedBox(height: 8),
                Text('${L.t('time')}: $seconds ${L.t('secShort')}'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _readingCard(BuildContext context, String text, {required Key key}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      text,
      key: key,
      textDirection: _lang == 'ar' ? TextDirection.rtl : null,
      style: const TextStyle(fontSize: 17, height: 1.45),
    ),
  );

  Widget _reading(BuildContext context, double h) {
    final hint = Theme.of(context).textTheme.bodySmall;
    return SizedBox(
      height: h,
      child: CenteredGameField(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _readingCard(context, _text, key: const Key('story-text')),
            const SizedBox(height: 14),
            Text(
              L.t('storyReadHint'),
              textAlign: TextAlign.center,
              style: hint,
            ),
            Text(
              L.t('storyReadAuto').replaceAll('{n}', '$_remaining'),
              key: const Key('story-read-auto'),
              textAlign: TextAlign.center,
              style: hint,
            ),
          ],
        ),
      ),
    );
  }

  Widget _distractor(BuildContext context, double h) => SizedBox(
        height: h,
        child: CenteredGameField(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(L.t('storyDistractorHint'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            Text(_math.text, key: const Key('story-math'), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            SizedBox(
              width: 180,
              child: TextField(
                key: const Key('story-math-input'),
                controller: _mathInput,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(border: OutlineInputBorder()),
                onSubmitted: (_) => _submitMath(),
              ),
            ),
          ]),
        ),
      );

  Widget _recallField(BuildContext context, double h) {
    final first = _phase == StoryPhase.recall1;
    return SizedBox(
      height: h,
      child: CenteredGameField(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(first ? L.t('storyImmediate') : L.t('storyDelayed'),
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(L.t('storyRecallHint'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            key: Key(first ? 'story-recall1' : 'story-recall2'),
            textDirection: _lang == 'ar' ? TextDirection.rtl : null,
            controller: first ? _recall1 : _recall2,
            autofocus: true,
            autocorrect: false,
            minLines: 6,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            decoration: InputDecoration(border: const OutlineInputBorder(), hintText: L.t('storyRecallPlaceholder')),
          ),
        ]),
      ),
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  /// Проигрыша нет — партия всегда засчитана. Счёт двух припоминаний — своими строками в подробностях.
  // 🔴 Денис 12.11: «Дальше» после уровня — сразу следующая партия, не настройки.
  Widget _result(BuildContext context, double h) {
    final total = _keywordCount;
    return SizedBox(
      height: h,
      child: LevelResult.rankedRound(
        passed: true,
        settled: _settled,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        details: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${L.t('storyImmediate')}: $_hits1 / $total', key: const Key('story-hits1'), textAlign: TextAlign.center),
          Text('${L.t('storyDelayed')}: $_hits2 / $total', key: const Key('story-hits2'), textAlign: TextAlign.center),
        ]),
        next: () {
          if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
            _ladder.selectForSetup(_levelPlayed);
          }
          unawaited(_start());
        },
        settings: () => setState(() => _phase = StoryPhase.config),
      ),
    );
  }
}

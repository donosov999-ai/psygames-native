import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/puzzle_cover_art.dart';
import '../counting_trail/trail_credit.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/game_clock.dart';
import '../../shell/aurora_glass.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_colors.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart' show showPersonalGameHome;
import '../counting_common/generator_shadow.dart';
import '../counting_common/mode_setup.dart';
import 'arithmetic_grid_screen.dart';
import 'bracket_extrema_screen.dart';
import 'equal_expression_strips_screen.dart';
import 'expression_challenges.dart';
import 'expression_challenges_screen.dart';
import 'expression_strips_screen.dart';
import 'optic_glasses_screen.dart';
import 'paired_expressions_screen.dart';
import 'prime_combinations_screen.dart';
import 'model.dart';

/// «Математическая шкала» на общем каркасе — первая перенесённая игра с
/// ПЕРЕТАСКИВАНИЕМ. Жалоба Дениса 23.09.2026, с которой начался переезд, названа
/// им прямо: «везде, где перетаскивание тапом или соединением, глюки сильнее
/// всего». Здесь палец ведёт маркер напрямую, без веб-слоя между ним и игрой.
///
/// 🔴 ПОЛЕ БЕРЁТ ВЫСОТУ У КАРКАСА ЧИСЛОМ (`field: (context, h)`). Именно эта
/// игра стояла первой в задаче «игры ездят» (отчёт e5bfc2f0): на 360×640 её поле
/// не помещалось в высоту на 137 px. Считать от окна нечего — окно не знает ни
/// про шапку, ни про счётчики, ни про липкий низ.
///
/// Что перенесено как ПРАВИЛО, а не как вёрстка (модуль `model.dart`): лестница
/// из 13 полос, раздача по зерну `math-slider-<уровень>`, прилипание значения к
/// шагу шкалы, счёт очков и трёхсекундное самозасчитывание после отпускания.
class MathSliderScreen extends StatefulWidget {
  const MathSliderScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<MathSliderScreen> createState() => _MathSliderScreenState();
}

enum _Phase { training, trainingFeedback, playing, feedback, result }

class _MathSliderScreenState extends State<MathSliderScreen>
    with WidgetsBindingObserver, AuthoredAttempt<MathSliderScreen> {
  late LevelLadder _ladder;
  late final _creditProfile = widget.state.activeProfile;
  String _playedSeed = '';
  late final _answerFeedback = AnswerFeedback(widget.state);

  List<MathSliderQuestion> _questions = const [];
  MathSliderQuestion? _training;
  _Phase _phase = _Phase.training;
  int _index = 0;
  double _estimate = 0;
  bool _touched = false;
  bool _won = false;
  bool _countedWin = false;
  bool _home = false;
  bool _useLaunchLevel = true;

  /// Уровень раздачи — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;
  TrialScore? _last;
  final List<TrialScore> _trials = [];

  GameTimer? _auto;
  GameTimer? _advance;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow = LadderShadow(
    widget.state,
    gameId: 'math_slider',
    stepKeys: sliderStepKeys,
  );
  final _watch = GameAttemptTime();
  bool _ready = false;
  bool _settling = false;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _ladder = LevelLadder(
      gameId: 'math_slider',
      store: SharedLevelStore(widget.state, profile: _creditProfile),
    );
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _auto?.cancel();
    _advance?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    await recoverMathSliderCredit(widget.state, _creditProfile, _ladder);
    if (!mounted) return;
    setState(() {
      _home = showPersonalGameHome(true);
      if (!_home) _reset(restore: true);
      _ready = true;
    });
  }

  /// Зерно партии — `math-slider-<уровень>`, как в вебе: один и тот же уровень
  /// даёт одни и те же примеры, поэтому «повторить эти же» имеет смысл.
  /// 🔴 УРОВЕНЬ ПАРТИИ — ИЗ ШАГА ЗАРЯДКИ, ЕСЛИ ШАГ ЕГО ЗАДАЛ, ИНАЧЕ ЛИЧНЫЙ.
  ///
  /// Шаг передаёт уровень по правилу Дениса от 13.09.2026 «освоенный минус 20 %"
  /// (`warmup.ts`, `уровеньШага`): разминка заходит чуть ниже потолка, а не
  /// пытается взять максимум. Веб делает ровно так (`math-slider.tsx`:
  /// `num('level', lvl.level)`), и от этого же уровня строит зерно. Лестница при
  /// этом не двигается — это держит каркас.
  int get _playLevel =>
      _useLaunchLevel ? GamePreset.num('level', _ladder.level) : _ladder.level;

  String get _seed => 'math-slider-$_playLevel';

  /// Вопросов в партии — из адреса (`?trials=`), как веб: `math-slider.tsx:108` читает его всегда,
  /// 0 — значит «не задано», 8. В 1…20 зажимает сам генератор (`generateMathSliderQuestions`, как
  /// `session.ts:32`). Шаги наборов его сейчас не шлют, но веб читает — и молчаливая потеря стоит
  /// дороже строки (строгий сторож #273, задача 945f9d4d).
  int get _trialCount {
    final want = GamePreset.num('trials', 0);
    return want == 0 ? trialsPerRound : want;
  }

  void _reset({bool restore = false}) {
    _home = false;
    _countedWin = false;
    _settling = false;
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _auto?.cancel();
    _advance?.cancel();
    _answerFeedback.clear();
    _levelPlayed = _playLevel;
    _playedSeed = _seed;
    _questions = generateMathSliderQuestions(_playedSeed, _levelPlayed, _trialCount);
    _shadow.deal(_playLevel);
    _training = generateTrainingQuestion(_playedSeed);
    _trials.clear();
    _phase = _Phase.training;
    _index = 0;
    _won = false;
    _last = null;
    _startTrial(_training!);
    if (restore) _restoreAttempt();
  }

  void _startTrial(MathSliderQuestion q) {
    _touched = false;
    _estimate = snapValue(q.midpoint, q.scale);
    _watch.restart();
  }

  @override
  Map<String, Object?>? authoredSnapshot() => !_ready || _home || _settling ||
      _phase == _Phase.result ? null : {
    'phase': _phase.name, 'index': _index, 'estimate': _estimate,
    'elapsed': _watch.elapsedMs, 'touched': _touched,
    'auto': ?_auto?.remainingMs, 'advance': ?_advance?.remainingMs,
    'scored': [for (final result in _trials) [result.estimate, result.elapsedMs]],
    if (_phase == _Phase.trainingFeedback && _last != null)
      'training': [_last!.estimate, _last!.elapsedMs],
  };

  void _restoreAttempt() {
    final saved = savedAuthoredAttempt;
    if (saved == null) return;
    final phase = _Phase.values.asNameMap()[saved['phase']];
    final index = saved['index'];
    final estimate = saved['estimate'];
    final elapsed = saved['elapsed'];
    final scored = saved['scored'];
    if (phase == null || phase == _Phase.result ||
        index is! int || index < 0 || index >= _questions.length ||
        estimate is! num || !estimate.isFinite || elapsed is! int || elapsed < 0 ||
        scored is! List || scored.length != (phase == _Phase.feedback ? index + 1 : index)) {
      return;
    }
    TrialScore? decode(MathSliderQuestion q, Object? row) {
      if (row is! List || row.length != 2) return null;
      final v = row[0], ms = row[1];
      if (v is! num || !v.isFinite || ms is! int || ms < 0) return null;
      return scoreEstimate(q, snapValue(v.toDouble(), q.scale), ms);
    }
    final restored = <TrialScore>[];
    for (final (i, row) in scored.indexed) {
      final score = decode(_questions[i], row);
      if (score == null) return;
      restored.add(score);
    }
    final last = phase == _Phase.trainingFeedback
        ? decode(_training!, saved['training'])
        : restored.lastOrNull;
    if ((phase == _Phase.trainingFeedback || phase == _Phase.feedback) && last == null) return;
    _phase = phase;
    _index = index;
    _estimate = snapValue(estimate.toDouble(), _question.scale);
    _touched = saved['touched'] == true;
    _trials.addAll(restored);
    _last = last;
    _watch.restart(elapsedMs: elapsed);
    if (!_answering) {
      _watch.stop();
      final ms = saved['advance'];
      _armAdvance(ms is int ? Duration(milliseconds: ms.clamp(0, feedbackDelay.inMilliseconds)) : feedbackDelay);
    } else if (saved['auto'] case final int ms) {
      _armAuto(Duration(milliseconds: ms.clamp(0, autoConfirmDelay.inMilliseconds)));
    }
  }

  MathSliderQuestion get _question =>
      _phase == _Phase.training || _phase == _Phase.trainingFeedback
      ? _training!
      : _questions[math.min(_index, _questions.length - 1)];

  bool get _answering => _phase == _Phase.training || _phase == _Phase.playing;

  void _change(double raw) {
    if (!_answering) return;
    final q = _question;
    setState(() {
      _estimate = snapValue(raw, q.scale);
      _touched = true;
    });
    // Отсчёт самозасчитывания идёт от ПОСЛЕДНЕГО касания, а не от показа вопроса.
    _auto?.cancel();
    _armAuto(autoConfirmDelay);
    saveAuthoredAttempt();
  }

  void _armAuto(Duration delay) {
    _auto = gameTimeout(delay, () {
      if (mounted && _answering) _confirm();
    });
  }

  void _nudge(double delta) => _change(_estimate + delta);

  void _confirm() {
    if (!_answering) return;
    _auto?.cancel();
    _watch.stop();
    final score = scoreEstimate(
      _question,
      _estimate,
      _watch.elapsedMs,
    );
    final right = !score.outsideTarget;
    unawaited(
      _answerFeedback.show('scale', right ? 'scale' : null, right: right),
    );
    setState(() {
      _last = score;
      if (_phase == _Phase.training) {
        _phase = _Phase.trainingFeedback; // тренировка в счёт не идёт
      } else {
        _trials.add(score);
        _phase = _Phase.feedback;
      }
    });
    _advance?.cancel();
    _armAdvance(feedbackDelay);
    saveAuthoredAttempt();
  }

  void _armAdvance(Duration delay) {
    _advance = gameTimeout(delay, () {
      if (mounted) _next();
    });
  }

  Future<void> _next() async {
    _advance?.cancel();
    if (_phase == _Phase.trainingFeedback) {
      setState(() {
        _phase = _Phase.playing;
        _index = 0;
        _startTrial(_questions[0]);
      });
      saveAuthoredAttempt();
      return;
    }
    if (_phase != _Phase.feedback) return;
    if (_index + 1 < _questions.length) {
      setState(() {
        _index += 1;
        _phase = _Phase.playing;
        _startTrial(_questions[_index]);
      });
      saveAuthoredAttempt();
      return;
    }
    final won = _accuracy >= passAccuracy;
    _settling = true;
    _shadow.outcome(passed: won, errors: _outside);
    // A one-off level from a deep link cannot advance a different personal
    // step. Workout results still belong to their own existing ladder.
    final advance = GamePreset.isWarmup || _levelPlayed == _ladder.level;
    var counted = false;
    if (won) {
      counted = await _ladder.win(
        advance: advance,
        onConfirmedVictory: captureMathSliderVictory(
          context, state: widget.state, profile: _creditProfile,
          level: _levelPlayed, seed: _playedSeed, questionCount: _questions.length,
        ),
      );
    } else {
      await _ladder.fail(advance: advance);
    }
    if (!mounted) return;
    clearAuthoredAttempt();
    setState(() {
      _won = won;
      _countedWin = counted;
      _phase = _Phase.result;
    });
  }

  double get _accuracy {
    if (_trials.isEmpty) return 0;
    var sum = 0.0;
    for (final t in _trials) {
      sum += t.accuracy;
    }
    return sum / _trials.length;
  }

  int get _outside => _trials.where((t) => t.outsideTarget).length;

  String get _prompt {
    final e = _question.expression;
    if (e is IntegralArea) {
      return e.heights.any((h) => h < 0)
          ? L.t('sliderPromptSigned')
          : L.t('sliderPromptArea');
    }
    return L.t('sliderPromptWhere');
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('mathSlider');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
    DemoTrial(text: '', rule: L.t('teachSliderAnchor')),
  ];

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_home) {
      final preview = generateMathSliderQuestions(_seed, _playLevel, 1).single;
      return CountingModeSetup(
        title: _title,
        slug: 'number-line',
        icon: Icons.straighten,
        ladder: _ladder,
        rules: L.t('mathSliderDesc'),
        summary: '${L.t('hud_trials')}: ${_trialCount.clamp(1, 20)}',
        preview: _SliderPreview(question: preview),
        settings: [
          OutlinedButton(
            onPressed: () => ExpressionStripsScreen.open(context),
            child: PuzzleCoverLabel('055', ExpressionStripsScreen.title),
          ),
          OutlinedButton(
            onPressed: () => BracketExtremaScreen.open(context),
            child: PuzzleCoverLabel('019', BracketExtremaScreen.title),
          ),
          OutlinedButton(
            onPressed: () => ArithmeticGridScreen.open(context),
            child: PuzzleCoverLabel('006', ArithmeticGridScreen.title),
          ),
          OutlinedButton(
            onPressed: () => PairedExpressionsScreen.open(context),
            child: PuzzleCoverLabel('043', PairedExpressionsScreen.title),
          ),
          for (final challenge in ExpressionChallenge.values)
            OutlinedButton(
              onPressed: () =>
                  ExpressionChallengesScreen.open(context, challenge),
              child: PuzzleCoverLabel(
                challenge == ExpressionChallenge.pi ? '079' : '139',
                ExpressionChallengesScreen.title(challenge),
              ),
            ),
          OutlinedButton(
            onPressed: () => PrimeCombinationsScreen.open(context),
            child: PuzzleCoverLabel('103', PrimeCombinationsScreen.title),
          ),
          OutlinedButton(
            onPressed: () => EqualExpressionStripsScreen.open(context),
            child: PuzzleCoverLabel('102', EqualExpressionStripsScreen.title),
          ),
          OutlinedButton(
            onPressed: () => OpticGlassesScreen.open(context),
            child: PuzzleCoverLabel('121', OpticGlassesScreen.title),
          ),
        ],
        onPick: (level) => setState(() {
          _useLaunchLevel = false;
          _ladder.selectForSetup(level);
        }),
        onStart: () => setState(_reset),
        onLesson: () => openDemoLesson(
          context, title: _title, trials: _demoTrials(),
        ),
      );
    }
    final q = _question;
    return GameShell(
      title: _title,
      onLesson: () =>
          openDemoLesson(context, title: _title, trials: _demoTrials()),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_playLevel',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('personalBest'),
          value: '${_ladder.best}',
          icon: Icons.emoji_events_outlined,
        ),
        HudItem(
          label: L.t('round'),
          value: _phase == _Phase.training || _phase == _Phase.trainingFeedback
              ? L.t('sliderTrialValue')
              : '${math.min(_index + 1, _questions.length)}/${_questions.length}',
          icon: Icons.format_list_numbered,
        ),
        HudItem(
          label: L.t('hudAccuracy'),
          value: _trials.isEmpty ? '—' : '${(_accuracy * 100).round()}%',
          icon: Icons.center_focus_strong_outlined,
        ),
        HudItem(
          label: L.t('sliderOutside'),
          value: '$_outside',
          icon: Icons.error_outline,
        ),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: _won,
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                score: _won
                    ? L.f('sliderResultWin', {
                        'p': '${(_accuracy * 100).round()}',
                      })
                    : L.f('sliderResultFail', {
                        'p': '${(_accuracy * 100).round()}',
                        'need': '${(passAccuracy * 100).round()}',
                      }),
                next: () => setState(() {
                  if (_countedWin && _ladder.lastUnlock?.from == _levelPlayed) {
                    _useLaunchLevel = false;
                  } else {
                    _ladder.selectForSetup(_levelPlayed);
                  }
                  _reset();
                }),
                settings: () => setState(() => _home = true),
              ),
            )
          : AnswerMark(
              feedback: _answerFeedback,
              value: 'scale',
              child: _Field(
                question: q,
                estimate: _estimate,
                height: h,
                prompt: _prompt,
                training:
                    _phase == _Phase.training ||
                    _phase == _Phase.trainingFeedback,
                revealed:
                    _phase == _Phase.feedback ||
                    _phase == _Phase.trainingFeedback,
                touched: _touched,
                enabled: _answering,
                onChange: _change,
              ),
            ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            icon: Icons.chevron_left,
            label: L.t('sliderNudgeLeft'),
            onPressed: _answering ? () => _nudge(-q.scale.keyboardStep) : null,
          ),
          AuxAction(
            icon: Icons.chevron_right,
            label: L.t('sliderNudgeRight'),
            onPressed: _answering ? () => _nudge(q.scale.keyboardStep) : null,
          ),
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: () => setState(_reset),
          ),
        ],
      ),
      toolbar: _phase == _Phase.result ? null : _toolbar(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_reset),
        ),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final chrome = AuroraGlass.palette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final actionStyle = FilledButton.styleFrom(
      backgroundColor: chrome.primaryBottom,
      foregroundColor: chrome.onPrimary,
    );
    final score = _last;
    if (!_answering && score != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FeedbackCard(score: score),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                key: const Key('дальше'),
                style: actionStyle,
                onPressed: _next,
                icon: const Icon(Icons.arrow_forward),
                label: Text(
                  _phase == _Phase.trainingFeedback
                      ? L.t('sliderStartGame')
                      : L.t('sliderNextQuestion'),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              key: const Key('подтвердить'),
              style: actionStyle,
              onPressed: _confirm,
              icon: const Icon(Icons.check),
              label: Text(L.t('sliderConfirm')),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _touched
                ? L.f('sliderAutoConfirmHint', {
                    'n': '${autoConfirmDelay.inSeconds}',
                  })
                : L.t('sliderDragOrTap'),
            key: const Key('подсказка'),
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

/// Карточка разбора: четыре показателя, цвет не единственный носитель значения.
class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.score});

  final TrialScore score;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locale = numberLocale(L.locale);
    final answer = formatNumber(score.answer, locale: locale);
    final estimate = formatNumber(score.estimate, locale: locale);
    final signedError = formatNumber(score.signedError.abs(), locale: locale);
    final errorSign = score.signedError >= 0 ? '+' : '−';
    final accuracy = '${(score.accuracy * 100).round()}%';
    final isPerfect = score.accuracy >= 0.9999;

    return Card(
      key: const Key('разбор'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: _FeedbackItem(
                    label: L.t('sliderYourAnswer'),
                    value: estimate,
                    color: scheme.onSurface,
                  ),
                ),
                Container(width: 1, height: 40, color: scheme.outlineVariant),
                Expanded(
                  child: _FeedbackItem(
                    label: L.t('sliderExactAnswer'),
                    value: answer,
                    color: scheme.tertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _FeedbackItem(
                    label: L.t('sliderError'),
                    value: '$errorSign$signedError',
                    color: isPerfect ? scheme.outline : scheme.error,
                  ),
                ),
                Container(width: 1, height: 40, color: scheme.outlineVariant),
                Expanded(
                  child: _FeedbackItem(
                    label: L.t('hudAccuracy'),
                    value: accuracy,
                    color: isPerfect ? scheme.tertiary : scheme.onSurface,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackItem extends StatelessWidget {
  const _FeedbackItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: text.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: text.titleLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// A read-only view of the first scored question on the selected level.
/// The separate practice question, clock and scoring still start on «Начать».
class _SliderPreview extends StatelessWidget {
  const _SliderPreview({required this.question});

  final MathSliderQuestion question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expression = question.expression;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: LayoutBuilder(
        builder: (_, box) => FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatExpression(expression, locale: numberLocale(L.locale)),
                  key: const Key('math-slider-preview-question'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (expression is IntegralArea)
                  SizedBox(
                    width: box.maxWidth * 0.62,
                    height: 46,
                    child: CustomPaint(
                      key: const Key('math-slider-preview-graph'),
                      painter: _AreaPainter(
                        area: expression,
                        fill: theme.colorScheme.primary,
                        negative: theme.colorScheme.error,
                        axis: theme.colorScheme.outline,
                      ),
                    ),
                  ),
                _NumberLine(
                  minHeight: 0,
                  question: question,
                  estimate: snapValue(question.midpoint, question.scale),
                  revealed: false,
                  enabled: false,
                  onChange: (_) {},
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Поле: вопрос, фигура (у интеграла) и числовая прямая под отведённую высоту.
class _Field extends StatelessWidget {
  const _Field({
    required this.question,
    required this.estimate,
    required this.height,
    required this.prompt,
    required this.training,
    required this.revealed,
    required this.touched,
    required this.enabled,
    required this.onChange,
  });

  final MathSliderQuestion question;
  final double estimate;
  final double height;
  final String prompt;
  final bool training, revealed, touched, enabled;
  final void Function(double) onChange;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final figure = question.expression is IntegralArea;

    // Компактный блок: вопрос, подсказка, фигура, шкала. Без огромных пустот.
    final figureHeight = figure
        ? math.min(120.0, math.max(64.0, height * 0.22))
        : 0.0;
    final lineHeight = math.min(160.0, math.max(120.0, height * 0.32));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              if (training)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    L.t('sliderTrainingNote'),
                    key: const Key('тренировка'),
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              Text(
                formatExpression(
                  question.expression,
                  locale: numberLocale(L.locale),
                ),
                key: const Key('вопрос'),
                textAlign: TextAlign.center,
                style: text.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  prompt,
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              if (figure) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: figureHeight,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _AreaPainter(
                      area: question.expression as IntegralArea,
                      fill: scheme.primary,
                      negative: scheme.error,
                      axis: scheme.outline,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              _NumberLine(
                minHeight: lineHeight,
                question: question,
                estimate: estimate,
                revealed: revealed,
                enabled: enabled,
                onChange: onChange,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Числовая прямая: деления с подписями, маркер оценки и — после ответа —
/// метка точного ответа. Касание в любой точке дорожки переносит маркер туда:
/// так же ведёт себя веб-версия (PanResponder на всей дорожке).
class _NumberLine extends StatelessWidget {
  const _NumberLine({
    required this.minHeight,
    required this.question,
    required this.estimate,
    required this.revealed,
    required this.enabled,
    required this.onChange,
    this.compact = false,
  });

  final double minHeight;
  final MathSliderQuestion question;
  final double estimate;
  final bool revealed, enabled;
  final void Function(double) onChange;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scale = question.scale;
    final locale = numberLocale(L.locale);

    return LayoutBuilder(
      builder: (context, c) {
        final pad = _sidePadding(c.maxWidth, scale);
        final w = math.max(1.0, c.maxWidth - 2 * pad);

        void fromX(double x) {
          final ratio = math.min(1.0, math.max(0.0, (x - pad) / w));
          onChange(scale.min + ratio * scale.width);
        }

        final pos =
            pad + ((estimate - scale.min) / scale.width).clamp(0.0, 1.0) * w;
        final answerPos =
            pad +
            ((question.answer - scale.min) / scale.width).clamp(0.0, 1.0) * w;
        final estimateText = formatNumber(estimate, locale: locale);
        final answerText = formatNumber(question.answer, locale: locale);
        final marker = GameColors.positionMarker(Theme.of(context).brightness);
        final estimateStyle = _bubbleStyle(marker.ink, 28);
        final answerStyle = _bubbleStyle(scheme.onTertiary, 14);
        final estimateSize = _valueSize(
          context,
          estimateText,
          estimateStyle,
          c.maxWidth,
        );
        final answerSize = _valueSize(
          context,
          answerText,
          answerStyle,
          c.maxWidth,
        );
        double bubbleLeft(double position, Size size) =>
            (position - size.width / 2).clamp(0.0, c.maxWidth - size.width);
        final estimateLeft = bubbleLeft(pos, estimateSize);
        final answerLeft = bubbleLeft(answerPos, answerSize);
        final stagger =
            revealed &&
            estimateLeft < answerLeft + answerSize.width + 8 &&
            answerLeft < estimateLeft + estimateSize.width + 8;
        const gap = 7.0;
        final stackHeight = stagger
            ? estimateSize.height + gap + answerSize.height
            : math.max(estimateSize.height, revealed ? answerSize.height : 0.0);
        final trackTop = math.max(compact ? 55.0 : 96.0, stackHeight + gap + 4);
        final tickFont = Theme.of(context).textTheme.labelSmall?.fontSize ?? 11;
        final tickHeight = MediaQuery.textScalerOf(context).scale(tickFont);

        // Мелкие деления: не меняют шаг ответа, только визуальная сетка.
        final majorWidth = w / scale.tickCount;
        final minorCount = majorWidth > 56 ? 4 : (majorWidth > 28 ? 1 : 0);

        return GestureDetector(
          key: compact ? const Key('math-slider-preview-scale') : const Key('шкала'),
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (d) => fromX(d.localPosition.dx) : null,
          onHorizontalDragStart: enabled
              ? (d) => fromX(d.localPosition.dx)
              : null,
          onHorizontalDragUpdate: enabled
              ? (d) => fromX(d.localPosition.dx)
              : null,
          child: SizedBox(
            height: math.max(minHeight, trackTop + 21 + tickHeight * 2.4),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Дорожка.
                Positioned(
                  left: pad,
                  width: w,
                  top: trackTop,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Мелкие деления.
                if (minorCount > 0)
                  for (var i = 0; i < scale.tickCount; i += 1)
                    for (var j = 1; j <= minorCount; j += 1)
                      Positioned(
                        left:
                            pad +
                            (i + j / (minorCount + 1)) / scale.tickCount * w -
                            1,
                        top: trackTop + 2,
                        child: Container(
                          width: 2,
                          height: 6,
                          color: scheme.outline.withValues(alpha: 0.5),
                        ),
                      ),
                // Крупные деления и подписи.
                for (var i = 0; i < scale.ticks.length; i += 1)
                  Positioned(
                    left: pad + (i / scale.tickCount) * w - _labelWidth / 2,
                    top: trackTop + 2,
                    width: _labelWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 2, height: 10, color: scheme.outline),
                        const SizedBox(height: 4),
                        Text(
                          formatNumber(scale.ticks[i], locale: locale),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                Positioned(
                  left: pos - 13,
                  top: trackTop - 5,
                  child: Icon(Icons.location_on, size: 26, color: marker.pin),
                ),
                if (revealed) ...[
                  Positioned(
                    left: answerPos - 8,
                    top: trackTop - 14,
                    child: Icon(
                      Icons.arrow_drop_down,
                      size: 16,
                      color: scheme.tertiary,
                    ),
                  ),
                  Positioned(
                    left: answerLeft,
                    top:
                        trackTop -
                        gap -
                        answerSize.height -
                        (stagger ? estimateSize.height + gap : 0),
                    width: answerSize.width,
                    height: answerSize.height,
                    child: _ValueBubble(
                      key: const Key('ответ'),
                      value: answerText,
                      fill: scheme.tertiary,
                      style: answerStyle,
                    ),
                  ),
                ],
                Positioned(
                  left: estimateLeft,
                  top: trackTop - gap - estimateSize.height,
                  width: estimateSize.width,
                  height: estimateSize.height,
                  child: Semantics(
                    key: const Key('маркер'),
                    slider: true,
                    label: L.f('sliderMarkerA11y', {'x': estimateText}),
                    child: _ValueBubble(
                      key: const Key('slider-estimate-value'),
                      value: estimateText,
                      fill: marker.fill,
                      style: estimateStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const double _labelWidth = 48.0;

  double _sidePadding(double maxWidth, MathSliderScale scale) {
    // На узком экране уменьшаем запас, но оставляем место для крайних подписей.
    final want = maxWidth > 360 ? 32.0 : 26.0;
    return math.min(want, maxWidth * 0.12);
  }

  static TextStyle _bubbleStyle(Color ink, double size) => TextStyle(
    color: ink,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.12,
  );

  static Size _valueSize(
    BuildContext context,
    String value,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final size = Size(
      math.min(width, painter.width.ceilToDouble() + 24),
      painter.height.ceilToDouble() + 12,
    );
    painter.dispose();
    return size;
  }
}

class _ValueBubble extends StatelessWidget {
  const _ValueBubble({
    required this.value,
    required this.fill,
    required this.style,
    super.key,
  });

  final String value;
  final Color fill;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.12),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, style: style, maxLines: 1),
      ),
    );
  }
}

/// Фигура «интеграл-оценка»: рисуется ТЕМИ ЖЕ срезами, которыми считается
/// площадь (`sampleAreaHeights`) — что видишь, то и считается.
class _AreaPainter extends CustomPainter {
  _AreaPainter({
    required this.area,
    required this.fill,
    required this.negative,
    required this.axis,
  });

  final IntegralArea area;
  final Color fill, negative, axis;

  @override
  void paint(Canvas canvas, Size size) {
    final steps = area.form == 'steps';
    final k = steps ? area.heights.length : 60;
    final samples = sampleAreaHeights(area, k);
    final signed = area.heights.any((h) => h < 0);
    var maxAbs = 1.0;
    for (final v in samples) {
      if (v.abs() > maxAbs) maxAbs = v.abs();
    }
    final base = signed ? size.height / 2 : size.height - 12;
    final unit = (signed ? size.height / 2 : size.height - 16) / maxAbs;
    final cell = size.width / k;

    final up = Paint()..color = fill.withValues(alpha: 0.55);
    final down = Paint()..color = negative.withValues(alpha: 0.55);
    final line = Paint()
      ..color = axis
      ..strokeWidth = 1.5;

    if (steps) {
      for (var i = 0; i < samples.length; i += 1) {
        final h = samples[i] * unit;
        final r = Rect.fromLTRB(
          i * cell + 1,
          h >= 0 ? base - h : base,
          (i + 1) * cell - 1,
          h >= 0 ? base : base - h,
        );
        canvas.drawRect(r, h >= 0 ? up : down);
      }
    } else {
      final path = Path()..moveTo(0, base);
      for (var i = 0; i < samples.length; i += 1) {
        path.lineTo((i + 0.5) * cell, base - samples[i] * unit);
      }
      path
        ..lineTo(size.width, base)
        ..close();
      canvas.drawPath(path, up);
      if (signed) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(0, base, size.width, size.height - base));
        canvas.drawPath(path, down);
        canvas.restore();
      }
    }
    canvas.drawLine(Offset(0, base), Offset(size.width, base), line);
  }

  @override
  bool shouldRepaint(covariant _AreaPainter old) => old.area != area;
}

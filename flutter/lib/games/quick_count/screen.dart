import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/l10n.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_screen.dart' show HubCardTap;
import '../../shell/lesson.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../counting_common/mode_setup.dart';
import '../span_hub/trail_seed.dart';
import '../span_hub/trail_checkpoint.dart';
import '../object_tracker/ball.dart';
import 'free.dart';
import 'model.dart';

/// «Быстрый счёт» на общем каркасе: точки вспыхивают, надо назвать сколько.
///
/// 🔴 ДВА ПРАВИЛА ВЁРСТКИ ПЕРЕНЕСЕНЫ КАК ПРАВИЛА, А НЕ НАРИСОВАНЫ ЗАНОВО:
/// · ряд ответов считает столбцы от САМОГО УЗКОГО экрана (`answerGrid`) —
///   иначе полоса прыгает между телефонами (замер веба: 133 против 193);
/// · стимулы размещаются в разных клетках постоянной сетки.
///
/// Поле берёт высоту у каркаса числом, поэтому низ под ряд ответов резервировать
/// вручную не нужно: ряд живёт в липком низу, а полю достаётся ровно остаток.
class QuickCountScreen extends StatefulWidget {
  const QuickCountScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final math.Random? rnd;

  @override
  State<QuickCountScreen> createState() => _QuickCountScreenState();
}

enum _Phase { ready, flash, gap, hold, answer, review, result }

class _QuickCountScreenState extends State<QuickCountScreen>
    with WidgetsBindingObserver {
  /// У режимов свои уровни и звёзды; прежний прогресс игры — у «Сетки».
  late final _ladders = {
    for (final layout in CountLayout.values)
      layout: LevelLadder(
        gameId: layout == CountLayout.free ? 'quick_count_free' : 'quick_count',
        sessionType: 'quick_count',
        store: SharedLevelStore(widget.state),
        // Потолка нет (правило Дениса 06.09): выше 41-го — серия вспышек, см. model.dart.
        maxLevel: 999,
      ),
  };
  CountLayout _layout = CountLayout.grid;
  LevelLadder get _ladder => _ladders[_layout]!;
  bool get _free => _layout == CountLayout.free;
  String get _layoutKey => SharedState.gamePreferenceKey('quick_count_layout');
  SpanTrailCheckpoint? _trail;
  int? _seed;
  final _answers = <int>[];
  bool _trailLeaving = false;
  bool _reporting = false;

  /// Отклик на ответ — общий каркаса (задача 5d4d04bb): ✓/✗ 600 мс, вибрация, звук.
  late final _feedback = AnswerFeedback(widget.state);
  late math.Random _rnd;
  late LevelParams _params;

  _Phase _phase = _Phase.ready;
  int _trial = 0;
  int _correct = 0;
  int _wrong = 0;

  /// Что вспыхивает в этой пробе и что спросят; какая вспышка серии идёт сейчас.
  CountDraw _trialDraw = const CountDraw(
    task: CountTask.count, own: [0], other: [0], correct: 0, window: [0],
  );
  int _flashNo = 0;
  int get _n => _trialDraw.correct;
  bool get _decoys => !_free && qcDecoys(_ladder.level);
  int? _picked;
  bool _won = false;
  bool _countedWin = false;
  int _attempt = 0;
  /// Сыгранный уровень — для общего итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;

  /// Таймеры пробы — на часах партии: пауза каркаса и разбор их останавливают, вспышка
  /// не тает под меню (shell/game_clock.dart).
  GameTimer? _timer;
  int? _due;
  VoidCallback? _cancelEntranceWait;

  @override
  void initState() {
    super.initState();
    _trail = SpanTrailCheckpoint.capture(widget.state);
    _seed = spanTrailSeed();
    if (_trail != null) WidgetsBinding.instance.addObserver(this);
    _rnd = widget.rnd ?? math.Random();
    // Шаг тропы и зарядки несёт режим сам (`layout=free`), личный выбор его не меняет.
    final name = showPersonalGameHome(true)
        ? widget.state.get(_layoutKey)
        : GamePreset.str('layout');
    _layout = CountLayout.values.asNameMap()[name] ?? CountLayout.grid;
    _boot();
  }

  @override
  void dispose() {
    _leaveTrail();
    if (_trail != null) WidgetsBinding.instance.removeObserver(this);
    _cancelEntranceWait?.call();
    unawaited(_feedback.dispose());
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  void _chooseLayout(CountLayout layout) {
    if (_phase != _Phase.ready || layout == _layout) return;
    setState(() {
      _layout = layout;
      _ladder.activateForCurrentScreen();
      _reset();
    });
    unawaited(widget.state.set(_layoutKey, layout.name));
  }

  Future<void> _boot() async {
    if (showPersonalGameHome(true)) {
      for (final layout in CountLayout.values) {
        if (layout != _layout) await _ladders[layout]!.load();
      }
    }
    // Выбранная грузится последней: она и есть «текущая» для паузы и карты уровней.
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _reset();
      _ready = true;
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (!showPersonalGameHome(true)) _startOnEntry();
  }

  void _startOnEntry() {
    if (_trail != null || GamePreset.flag('awaitQuickCountEntrance')) {
      final animation = ModalRoute.of(context)?.animation;
      // On advanced levels the flash is as short as the page entrance itself.
      // Starting under the slide would consume the player's viewing time.
      if (animation != null && !animation.isCompleted) {
        void entered(AnimationStatus status) {
          if (status != AnimationStatus.completed) return;
          _cancelEntranceWait?.call();
          _cancelEntranceWait = null;
          if (mounted && !_trailLeaving) _begin(restore: true);
        }

        _cancelEntranceWait = () => animation.removeStatusListener(entered);
        animation.addStatusListener(entered);
        return;
      }
    }
    _begin(restore: true);
  }

  void _reset() {
    _attempt += 1;
    _feedback.clear();
    _timer?.cancel();
    _due = null;
    _reporting = false;
    _answers.clear();
    if (_seed case final seed?) _rnd = math.Random(seed);
    _params = _free ? freeParams(_ladder.level) : levelParams(_ladder.level);
    _phase = _Phase.ready;
    _trial = 0;
    _correct = 0;
    _wrong = 0;
    _picked = null;
    _won = false;
    _countedWin = false;
    _boss = null;
  }

  void _begin({bool restore = false}) {
    if (_phase != _Phase.ready || isGameHeld()) return;
    _levelPlayed = _ladder.level;
    _ladder.startIndependentAttempt();
    if (restore && _restoreTrail()) return;
    _trail?.clear();
    _startTrial();
  }

  void _restart({bool play = false, int? level}) {
    _trail?.clear();
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      _reset();
    });
    if (play || GamePreset.isWarmup || GamePreset.isTransit) _begin();
  }

  void _next() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelPlayed;
    final target = newlyUnlocked ? _ladder.level : _levelPlayed;
    _restart(
      play: !LevelRules.cardDue(widget.state, _ladder.gameId, target),
      level: newlyUnlocked ? null : target,
    );
  }

  void _saveTrail() {
    if (_trail == null || _trailLeaving || _reporting ||
        _phase == _Phase.ready || _phase == _Phase.result) {
      return;
    }
    final due = _due;
    _trail!.write({
      'level': _levelPlayed, 'phase': _phase.name, 'flash': _flashNo,
      'remaining': due == null ? null : math.max(0, due - gameNow()),
      'answers': _answers, 'picked': _picked,
    });
  }

  void _leaveTrail() {
    if (_trail == null || _trailLeaving) return;
    _saveTrail();
    _trailLeaving = true;
    _timer?.cancel();
    _cancelEntranceWait?.call();
    _cancelEntranceWait = null;
  }

  CountDraw _draw(math.Random rnd) {
    if (_free) return drawFree(_ladder.level, rnd);
    final n = _params.minN + rnd.nextInt(_params.maxN - _params.minN + 1);
    final shift = rollWindowShift(rnd);
    // Keep the original draw order: number and window, then any decoys.
    final decoys = _decoys ? qcDrawDecoys(_ladder.level, rnd) : 0;
    final own = _decoys ? rnd.nextInt(decoys + 1) : 0;
    final counts = [
      for (var i = 0; i <= decoys; i++)
        i == own ? n : _params.minN + rnd.nextInt(_params.maxN - _params.minN + 1),
    ];
    return CountDraw(
      task: CountTask.count,
      own: [for (var i = 0; i <= decoys; i++) i == own ? n : 0],
      other: [for (var i = 0; i <= decoys; i++) i == own ? 0 : counts[i]],
      correct: n,
      window: answerWindow(_params, n, shift),
    );
  }

  /// Сколько держится разбор одной вспышки: тройку глаз проходит за четверть секунды.
  int _reviewMs(CountDraw d, int flash) =>
      1300 + 250 * ((d.own[flash] + d.other[flash]) / 3).ceil();

  bool _restoreTrail() {
    final saved = _trail?.read();
    final seed = _seed;
    if (saved == null || seed == null || saved['level'] != _levelPlayed) {
      return false;
    }
    try {
      final phase = _Phase.values.byName(saved['phase'] as String);
      final flash = saved['flash'] as int;
      final picked = saved['picked'] as int?;
      final remaining = saved['remaining'] as int?;
      final answers = (saved['answers'] as List).cast<int>().toList();
      final review = phase == _Phase.review && picked != null;
      final feedback = review || (phase == _Phase.answer && picked != null);
      final maxWait = switch (phase) {
        _Phase.flash => _params.exposureMs,
        _Phase.gap => qcFlashGapMs,
        _Phase.hold => _params.holdMs,
        _Phase.answer => feedback ? AnswerFeedback.hold.inMilliseconds : null,
        // Точный предел зависит от пробы; он не больше разбора всех различимых точек.
        _Phase.review => 1300 + 250 * maxDots,
        _ => null,
      };
      if (phase == _Phase.ready || phase == _Phase.result ||
          (picked != null && !feedback) || (remaining == null) != (maxWait == null) ||
          (remaining != null && (remaining < 0 || remaining > maxWait!)) ||
          answers.length > trialsPerRound ||
          (!feedback && answers.length == trialsPerRound) ||
          (feedback && (answers.isEmpty || picked != answers.last))) {
        return false;
      }
      final rng = math.Random(seed);
      var d = _draw(rng);
      var correct = 0;
      for (var i = 0; i < answers.length; i++) {
        if (!d.window.contains(answers[i])) {
          return false;
        }
        if (d.correct == answers[i]) correct += 1;
        if (!feedback || i < answers.length - 1) d = _draw(rng);
      }
      if (flash < 0 || flash >= d.own.length ||
          (phase == _Phase.gap && flash + 1 >= d.own.length) ||
          ((phase == _Phase.hold || phase == _Phase.answer) &&
            flash != d.own.length - 1) ||
          (review && (d.correct == picked || !d.review.contains(flash)))) {
        return false;
      }
      if (saved['lesson'] == true) LessonUsed.mark();
      setState(() {
        _rnd = rng;
        _phase = phase;
        _trial = answers.length;
        _correct = correct;
        _wrong = answers.length - correct;
        _trialDraw = d;
        _flashNo = flash;
        _picked = picked;
        _answers.addAll(answers);
      });
      switch (phase) {
        case _Phase.flash:
          _afterFlash(remaining!);
        case _Phase.gap:
          _afterGap(remaining!);
        case _Phase.hold:
          _afterHold(remaining!);
        case _Phase.answer:
          if (feedback) unawaited(_settleAnswer(picked, resumeMs: remaining));
        case _Phase.review:
          _afterReview(remaining!);
        default:
          break;
      }
      return true;
    } on ArgumentError {
      return false;
    } on TypeError {
      return false;
    }
  }

  void _schedule(int ms, VoidCallback complete) {
    _timer?.cancel();
    _due = gameNow() + ms;
    _timer = gameTimeout(Duration(milliseconds: ms), () {
      if (!mounted || _trailLeaving) return;
      _due = null;
      complete();
    });
    _saveTrail();
  }

  void _startTrial() {
    _timer?.cancel();
    final d = _draw(_rnd);
    setState(() {
      _trialDraw = d;
      _flashNo = 0;
      _picked = null;
      _phase = _Phase.flash;
    });
    _afterFlash(_params.exposureMs);
  }

  /// Вспышка гаснет: дальше либо пауза и следующая вспышка серии, либо задержка до ответа.
  void _afterFlash(int ms) {
    _schedule(ms, () {
      if (_flashNo + 1 >= _trialDraw.own.length) {
        _toHold();
        return;
      }
      setState(() => _phase = _Phase.gap);
      _afterGap(qcFlashGapMs);
    });
  }

  void _afterGap(int ms) => _schedule(ms, () {
    setState(() {
      _flashNo += 1;
      _phase = _Phase.flash;
    });
    _afterFlash(_params.exposureMs);
  });

  void _toHold() {
    setState(() => _phase = _Phase.hold);
    // Задержка — третья ось лестницы: с 32-го уровня число надо продержать в уме.
    _afterHold(_params.holdMs);
  }

  void _afterHold(int ms) => _schedule(ms, () {
      setState(() => _phase = _Phase.answer);
      _saveTrail();
  });

  Future<void> _answer(int value) async {
    if (_phase != _Phase.answer || _trial >= trialsPerRound ||
        _feedback.busy || _picked != null || _trailLeaving || isGameHeld()) {
      return;
    }
    final right = value == _n;
    setState(() {
      _picked = value;
      if (_trail != null) _answers.add(value);
      if (right) {
        _correct += 1;
      } else {
        _wrong += 1;
      }
      _trial += 1;
    });
    // Отклик ПОСЛЕ ответа (правило 13.11): выбранное загорается ✓/✗, при ошибке верное — ✓; 600 мс на
    // кнопках ответа, потом следующая проба. Таймера пробы в фазе ответа нет — паузе нечего съедать.
    await _settleAnswer(value);
  }

  Future<void> _settleAnswer(int value, {int? resumeMs}) async {
    final attempt = _attempt;
    final duration = Duration(milliseconds: resumeMs ?? AnswerFeedback.hold.inMilliseconds);
    _due = gameNow() + duration.inMilliseconds;
    _saveTrail();
    if (resumeMs == null) {
      await _feedback.show(value, _n);
    } else {
      await _feedback.resumeVisual(value, _n, duration);
    }
    if (!mounted || attempt != _attempt || _trailLeaving) return;
    _due = null;
    // После ошибки шары возвращаются: видно, сколько их было и как их считать.
    if (value != _n) {
      _review(_trialDraw.review.first);
      return;
    }
    await _proceed();
  }

  void _review(int flash) {
    setState(() {
      _phase = _Phase.review;
      _flashNo = flash;
    });
    _afterReview(_reviewMs(_trialDraw, flash));
  }

  void _afterReview(int ms) => _schedule(ms, () {
    final next = _trialDraw.review.where((i) => i > _flashNo).firstOrNull;
    if (next != null) {
      _review(next);
    } else {
      unawaited(_proceed());
    }
  });

  Future<void> _proceed() async {
    final attempt = _attempt;
    // Порог 80 % с третьей ошибкой уже не взять — доигрывать проигранное незачем.
    if (_trial < trialsPerRound && _wrong < qcWrongLimit) {
      _startTrial();
      return;
    }
    _reporting = true;
    _trail?.clear();
    final accuracy = _correct / trialsPerRound * 100;
    final won = accuracy >= passAccuracyPercent;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «тапни только зелёный».
    final played = _ladder.level;
    bool? boss;
    var counted = false;
    if (won) {
      final result = await BossRound.countedWinThenBoss(
        context,
        _ladder,
        type: BossType.gonogo,
        color: const Color(0xFFF7971E),
        win: () => _ladder.win(
          stars: LevelLadder.starsForErrors(_wrong),
          details: _free ? {'layout': _layout.name} : null,
        ),
      );
      counted = result.counted;
      boss = result.boss;
    } else {
      await _ladder.fail(details: _free ? {'layout': _layout.name} : null);
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _won = won;
      _countedWin = counted;
      _boss = boss;
      _levelPlayed = played;
      _phase = _Phase.result;
    });
  }

  String get _line {
    switch (_phase) {
      case _Phase.ready:
        return _decoys ? L.t('qcOwnColorHint') : L.t('qcIntro');
      case _Phase.flash:
        return _decoys ? L.t('qcOwnColorHint') : L.t('quickCountLookHint');
      case _Phase.gap:
        return L.t('qcOwnColorHint');
      case _Phase.hold:
        return _params.holdMs > 0 ? L.t('qcHold') : '…';
      case _Phase.answer:
        return switch (_trialDraw.task) {
          CountTask.count => L.t('quickCountAnswerHint'),
          CountTask.colour => L.t('qcAskColour'),
          CountTask.more => L.t('qcAskMore'),
          CountTask.sum => L.t('qcAskSum'),
        };
      case _Phase.review:
        return _trialDraw.task == CountTask.sum
            ? '${_trialDraw.own.join(' + ')} = $_n'
            : _trialDraw.task == CountTask.more
            ? L.t('qcAskMore')
            : L.f('qcWas', {'n': '$_n'});
      case _Phase.result:
        if (_won || GamePreset.isWarmup || GamePreset.isTransit) {
          return '${L.t('hud_correct')}: $_correct/$_trial';
        }
        final accuracy = (_correct / math.max(1, _trial) * 100).round();
        return L.f('qcResultFail', {'p': '$accuracy', 'need': '${passAccuracyPercent.round()}'});
    }
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('quickCount');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachCountGroups')),
      ];

  Future<void> _openLesson() async {
    final lesson = openDemoLesson(context, title: _title, trials: _demoTrials());
    _saveTrail();
    await lesson;
  }

  /// Какие вопросы ждут на этом уровне — теми же словами, что и в партии.
  String _freeRules(int level) => [
    L.t('qcFreeIntro'),
    for (final task in freeTasks(level))
      switch (task) {
        CountTask.count => '· ${L.t('quickCountAnswerHint')}',
        CountTask.colour => '· ${L.t('qcAskColour')}',
        CountTask.more => '· ${L.t('qcAskMore')}',
        CountTask.sum => '· ${L.t('qcAskSum')}',
      },
  ].join('\n');

  Widget _ownColorLegend(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(L.t('qcOwnColorHint'), key: const Key('строка'),
          style: Theme.of(context).textTheme.bodyMedium),
      ),
      const SizedBox(width: 8),
      Container(
        key: const Key('образец'),
        width: 18,
        height: 18,
        decoration: BoxDecoration(color: ballViolet, shape: BoxShape.circle),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_cancelEntranceWait != null) return const Scaffold();
    if (_phase == _Phase.ready) {
      final level = _ladder.level;
      return CountingModeSetup(
        title: _title,
        slug: 'quick-count',
        icon: Icons.bubble_chart_outlined,
        ladder: _ladder,
        preview: quickCountSetupPreview(level, layout: _layout),
        summary: quickCountSetupSummary(level, layout: _layout),
        rules: _free ? _freeRules(level) : L.t('qcIntro'),
        settings: [
          Align(
            child: SegmentedButton<CountLayout>(
              key: const Key('quick-count-layout'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: CountLayout.grid,
                  icon: const Icon(Icons.grid_on),
                  label: Text(L.t('layoutGrid')),
                ),
                ButtonSegment(
                  value: CountLayout.free,
                  icon: const Icon(Icons.scatter_plot),
                  label: Text(L.t('layoutScatter')),
                ),
              ],
              selected: {_layout},
              onSelectionChanged: (picked) => _chooseLayout(picked.single),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('quick-count-back-to-corsi'),
            onPressed: () => Navigator.of(context).pop(const HubCardTap('/games/corsi', replace: true)),
            icon: const Icon(Icons.grid_on),
            label: Text(L.t('corsi')),
          ),
          if (_decoys)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(builder: _ownColorLegend),
            ),
        ],
        onPick: (level) => _restart(level: level),
        onStart: _begin,
        startKey: const Key('начать'),
        onLesson: _openLesson,
        levelRule: LevelRuleSpot(
          gameId: _ladder.gameId, level: _ladder.level, state: widget.state, calm: true,
        ),
      );
    }
    final shell = GameShell(
      title: _title,
      onLesson: _openLesson,
      playLevel: (level) async => _restart(level: level),
      hud: [
        HudItem(label: L.t('level'), value: '${_phase == _Phase.result ? _levelPlayed : _ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '${math.min(_picked == null ? _trial + 1 : _trial, trialsPerRound)}/$trialsPerRound', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '$_correct', icon: Icons.check_circle_outline),
        HudItem(label: L.t('errors'), value: '$_wrong', icon: Icons.error_outline),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход к «Начать» следующего уровня
      // (как прежняя кнопка — новый уровень начинается спокойным моментом, где встаёт карточка правила);
      // итог боя с боссом — в подробностях.
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: _won,
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                score: _line,
                details: BossOutcomeLine(_boss),
                next: _next,
                settings: () => _restart(),
              ),
            )
          : _Field(
        layout: _layout,
        level: _levelPlayed,
        phase: _phase,
        own: _trialDraw.own[_flashNo],
        other: _trialDraw.other[_flashNo],
        otherTone: _free ? ballAmber : Color.lerp(ballViolet, ballAmber, qcDecoySpread(_ladder.level))!,
        // В разборе названы те, о ком спрашивали.
        fade: _phase == _Phase.review && _trialDraw.task == CountTask.colour
            ? (_trialDraw.amber ? BallGroup.own : BallGroup.other)
            : null,
        // После ответа номер пробы уже следующий, а расстановка нужна прежняя.
        trial: _picked == null ? _trial : _trial - 1,
        flashNo: _flashNo,
        height: h,
      ),
      toolbar: _toolbar(context),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart()),
      ],
    );
    if (_trail == null) return shell;
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leaveTrail();
      },
      child: shell,
    );
  }

  Widget _toolbar(BuildContext context) {
    // На итоге счёт и кнопки рисует общий [LevelResult] в поле.
    if (_phase == _Phase.result) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final screenW = MediaQuery.sizeOf(context).width;
    final window = _trialDraw.window;
    final grid = answerGrid(answerMax, screenW);
    final answersH = grid.rows * grid.size + (grid.rows - 1) * btnGap;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Высота строки постоянна: иначе поле прыгало бы между вспышкой и разбором.
        SizedBox(
          height: 44,
          child: Center(
            child: _decoys && (_phase == _Phase.flash || _phase == _Phase.gap)
                // С 42-го: образец СВОЕГО цвета рядом со строкой — цвет не называем словом.
                ? _ownColorLegend(context)
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(
                      child: Text(_line, key: const Key('строка'),
                        textAlign: TextAlign.center, maxLines: 2, style: text.titleMedium),
                    ),
                    if (_trialDraw.task == CountTask.colour &&
                        (_phase == _Phase.answer || _phase == _Phase.review)) ...[
                      const SizedBox(width: 10),
                      _sample(context, _trialDraw.amber, 32, key: const Key('qc-asked')),
                    ],
                  ]),
          ),
        ),
        const SizedBox(height: 8),
        if (_phase == _Phase.answer)
          SizedBox(
            key: const Key('ряд-ответов'),
            height: answersH,
            child: _trialDraw.task == CountTask.more ? _moreButtons(context, answersH) : Wrap(
              spacing: btnGap,
              runSpacing: btnGap,
              alignment: WrapAlignment.center,
              children: [
                for (final value in window)
                  SizedBox(
                    width: grid.size,
                    height: grid.size,
                    child: AnswerMark(
                      feedback: _feedback,
                      value: value,
                      radius: grid.size / 2,
                      child: FilledButton(
                        key: Key('ответ$value'),
                        style: _answerStyle(context),
                        onPressed: () => _answer(value),
                        child: Text('$value'),
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          SizedBox(
            height: answersH,
            child: _phase == _Phase.review && _trialDraw.task == CountTask.more
                ? _moreTotals(context)
                : null,
          ),
      ]),
    );
  }

  Widget _sample(BuildContext context, bool amber, double size, {Key? key}) => SizedBox.square(
    key: key,
    dimension: size,
    child: CustomPaint(
      painter: GlossyBall(
        GameColors.auroraDark, TrackerMark.none, tone: amber ? ballAmber : ballViolet,
      ),
    ),
  );

  Widget _moreButtons(BuildContext context, double height) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final value in _trialDraw.window) ...[
        if (value > 0) const SizedBox(width: btnGap * 2),
        SizedBox(
          width: 112,
          height: height,
          child: AnswerMark(
            feedback: _feedback,
            value: value,
            radius: 20,
            child: FilledButton(
              key: Key('ответ$value'),
              style: _answerStyle(context).copyWith(
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
              ),
              onPressed: () => _answer(value),
              child: _sample(context, value == 1, 56),
            ),
          ),
        ),
      ],
    ],
  );

  /// «Каких больше»: оба числа рядом со своими шарами.
  Widget _moreTotals(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final amber in [false, true]) ...[
        if (amber) const SizedBox(width: 32),
        _sample(context, amber, 36),
        const SizedBox(width: 8),
        Text('${amber ? _trialDraw.other.first : _trialDraw.own.first}',
          key: Key(amber ? 'qc-total-amber' : 'qc-total-violet'),
          style: Theme.of(context).textTheme.headlineSmall),
      ],
    ],
  );
}

String quickCountSetupSummary(int level, {CountLayout layout = CountLayout.grid}) {
  final trials = '${L.t('hud_trials')}: $trialsPerRound';
  if (layout == CountLayout.free) return trials;
  final side = quickCountGridSide(level);
  return '$side×$side · $trials';
}

Widget quickCountSetupPreview(int level, {CountLayout layout = CountLayout.grid}) {
  final free = layout == CountLayout.free;
  final params = free ? freeParams(level) : levelParams(level);
  final n = (params.minN + params.maxN) ~/ 2;
  final other = free && level >= freeColourFrom ? n ~/ 2 : 0;
  return _Field(
    key: ValueKey(free ? 'quick-count-preview-free-$level' : 'quick-count-preview-$level'),
    layout: layout,
    level: level,
    phase: _Phase.flash,
    own: n - other,
    other: other,
    otherTone: ballAmber,
    trial: level,
    flashNo: 0,
    height: 146,
    preview: true,
  );
}

/// Какие шары: первого цвета (о них вопрос на «Сетке») или второго.
enum BallGroup { own, other }

/// Поле не меняет размера всю пробу: пустое, вспышка и разбор стоят на одном месте.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.layout,
    required this.level,
    required this.phase,
    required this.own,
    required this.other,
    required this.otherTone,
    required this.trial,
    required this.flashNo,
    required this.height,
    this.fade,
    this.preview = false,
  });

  final CountLayout layout;
  final _Phase phase;

  /// Шаров первого и второго цвета в этой вспышке; номер пробы и вспышки в серии.
  final int level, own, other, trial, flashNo;
  final Color otherTone;

  /// Кого в разборе приглушить: о них не спрашивали.
  final BallGroup? fade;
  final double height;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final roles = GameColors.auroraDark;
    final free = layout == CountLayout.free;
    final columns = quickCountGridSide(level);
    return LayoutBuilder(builder: (context, c) {
      const edge = 8.0;
      final side = math.max(0.0, math.min(c.maxWidth, height) - 16);
      final size = free
          ? Size(math.max(0.0, preview ? math.min(c.maxWidth, height * 1.5) - 16 : c.maxWidth - 16),
              math.max(0.0, height - 16))
          : Size.square(side);
      final inner = Size(size.width - edge * 2, size.height - edge * 2);
      final n = own + other;
      final gap = math.min(3.0, inner.width / columns / 8);
      final cell = (inner.width - gap * (columns - 1)) / columns;
      final seed = trial * 7919 + flashNo * 613 + n + (!free && other > 0 ? 104729 : 0);
      final shown = phase == _Phase.flash || phase == _Phase.review;
      final double radius;
      final List<Dot> places;
      if (!shown || inner.isEmpty) {
        radius = 0;
        places = const [];
      } else if (free) {
        // На малом образце настройки шары меньше, чтобы показать ту же плотность.
        radius = preview ? inner.height / 14 : freeRadius(level, inner.width, inner.height);
        places = freePlaces(n, inner.width, inner.height, radius, seed);
      } else {
        radius = cell * .41;
        final cells = List.generate(columns * columns, (i) => i)..shuffle(math.Random(seed));
        places = [
          for (final i in cells.take(n))
            Dot((i % columns) * (cell + gap) + cell / 2, (i ~/ columns) * (cell + gap) + cell / 2),
        ];
      }
      final review = phase == _Phase.review;
      final groups = review
          ? [
              if (fade != BallGroup.own)
                for (final g in countInThrees(places.sublist(0, own))) g,
              if (fade != BallGroup.other)
                for (final g in countInThrees(places.sublist(own))) [for (final i in g) i + own],
            ]
          : const <List<int>>[];
      // Счёт по тройкам идёт в каждом цвете от нуля: 3, 6, 9 — и остаток.
      final labels = <int, int>{};
      var done = 0;
      for (final g in groups) {
        if (g.first >= own && labels.keys.every((i) => i < own)) done = 0;
        labels[g.last] = done += g.length;
      }
      return Center(
        child: Container(
          key: preview
              ? const Key('quick-count-preview-dots')
              : phase == _Phase.flash
                  ? const Key('поле')
                  : const Key('quick-count-empty-grid'),
          width: size.width,
          height: size.height,
          decoration: ballFieldDecoration(roles),
          child: Stack(children: [
            if (!free)
              for (var i = 0; i < columns * columns; i++)
                Positioned(
                  key: ValueKey('quick-count-cell-$i'),
                  left: edge + (i % columns) * (cell + gap),
                  top: edge + (i ~/ columns) * (cell + gap),
                  width: cell,
                  height: cell,
                  child: DecoratedBox(decoration: ballCellDecoration(roles)),
                ),
            if (groups.isNotEmpty)
              Positioned.fill(
                child: CustomPaint(
                  painter: _Threes(places, groups, edge, radius, roles.onCell),
                ),
              ),
            for (final (i, place) in places.indexed)
              Positioned(
                key: preview
                    ? Key('quick-count-preview-dot-$i')
                    : review
                    ? Key('qc-review-$i')
                    : i < own
                    ? Key('точка$i')
                    : Key('чужая${i - own}'),
                left: edge + place.x - radius,
                top: edge + place.y - radius,
                width: radius * 2,
                height: radius * 2,
                child: Opacity(
                  opacity: fade == (i < own ? BallGroup.own : BallGroup.other) ? .25 : 1,
                  child: CustomPaint(
                    painter: GlossyBall(roles, TrackerMark.none, tone: i < own ? ballViolet : otherTone),
                    child: labels[i] == null
                        ? null
                        : Center(
                            child: FittedBox(
                              child: Text(
                                '${labels[i]}',
                                key: Key('qc-count-${labels[i]}'),
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  color: roles.onCell,
                                  fontSize: radius * 1.05,
                                  fontWeight: FontWeight.w800,
                                  shadows: [Shadow(color: roles.stimulusField, blurRadius: 4)],
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            if (phase == _Phase.hold)
              Positioned.fill(
                child: Center(
                  child: Icon(Icons.hourglass_empty, size: 36, color: roles.onCell),
                ),
              ),
          ]),
        ),
      );
    });
  }
}

/// Линии, которые связывают шары в тройки.
class _Threes extends CustomPainter {
  const _Threes(this.places, this.groups, this.edge, this.radius, this.color);

  final List<Dot> places;
  final List<List<int>> groups;
  final double edge, radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = math.max(3, radius * .28)
      ..strokeCap = StrokeCap.round;
    for (final group in groups) {
      for (var i = 1; i < group.length; i += 1) {
        final a = places[group[i - 1]], b = places[group[i]];
        canvas.drawLine(Offset(a.x + edge, a.y + edge), Offset(b.x + edge, b.y + edge), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Threes old) => old.places != places || old.groups != groups;
}

/// «Аврора» (лист 23, «Выбрать ответ»): вариант ответа — нейтральная плитка `cell` с цифрой `onCell`
/// и обводкой `boardLine`, а не заливка акцентом профиля. В Classic — прежняя кнопка (правило 6).
ButtonStyle _answerStyle(BuildContext context) {
  final aurora = Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
  final roles = GameColors.of(context);
  return FilledButton.styleFrom(
    padding: EdgeInsets.zero,
    backgroundColor: aurora ? roles.cell : null,
    foregroundColor: aurora ? roles.onCell : null,
    side: aurora ? BorderSide(color: roles.boardLine) : null,
  );
}

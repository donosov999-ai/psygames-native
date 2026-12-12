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

enum _Phase { ready, flash, gap, hold, answer, result }

class _QuickCountScreenState extends State<QuickCountScreen>
    with WidgetsBindingObserver {
  late LevelLadder _ladder;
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
  int _n = 0;
  int _shift = 0;

  /// С 42-го проба — серия вспышек: сколько точек в каждой, где в серии своя и какая идёт сейчас.
  List<int> _flashCounts = const [];
  int _ownAt = 0;
  int _flashNo = 0;
  bool get _decoys => qcDecoys(_ladder.level);

  /// Сейчас на поле приманка?
  bool get _lureShown => _decoys && _flashNo != _ownAt;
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
    // Потолка нет (правило Дениса 06.09): выше 41-го — две вспышки, см. model.dart.
    _ladder = LevelLadder(gameId: 'quick_count', store: SharedLevelStore(widget.state), maxLevel: 999);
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

  Future<void> _boot() async {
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
    _params = levelParams(_ladder.level);
    _phase = _Phase.ready;
    _trial = 0;
    _correct = 0;
    _wrong = 0;
    _picked = null;
    _won = false;
    _countedWin = false;
    _boss = null;
    _flashCounts = const [];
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
      play: !LevelRules.cardDue(widget.state, 'quick_count', target),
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

  ({int correct, int shift, int own, List<int> counts}) _draw(math.Random rnd) {
    final n = _params.minN + rnd.nextInt(_params.maxN - _params.minN + 1);
    final shift = rollWindowShift(rnd);
    // Keep the original draw order: number and window, then any decoys.
    if (!_decoys) return (correct: n, shift: shift, own: 0, counts: [n]);
    final decoys = qcDrawDecoys(_ladder.level, rnd);
    final own = rnd.nextInt(decoys + 1);
    return (
      correct: n, shift: shift, own: own,
      counts: [
        for (var i = 0; i <= decoys; i++)
          i == own ? n : _params.minN + rnd.nextInt(_params.maxN - _params.minN + 1),
      ],
    );
  }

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
      final feedback = phase == _Phase.answer && picked != null;
      final maxWait = switch (phase) {
        _Phase.flash => _params.exposureMs,
        _Phase.gap => qcFlashGapMs,
        _Phase.hold => _params.holdMs,
        _Phase.answer => feedback ? AnswerFeedback.hold.inMilliseconds : null,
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
        if (!answerWindow(_params, d.correct, d.shift).contains(answers[i])) {
          return false;
        }
        if (d.correct == answers[i]) correct += 1;
        if (!feedback || i < answers.length - 1) d = _draw(rng);
      }
      if (flash < 0 || flash >= d.counts.length ||
          (phase == _Phase.gap && flash + 1 >= d.counts.length) ||
          ((phase == _Phase.hold || phase == _Phase.answer) &&
            flash != d.counts.length - 1)) {
        return false;
      }
      if (saved['lesson'] == true) LessonUsed.mark();
      setState(() {
        _rnd = rng;
        _phase = phase;
        _trial = answers.length;
        _correct = correct;
        _wrong = answers.length - correct;
        _n = d.correct;
        _shift = d.shift;
        _ownAt = d.own;
        _flashCounts = d.counts;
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
      _n = d.correct;
      _shift = d.shift;
      _ownAt = d.own;
      _flashCounts = d.counts;
      _flashNo = 0;
      _picked = null;
      _phase = _Phase.flash;
    });
    _afterFlash(_params.exposureMs);
  }

  /// Вспышка гаснет: дальше либо пауза и следующая вспышка серии, либо задержка до ответа.
  void _afterFlash(int ms) {
    _schedule(ms, () {
      if (_flashNo + 1 >= _flashCounts.length) {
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
    if (_trial < trialsPerRound) {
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
        win: () => _ladder.win(stars: LevelLadder.starsForErrors(_wrong)),
      );
      counted = result.counted;
      boss = result.boss;
    } else {
      await _ladder.fail();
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
        return L.t('quickCountAnswerHint');
      case _Phase.result:
        if (_won || GamePreset.isWarmup || GamePreset.isTransit) {
          return '${L.t('hud_correct')}: $_correct/$trialsPerRound';
        }
        final accuracy = (_correct / trialsPerRound * 100).round();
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
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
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
        preview: quickCountSetupPreview(level),
        summary: quickCountSetupSummary(level),
        rules: L.t('qcIntro'),
        settings: [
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
          gameId: 'quick_count', level: _ladder.level, state: widget.state, calm: true,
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
        HudItem(label: L.t('round'), value: '${math.min(_trial + 1, trialsPerRound)}/$trialsPerRound', icon: Icons.repeat),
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
        columns: quickCountGridSide(_levelPlayed),
        phase: _phase,
        n: _flashCounts.isEmpty ? _n : _flashCounts[_flashNo],
        lure: _lureShown,
        lureSpread: qcDecoySpread(_ladder.level),
        trial: _trial,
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
    final window = answerWindow(_params, _n, _shift);
    final grid = answerGrid(window.length, screenW);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_decoys && (_phase == _Phase.flash || _phase == _Phase.gap))
          // С 42-го: образец СВОЕГО цвета рядом со строкой — цвет не называем словом: тема меняет его.
          _ownColorLegend(context)
        else
          Text(_line, key: const Key('строка'), textAlign: TextAlign.center, style: text.bodyMedium),
        const SizedBox(height: 8),
        if (_phase == _Phase.answer)
          SizedBox(
            key: const Key('ряд-ответов'),
            height: grid.rows * grid.size + (grid.rows - 1) * btnGap,
            child: Wrap(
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
          SizedBox(height: grid.rows * grid.size + (grid.rows - 1) * btnGap),
        if (_picked != null && _phase != _Phase.result && _phase != _Phase.answer)
          Text(L.f('qcWas', {'n': '$_n'}), key: const Key('было'), style: text.bodySmall),
      ]),
    );
  }
}

String quickCountSetupSummary(int level) {
  final side = quickCountGridSide(level);
  return '$side×$side · ${L.t('hud_trials')}: $trialsPerRound';
}

Widget quickCountSetupPreview(int level) {
  final params = levelParams(level);
  return _Field(
    key: ValueKey('quick-count-preview-$level'),
    columns: quickCountGridSide(level),
    phase: _Phase.flash,
    n: (params.minN + params.maxN) ~/ 2,
    lure: false,
    lureSpread: 0,
    trial: level,
    flashNo: 0,
    height: 146,
    preview: true,
  );
}

/// Empty cells stay visible throughout the trial. Only the flash shows dots.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.columns,
    required this.phase,
    required this.n,
    required this.lure,
    required this.lureSpread,
    required this.trial,
    required this.flashNo,
    required this.height,
    this.preview = false,
  });

  final _Phase phase;
  final int columns;

  /// Сколько точек в ТЕКУЩЕЙ вспышке; номер пробы и вспышки в серии.
  final int n, trial, flashNo;

  /// С 42-го: сейчас на поле приманка и насколько её цвет далёк от своего.
  final bool lure;
  final double lureSpread;

  /// Цвет приманок на 42-м — оранжевый, дальше он сходится к своему (до пола различимости).
  static const Color lureFar = Color(0xFFF97316);
  final double height;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      final side = math.max(0.0, math.min(320.0, math.min(c.maxWidth, height) - 16));
      final gap = math.min(3.0, side / columns / 8);
      final cell = (side - gap * (columns - 1)) / columns;
      final indices = List.generate(columns * columns, (i) => i)
        ..shuffle(math.Random(trial * 7919 + flashNo * 613 + n + (lure ? 104729 : 0)));
      final dots = phase == _Phase.flash
          ? {for (var i = 0; i < n; i++) indices[i]: i}
          : const <int, int>{};
      final color = lure ? Color.lerp(scheme.primary, lureFar, lureSpread)! : scheme.primary;
      return Center(
        child: SizedBox(
          key: preview
              ? const Key('quick-count-preview-dots')
              : phase == _Phase.flash
                  ? const Key('поле')
                  : const Key('quick-count-empty-grid'),
          width: side,
          height: side,
          child: Stack(children: [
            for (var i = 0; i < columns * columns; i++)
              Positioned(
                key: ValueKey('quick-count-cell-$i'),
                left: (i % columns) * (cell + gap),
                top: (i ~/ columns) * (cell + gap),
                child: SizedBox.square(
                  dimension: cell,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Center(
                      child: dots.containsKey(i) ? Container(
                        key: preview ? Key('quick-count-preview-dot-${dots[i]}')
                            : lure ? Key('чужая${dots[i]}') : Key('точка${dots[i]}'),
                        width: cell * .62,
                        height: cell * .62,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ) : null,
                    ),
                  ),
                ),
              ),
            if (phase == _Phase.hold)
              Positioned.fill(
                child: Center(
                  child: Icon(Icons.hourglass_empty, size: 36, color: scheme.outline),
                ),
              ),
          ]),
        ),
      );
    });
  }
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

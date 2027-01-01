import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/suite_switch.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/practice_run.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../span_hub/trail_seed.dart';
import '../span_hub/trail_checkpoint.dart';
import 'model.dart';

/// «ПРОСТРАНСТВЕННЫЙ РЯД» — экран на общем каркасе.
///
/// Показ ведёт таймер, ответ идёт тычками по клеткам В ОБРАТНОМ ПОРЯДКЕ. Служебных действий у
/// экрана почти нет, и это не упущение: подсказка, отмена и повтор показа врали бы прямо в замер
/// — спан меряется тем, докуда человек дошёл САМ до двух ошибок на одной длине.
enum Phase { ready, show, recall, done }
enum _SpanBeat { light, dim, recall, result }

class SpatialSpanScreen extends StatefulWidget {
  const SpatialSpanScreen({super.key, required this.state, this.random});

  final SharedState state;

  /// Случайность ряда. Проба подставляет семенную и знает порядок вспышек заранее.
  final math.Random? random;

  @override
  State<SpatialSpanScreen> createState() => _SpatialSpanScreenState();
}

class _SpatialSpanScreenState extends State<SpatialSpanScreen>
    with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(widget.state);
  SpanTrailCheckpoint? _trail;
  int? _seed;
  bool _trailLeaving = false;
  final _completedRows = <List<int>>[];
  late LevelLadder _ladder;

  /// «Пробный заход» (веб `practice_run`): партия, которая не записывается никуда.
  late final PracticeRun _practice = PracticeRun(widget.state);
  bool _ready = false;
  bool _settled = false;
  bool _counted = false;

  SpatialSpanGame? _game;
  Phase _phase = Phase.ready;

  /// Какая клетка горит прямо сейчас; −1 — ни одна.
  int _lit = -1;
  bool? _lastAnswer;
  GameTimer? _timer;
  final _attemptTime = GameAttemptTime();
  _SpanBeat? _beat;
  int? _due;
  int _flashIndex = 0;

  @override
  void initState() {
    super.initState();
    _trail = SpanTrailCheckpoint.capture(widget.state);
    _seed = spanTrailSeed();
    if (_trail != null) WidgetsBinding.instance.addObserver(this);
    _ladder = LevelLadder(gameId: 'spatial_span', store: SharedLevelStore(widget.state));
    _boot();
  }

  @override
  void dispose() {
    _leaveTrail();
    if (_trail != null) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  SpatialSpanGame _newGame() => SpatialSpanGame(
      level: _ladder.level,
      random: _seed != null ? math.Random(_seed) : widget.random);

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      _game = _newGame();
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (spatial-span.tsx:263;
    // отчёт Дениса 01.10.2026: «каждое упражнение надо вручную»). Один раз, после загрузки уровня.
    if (GamePreset.autostart && !_restoreTrail()) {
      _trail?.clear();
      _start();
    }
  }

  void _restart() {
    _timer?.cancel();
    _beat = null;
    _due = null;
    _trail?.clear();
    _completedRows.clear();
    _answerFeedback.clear();
    setState(() {
      _settled = false;
      _counted = false;
      LessonUsed.reset();
      _game = _newGame();
      _phase = Phase.ready;
      _lit = -1;
      _lastAnswer = null;
    });
  }

  void _start() {
    final g = _game!;
    // Пробный заход решается ДО первого стимула; в шаге зарядки его не бывает.
    _practice.decide(allowed: _trail == null && !GamePreset.isPreset);
    _attemptTime.restart();
    _show(g.params.startSpan);
  }

  void _saveTrail() {
    final g = _game;
    final due = _due;
    if (_trail == null || _trailLeaving || g == null ||
        _phase == Phase.ready || _phase == Phase.done) {
      return;
    }
    _trail!.write({
      'level': g.level, 'phase': _phase.name, 'beat': _beat?.name,
      'remaining': due == null ? null : math.max(0, due - gameNow()),
      'index': _flashIndex, 'completed': _completedRows, 'current': g.entered,
      'elapsed': _attemptTime.elapsedMs,
    });
  }

  void _leaveTrail() {
    if (_trail == null || _trailLeaving) return;
    _saveTrail();
    _trailLeaving = true;
    _timer?.cancel();
  }

  bool _restoreTrail() {
    final saved = _trail?.read();
    final seed = _seed;
    if (saved == null || seed == null || saved['level'] != _ladder.level) {
      return false;
    }
    try {
      final phase = Phase.values.byName(saved['phase'] as String);
      final name = saved['beat'] as String?;
      final beat = name == null ? null : _SpanBeat.values.byName(name);
      final remaining = saved['remaining'] as int?;
      final index = saved['index'] as int;
      final completed = [
        for (final row in saved['completed'] as List) (row as List).cast<int>().toList(),
      ];
      final current = (saved['current'] as List).cast<int>().toList();
      final replayed = SpatialSpanGame.restoreTrail(
        level: _ladder.level, seed: seed, completed: completed, current: current,
      );
      if (replayed == null || (beat == null) != (remaining == null)) return false;
      final (game: g, outcome: outcome) = replayed;
      final verdict = outcome == Tap.done || outcome == Tap.wrong;
      final maxWait = switch (beat) {
        _SpanBeat.light => g.params.tickMs,
        _SpanBeat.dim => g.params.flashMs,
        _SpanBeat.recall => g.params.holdMs,
        _SpanBeat.result => outcome == Tap.done ? 600 : 700,
        null => 0,
      };
      final valid = switch (phase) {
        Phase.show => current.isEmpty && (beat == _SpanBeat.light || beat == _SpanBeat.dim ||
            (beat == _SpanBeat.recall && g.params.holdMs > 0)),
        Phase.recall => verdict ? beat == _SpanBeat.result : beat == null,
        _ => false,
      };
      if (!valid || index < 0 || index > g.sequence.length ||
          (beat == _SpanBeat.dim && index == g.sequence.length) ||
          (remaining != null && (remaining < 0 || remaining > maxWait))) {
        return false;
      }
      g.recalling = phase == Phase.recall && !verdict;
      if (saved['lesson'] == true) LessonUsed.mark();
      _attemptTime.restart(elapsedMs: saved['elapsed'] as int? ?? 0);
      setState(() {
        _game = g;
        _phase = phase;
        _lit = beat == _SpanBeat.dim ? g.sequence[index] : -1;
        _lastAnswer = verdict ? outcome == Tap.done : null;
        _completedRows.addAll(completed);
      });
      if (beat != null) _schedule(beat, remaining!, index);
      return true;
    } on ArgumentError {
      return false;
    } on TypeError {
      return false;
    }
  }

  void _schedule(_SpanBeat beat, int ms, [int index = 0]) {
    _timer?.cancel();
    _beat = beat;
    _due = gameNow() + ms;
    _flashIndex = index;
    _timer = gameTimeout(Duration(milliseconds: ms), () {
      if (!mounted || _trailLeaving) return;
      _beat = null;
      _due = null;
      final g = _game!;
      switch (beat) {
        case _SpanBeat.light:
          if (index < g.sequence.length) {
            setState(() => _lit = g.sequence[index]);
            _schedule(_SpanBeat.dim, g.params.flashMs, index);
          } else if (g.params.holdMs > 0) {
            _schedule(_SpanBeat.recall, g.params.holdMs);
          } else {
            _openRecall();
          }
        case _SpanBeat.dim:
          setState(() => _lit = -1);
          _schedule(_SpanBeat.light, g.params.tickMs - g.params.flashMs, index + 1);
        case _SpanBeat.recall:
          _openRecall();
        case _SpanBeat.result:
          if (g.finished) {
            _finish();
          } else {
            if (_trail != null) _completedRows.add(List<int>.of(g.entered));
            _show(g.sequence.length + (_lastAnswer == true ? 1 : 0));
          }
      }
    });
    _saveTrail();
  }

  void _openRecall() {
    setState(() {
      _phase = Phase.recall;
      _game!.recalling = true;
    });
    _saveTrail();
  }

  /// Показ ряда: вспышка за вспышкой, затем задержка — и только потом ввод.
  void _show(int len) {
    final g = _game!;
    setState(() {
      g.deal(len);
      _phase = Phase.show;
      _lit = -1;
      _lastAnswer = null;
    });
    _schedule(_SpanBeat.light, g.params.tickMs);
  }

  void _tap(int cell) {
    if (_trailLeaving || isGameHeld()) return;
    final g = _game!;
    final result = g.tap(cell);
    if (result == Tap.ignored) return;
    setState(() {});
    final right = result == Tap.ok || result == Tap.done;
    unawaited(_answerFeedback.show('board', right ? 'board' : null, right: right));
    if (result == Tap.ok) {
      _saveTrail();
      return;
    }

    setState(() => _lastAnswer = result == Tap.done);
    _schedule(_SpanBeat.result, result == Tap.done ? 600 : 700);
  }

  Future<void> _finish() async {
    _trail?.clear();
    _attemptTime.stop();
    final g = _game!;
    setState(() {
      _phase = Phase.done;
      _lit = -1;
    });
    // ⚠️ ПРОБНЫЙ ЗАХОД РАЗБИРАЕТСЯ ПЕРВЫМ (веб `settlePracticeRun`): уровень не трогаем ни вверх, ни вниз.
    final practice = await _practice.settle();
    if (!identical(_game, g)) return;
    var counted = false;
    if (!practice) {
      counted = await _report(g);
    }
    if (mounted && identical(_game, g)) {
      setState(() {
        _counted = counted;
        _settled = true;
      });
    }
  }

  /// Итог партии — те же поля, что у веба (`spatial-span.tsx`): до 01.01.2027 он уходил
  /// пустым, и в статистике стояло «0 очков, 0 секунд» (399bc938).
  /// Шаг зарядки сверяет режим и сложность дословно — у него подпись ставит лестница.
  Future<bool> _report(SpatialSpanGame g) async {
    final score = math.max(0, g.span * 250 - g.totalErrors * 50);
    final mode = GamePreset.isPreset ? null : '${g.params.gridSize}x${g.params.gridSize}-backward';
    final difficulty = GamePreset.isPreset ? null : 'medium';
    final details = <String, Object?>{'level': g.level, 'span': g.span, 'grid': g.params.gridSize};
    if (g.passed) {
      return _ladder.win(
        score: score, timeSeconds: _attemptTime.seconds, errors: g.totalErrors,
        mode: mode, difficulty: difficulty, details: details,
        // Партия ВСЕГДА кончается двумя ошибками на последней длине: посчитай звёзды
        // по ним — и три звезды стали бы недостижимы. Остаются как были.
        stars: 3,
      );
    }
    await _ladder.fail(
      score: score, timeSeconds: _attemptTime.seconds, errors: g.totalErrors,
      mode: mode, difficulty: difficulty, details: details,
    );
    return false;
  }

  /// Заголовок один на экран и на разбор. Все подписи экрана — из общего с вебом словаря
  /// (`L.t`), теми же ключами, что зовёт веб-экран `app/games/spatial-span.tsx`: зашитый текст
  /// знал бы один язык из двенадцати (храповик `test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('spatialSpan');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachSpatialSpanPath')),
        DemoTrial(text: '', rule: L.t('teachSpanBackward')),
      ];

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final g = _game!;
    final home = showPersonalGameHome(_phase == Phase.ready);
    final sample = home
        ? SpatialSpanGame(level: g.level, random: math.Random(g.level * 113))
        : null;
    sample?.deal(g.params.startSpan);
    final shell = GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(key: const Key('показать-ряд'), onTap: _start) : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(gameId: 'spatial_span', level: _ladder.level, state: widget.state, calm: _phase == Phase.ready || _phase == Phase.done),
      title: _title,
      onLesson: () async {
        final lesson = openDemoLesson(context, title: _title, trials: _demoTrials());
        _saveTrail();
        await lesson;
      },
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('hud_span'), value: '${g.span}', icon: Icons.straighten),
        HudItem(
          label: L.t('hud_errors'),
          value: '${g.errorsAtLength}/2',
          icon: Icons.close,
        ),
      ],
      field: (context, h) => home
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                GameSetupLead.ranked(
                  slug: 'spatial-span',
                  icon: Icons.grid_on, ladder: _ladder,
                  preview: _Field(
                    key: ValueKey('spatial-span-setup-${g.level}'),
                    game: sample!,
                    phase: Phase.show,
                    lit: sample.sequence.first,
                    lastAnswer: null,
                    height: 146,
                    onTap: (_) {},
                    preview: true,
                  ),
                  onPick: (level) {
                    _ladder.selectForSetup(level);
                    _restart();
                  },
                ),
                Text(L.t('spatialSpanIntroDesc'), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text('${L.t('lengthLabel')}: ${g.params.startSpan}'),
                PracticeRunSwitch(controller: _practice),
                if (!GamePreset.flag('hubModePicked'))
                  SuiteSwitch(route: '/games/spatial-span', state: widget.state),
              ]),
            )
          : _phase == Phase.done
          ? SizedBox(height: h, child: _result(g))
          : AnswerMark(
              feedback: _answerFeedback,
              value: 'board',
              child: _Field(
                game: g,
                phase: _phase,
                lit: _lit,
                lastAnswer: _lastAnswer,
                height: h,
                onTap: _tap,
              ),
            ),
      auxRow: AuxBar(
        children: [
          AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
        ],
      ),
      toolbar: switch (_phase) {
        Phase.ready => home ? null : Padding(
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!GamePreset.isPreset) PracticeRunSwitch(controller: _practice),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('показать-ряд'),
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: Text(L.t('start')),
            ),
          ]),
        ),
        _ => null,
      },
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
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

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  /// Счёт — охват; непройденная ступень — «охват / планка ступени» дробью, как было на поле.
  /// «Дальше» — новая партия и сразу показ ряда (раньше кнопка вела на «Начать»).
  Widget _result(SpatialSpanGame g) {
    final span = '${L.t('hud_span')}: ${g.span}';
    return LevelResult.rankedRound(
      passed: g.passed,
      playedLevel: g.level,
      ladder: _ladder,
      countedWin: _counted,
      settled: _settled,
      personal: !_practice.used,
      score: g.passed ? span : '$span / ${g.params.startSpan}',
      details: PracticeRunSpent(controller: _practice),
      next: () {
        _restart();
        _start();
      },
    );
  }
}

/// Поле: сетка клеток и подпись, что сейчас делать. Всё внутри высоты, которую дал каркас.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.game,
    required this.phase,
    required this.lit,
    required this.lastAnswer,
    required this.height,
    required this.onTap,
    this.preview = false,
  });

  final SpatialSpanGame game;
  final Phase phase;
  final int lit;
  final bool? lastAnswer;
  final double height;
  final void Function(int) onTap;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final n = game.params.gridSize;
    // 🔴 ВЕРДИКТ ВИДЕН СРАЗУ. Первый вариант оставлял «Повтори…» и после ошибки — человек не
    // понимал, кончился ли ввод, и тыкал дальше в уже закрытый ряд. Нашла это проба.
    // Подписи собраны из ключей веб-экрана той же игры (`watchSequence`, `reproduceBackward`,
    // `hud_span`, `lengthLabel`): у каждого перевод на двенадцать языков уже есть. Непройденная
    // ступень показывает «охват / планка ступени» — дробью, склонять число в двенадцати языках нечем.
    final span = '${L.t('hud_span')}: ${game.span}';
    final note = phase == Phase.done
        ? (game.passed ? '${L.t('done')} $span' : '$span / ${game.params.startSpan}')
        : lastAnswer == false
        ? '${L.t('incorrect')} · ${L.t('retry')}'
        : lastAnswer == true
        ? L.t('hud_correct')
        : switch (phase) {
            Phase.ready => '$n×$n · ${L.t('lengthLabel')}: ${game.params.startSpan}',
            Phase.show => L.t('watchSequence'),
            _ => '${L.t('reproduceBackward')}: ${game.entered.length}/${game.expected.length}',
          };

    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 Доска считается от МЕНЬШЕЙ стороны поля, а не от окна: подпись и полоса счётчиков
        // окну неизвестны, и сетка вылезала бы ровно на их высоту.
        final side = preview
            ? math.min(c.maxWidth - 12, c.maxHeight - 12)
            : math.min(c.maxWidth - 24, height - 72).clamp(120.0, 520.0).toDouble();
        final cell = (side - (n - 1) * 6) / n;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!preview) Text(
              note,
              key: const Key('подсказка'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: lastAnswer == null
                    ? scheme.onSurfaceVariant
                    : lastAnswer!
                    ? scheme.primary
                    : scheme.error,
                fontWeight: lastAnswer == null ? FontWeight.normal : FontWeight.w700,
              ),
            ),
            if (!preview) const SizedBox(height: 10),
            SizedBox(
              width: side,
              height: side,
              child: Column(
                children: [
                  for (var row = 0; row < n; row++) ...[
                    if (row > 0) const SizedBox(height: 6),
                    Row(
                      children: [
                        for (var col = 0; col < n; col++) ...[
                          if (col > 0) const SizedBox(width: 6),
                          _Cell(
                            index: row * n + col,
                            size: cell,
                            lit: lit == row * n + col,
                            picked: game.entered.contains(row * n + col),
                            on: phase == Phase.recall,
                            onTap: onTap,
                            preview: preview,
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.index,
    required this.size,
    required this.lit,
    required this.picked,
    required this.on,
    required this.onTap,
    this.preview = false,
  });

  final int index;
  final double size;
  final bool lit;
  final bool picked;
  final bool on;
  final void Function(int) onTap;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        key: Key(preview ? 'spatial-span-setup-cell-$index' : 'клетка$index'),
        color: lit
            ? scheme.primary
            : picked
            ? scheme.secondaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: on ? () => onTap(index) : null,
          borderRadius: BorderRadius.circular(10),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

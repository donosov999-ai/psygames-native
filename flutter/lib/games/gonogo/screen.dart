import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

import '../../shell/tap_latency.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail_phase_timer.dart';
import 'model.dart';
import 'trail_replay.dart';

/// «Жми и держись» (go/no-go) на Flutter.
///
/// ⚠️ ОТВЕТ — НАЖАТИЕ ПО САМОМУ ПОЛЮ, а не по кнопке снизу. Так сделано в веб-версии
/// и так требует приёмка раздела: у пробы на торможение рука должна лететь к стимулу,
/// а не к отдельной кнопке — иначе меряется ещё и путь пальца.
enum GoNoGoPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных проб, как в веб-версии.
const double gonogoPassAccuracy = 0.8;

/// Партия начинается сама (флаг сборки AUTOSTART) — нужен замеру отклика.
const bool gonogoAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза перед первой пробой, мс — как в веб-версии.
const int gonogoFirstDelayMs = 800;

class GoNoGoScreen extends StatefulWidget {
  const GoNoGoScreen({super.key, required this.state, this.clock, this.rnd});

  final SharedState state;

  /// Часы для замеров и проб. Не заданы — настоящие.
  final int Function()? clock;

  /// Случайность. Не задана — настоящая; пробе нужна заданная.
  final Random? rnd;

  @override
  State<GoNoGoScreen> createState() => _GoNoGoScreenState();
}

class _GoNoGoScreenState extends State<GoNoGoScreen> {
  late final _answerFeedback = AnswerFeedback(
    widget.state, adapter: const InlineAnswerFeedbackAdapter(),
  );
  late LevelLadder _ladder;
  GoNoGoGame? _game;
  GoNoGoPhase _phase = GoNoGoPhase.ready;
  GoNoGoOutcome? _flash;
  late final TrailPhaseTimer<GoNoGoStage> _timer;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'go_no_go', store: SharedLevelStore(widget.state));
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == GoNoGoPhase.playing && !_finishing,
      capture: (phase, remaining) =>
          snapshotGoNoGo(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
      advance: (stage) {
        switch (stage) {
          case GoNoGoStage.firstDelay || GoNoGoStage.gap:
            _nextTrial();
          case GoNoGoStage.window:
            _closeWindow();
        }
      },
    );
    _boot();
  }

  @override
  void dispose() {
    _timer.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (gonogoAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restoreGoNoGo(raw, _ladder.level, gonogoFirstDelayMs, widget.clock ?? gameNow);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = GoNoGoPhase.playing;
      _flash = saved.flash;
    });
    _timer.arm(saved.stage, saved.remainingMs);
    return true;
  }

  /// Лестница поднялась этой партией — кнопка ведёт на новый уровень и сразу его начинает, как
  /// «Дальше» у Струпа и `nextNow` веба. «Ещё раз» после победы читалось как повтор (отзыв ec36e399).
  void _reset() {
    _timer.reset();
    _finishing = false;
    final level = _ladder.level;
    _game = GoNoGoGame(
      level: level,
      nowMs: widget.clock ?? gameNow,
      rnd: widget.rnd,
      schedule: _timer.tracking
          ? goNoGoSchedule(GoNoGoLevel.of(level), widget.rnd ?? Random())
          : null,
    );
    _phase = GoNoGoPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = GoNoGoPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _timer.arm(GoNoGoStage.firstDelay, gonogoFirstDelayMs);
  }

  /// Примеры разбора: оба вида стимула — и рисует их виджет самой игры.
  List<DemoTrial> _demoTrials() => [
        for (final stim in GoNoGoStim.values)
          DemoTrial(
            text: '',
            art: GoNoGoStimulus(stim: stim),
            answer: gonogoShouldPress(stim) ? L.t('demoPress') : L.t('demoHold'),
            ruleKey: 'goNoGoDesc',
          ),
      ];

  void _nextTrial() {
    if (!mounted || _phase != GoNoGoPhase.playing) return;
    final g = _game!;
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() => _flash = null);
    measureStimulusFrame('Flutter/GoNoGo');
    _timer.arm(GoNoGoStage.window, g.params.windowMs);
  }

  void _closeWindow() {
    final g = _game!;
    final outcome = g.closeTrial();
    // A hit/false alarm was already announced on the tap (including before
    // restore). Only an actual missed response plays a new cue here.
    if (outcome == GoNoGoOutcome.miss) {
      unawaited(_answerFeedback.show('answer', null, right: false));
    }
    setState(() {
      _flash = outcome == GoNoGoOutcome.correctRejection ? null : outcome;
    });
    _timer.arm(GoNoGoStage.gap, g.itiMs);
  }

  void _respond() {
    final g = _game;
    if (g == null || !_timer.accepts(GoNoGoStage.window)) return;
    final outcome = g.respond();
    if (outcome == null) return;
    final right = outcome == GoNoGoOutcome.hit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _timer.persist();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer.reset();
    final passed = g.accuracy >= gonogoPassAccuracy;
    final details = {
      'level': g.level,
      'hits': g.hits,
      'misses': g.misses,
      'falseAlarms': g.falseAlarms,
      'correctRej': g.correctRejections,
      'accuracy': (g.accuracy * 100).round(),
      'avgRT': g.meanRtMs ?? 0,
      'n_trials': g.total,
      'nogo_rate': nogoProb,
      'window_ms': g.params.windowMs,
      'iti_min_ms': g.params.itiMinMs,
      'iti_jitter_ms': g.params.itiJitterMs,
    };
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «тапни гласную», потом итог.
    // Повторной сдачи партии нажатием нет: последняя проба закрыта, `respond()` даёт null.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.oddletter, color: const Color(0xFF11998E),
          win: _timer.tracking
              ? () => _ladder.win(score: g.score, errors: g.misses + g.falseAlarms,
                  timeSeconds: g.elapsedSeconds.ceil(), details: details)
              : null);
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      if (_timer.tracking) {
        await _ladder.fail(score: g.score, errors: g.misses + g.falseAlarms,
            timeSeconds: g.elapsedSeconds.ceil(), details: details);
      } else {
        await _ladder.fail();
      }
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = GoNoGoPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == GoNoGoPhase.ready);
    return _timer.withDepartureSave(GameShell(
      attentionPlayfield: _phase == GoNoGoPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Тексты — из общего словаря (L.t), а не зашиты: экран обязан говорить на всех
      // двенадцати языках приложения. Ключи те же, что зовёт веб-версия этой игры.
      title: L.t('goNoGo'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.numbers),
        HudItem(label: L.t('hud_correct'), value: '${g.hits + g.correctRejections}', icon: Icons.check),
        HudItem(label: L.t('reaction'), value: '${g.meanRtMs ?? 0}', icon: Icons.bolt),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(context, title: L.t('goNoGo'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/go-no-go', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (index, stimulus) in GoNoGoStim.values.indexed) ...[
                if (index != 0) const SizedBox(width: 20),
                GoNoGoStimulus(stim: stimulus, preview: true),
              ],
            ]),
          ),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        boss: _boss,
        height: h,
        onStart: _start,
        onAgain: () {
          setState(() {
            _ladder.selectForSetup(g.level);
            _reset();
          });
          _start();
        },
        onContinue: () {
          setState(_reset);
          _start();
        },
        onTap: _respond,
      ),
        ),
    ));
  }
}

/// Цвета стимула: зелёный круг — жми, красный квадрат — держись.
/// ⚠️ ФОРМА, А НЕ ТОЛЬКО ЦВЕТ: при дальтонизме одна заливка неразличима, и проба
/// мерила бы зрение вместо торможения.
const Color _goColor = Color(0xFF22C55E);
const Color _nogoColor = Color(0xFFEF4444);

/// 🔴 СТИМУЛ ОТДЕЛЬНЫМ ВИДЖЕТОМ — ЧТОБЫ РАЗБОР ПОКАЗЫВАЛ ТО ЖЕ САМОЕ.
///
/// Нарисовать в разборе «такой же зелёный круг» значило бы завести вторую
/// правду о виде стимула: форма здесь несёт смысл (круг ≠ квадрат), и разойдись
/// они — человек учился бы различать не то.
class GoNoGoStimulus extends StatelessWidget {
  const GoNoGoStimulus({super.key, required this.stim, this.preview = false});

  final GoNoGoStim stim;
  final bool preview;

  @override
  Widget build(BuildContext context) => switch (stim) {
        GoNoGoStim.go => Container(
            key: Key(preview ? 'setup-gonogo-go' : 'gonogo-go'),
            width: 140,
            height: 140,
            decoration: const BoxDecoration(color: _goColor, shape: BoxShape.circle),
          ),
        GoNoGoStim.nogo => Container(
            key: Key(preview ? 'setup-gonogo-nogo' : 'gonogo-nogo'),
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: _nogoColor,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
      };
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.flash,
    required this.passed,
    required this.counted,
    required this.ladder,
    this.setupLead,
    required this.boss,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
    required this.onTap,
  });

  final GoNoGoGame game;
  final GoNoGoPhase phase;
  final GoNoGoOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;

  /// Высота поля приходит числом от каркаса.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case GoNoGoPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('goNoGoDesc'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              // Тот же ключ и тот же вид строки, что на настройке веб-версии.
              L.t('goNoGoLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{p}', '${(nogoProb * 100).round()}')
                  .replaceAll('{w}', (game.params.windowMs / 1000).toStringAsFixed(1)),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case GoNoGoPhase.done:
        return SizedBox(
          height: height,
          child: attentionRoundResult(
            ladder: ladder,
            played: game.level,
            passed: passed,
            counted: counted,
            nextLevelKey: const Key('level-next'),
            retry: onAgain,
            playOn: onContinue,
            details: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Четыре исхода порознь: попадание, удержание, пропуск, ложная тревога.
                  Text(
                    '${L.t('hud_correct')}: ${game.hits} · ${L.t('hud_held')}: ${game.correctRejections}',
                  ),
                  Text(
                    '${L.t('hud_missed')}: ${game.misses} · ${L.t('hud_errors')}: ${game.falseAlarms}',
                  ),
                  Text(
                    game.meanRtMs == null
                        ? '${L.t('meanReaction')}: —'
                        : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case GoNoGoPhase.playing:
        final s = game.stimulus;
        return TapLatency(
          where: 'Flutter/GoNoGo',
          child: GestureDetector(
            key: const Key('gonogo-field'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 180,
                    child: Center(
                      // Между пробами поле пустое: пауза — часть темпа, а не простой.
                      child: s == null ? const SizedBox.shrink() : GoNoGoStimulus(stim: s),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(L.t('goNoGoHint'), key: const Key('gonogo-tap-hint'), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 28,
                    child: switch (flash) {
                      GoNoGoOutcome.hit => const InlineAnswerCue(right: true, key: Key('gonogo-hit')),
                      GoNoGoOutcome.falseAlarm =>
                        const InlineAnswerCue(right: false, key: Key('gonogo-false-alarm')),
                      GoNoGoOutcome.miss => const InlineAnswerCue(right: false, missed: true, key: Key('gonogo-miss')),
                      _ => const SizedBox.shrink(),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
    }
  }
}

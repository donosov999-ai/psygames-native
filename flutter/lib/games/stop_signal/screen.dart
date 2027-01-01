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
import '../../shell/attention_controls.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail_phase_timer.dart';
import 'model.dart';
import 'strings.dart';
import 'trail_replay.dart';

/// «Стоп-сигнал» на Flutter.
///
/// 🔴 ЛЕСТНИЦА ЗАДЕРЖКИ ОБЩАЯ С ВЕБ-ВЕРСИЕЙ: и ступень, и окно проб лежат под тем
/// же ключом `psygames_stop_signal_ladder`. Заведи свой ключ — у человека станет
/// две лестницы с разными точками схождения, и SSRT в истории будет считаться то
/// по одной, то по другой.
///
/// Ответ — нажатие по полю или постоянной кнопке, как в веб-версии.
enum StopSignalPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных проб, как в веб-версии.
const double stopSignalPassAccuracy = 0.8;

/// Партия начинается сама (флаг сборки AUTOSTART) — нужен замеру отклика.
const bool stopSignalAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза на отклик после закрытия пробы, мс.
const int stopSignalFeedbackMs = 300;

class StopSignalScreen extends StatefulWidget {
  const StopSignalScreen({super.key, required this.state, this.clock, this.rnd});

  final SharedState state;
  final int Function()? clock;
  final Random? rnd;

  @override
  State<StopSignalScreen> createState() => _StopSignalScreenState();
}

class _StopSignalScreenState extends State<StopSignalScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  StopSignalGame? _game;
  StopSignalPhase _phase = StopSignalPhase.ready;
  StopOutcome? _flash;
  late final TrailPhaseTimer<StopSignalStage> _timer;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  /// Накопленное окно проб и ступень — общие с веб-версией.
  LadderState _state = emptyLadder;
  SsrtEstimate? _estimate;
  StopSignalStrings? _text;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'stop_signal', store: SharedLevelStore(widget.state));
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == StopSignalPhase.playing && !_finishing,
      capture: (phase, remaining) =>
          snapshotStopSignal(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
      advance: _advanceStage,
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
    final text = await StopSignalStrings.load();
    if (!mounted) return;
    setState(() {
      _text = text;
      _state = _timer.tracking ? emptyLadder : parseLadder(widget.state.get(ladderKey));
      _estimate = estimateSsrt(_state.trials);
      _reset();
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (stopSignalAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restoreStopSignal(raw, _ladder.level, stopSignalFeedbackMs, widget.clock ?? gameNow);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = StopSignalPhase.playing;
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
    _game = StopSignalGame(
      level: level,
      startSsd: _timer.tracking ? ssdStartMs : _state.ssdMs,
      nowMs: widget.clock ?? gameNow,
      rnd: widget.rnd,
      schedule: _timer.tracking
          ? stopSignalSchedule(StopSignalLevel.of(level), widget.rnd ?? Random())
          : null,
    );
    _phase = StopSignalPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = StopSignalPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _nextTrial();
  }

  void _nextTrial() {
    final g = _game!;
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() => _flash = null);
    _timer.arm(StopSignalStage.fixation, g.fixationMs);
  }

  void _advanceStage(StopSignalStage stage) {
    final g = _game!;
    switch (stage) {
      case StopSignalStage.fixation:
        setState(g.showGo);
        measureStimulusFrame('Flutter/StopSignal');
        if (g.isStopTrial) {
          _timer.arm(StopSignalStage.beforeStop, g.trialSsd);
        } else {
          _timer.arm(StopSignalStage.response, g.params.goWindowMs);
        }
      case StopSignalStage.beforeStop:
        setState(g.showStop);
        _timer.arm(
          StopSignalStage.response,
          max(0, g.params.goWindowMs - g.trialSsd - _timer.latenessMs),
        );
      case StopSignalStage.response:
        _after(g.closeTrial());
      case StopSignalStage.feedback:
        _nextTrial();
    }
  }

  void _press() {
    final g = _game;
    if (g == null ||
        !(_timer.accepts(StopSignalStage.beforeStop) || _timer.accepts(StopSignalStage.response))) {
      return;
    }
    final outcome = g.press();
    if (outcome == null) return;
    _after(outcome);
  }

  void _after(StopOutcome outcome) {
    final right = outcome == StopOutcome.go || outcome == StopOutcome.inhibited;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _timer.arm(StopSignalStage.feedback, stopSignalFeedbackMs + _game!.params.interTrialMs);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer.reset();
    // Authored trail tasks have their own attempt state. They must not move
    // the adaptive SSD or contaminate the personal measurement history.
    final pool = appendTrials(_timer.tracking ? const [] : _state.trials, g.runTrials);
    final next = LadderState(ssdMs: g.ssdMs, trials: pool);
    final passed = g.accuracy >= stopSignalPassAccuracy;
    final estimate = estimateSsrt(pool);
    final seconds = g.elapsedSeconds.ceil();
    final errors = g.misses + g.failedStops;
    final details = {
      'level': g.level,
      'hits': g.hits,
      'correct_stops': g.inhibited,
      'n_trials': g.runTrials.length,
      'mean_rt': g.meanGoRtMs ?? 0,
      'accuracy': (g.accuracy * 100).round(),
      'ssd_ms': g.ssdMs,
      'window_ms': g.params.goWindowMs,
      'stop_probability': g.params.stopProbability,
      'ssrt_ms': estimate.ssrtMs,
      'pool_trials': pool.length,
    };
    // Окно стоп-проб пишется ДО боя: уйдёт человек с экрана посреди боя — пробы партии
    // всё равно долиты в общий с вебом ключ.
    if (!_timer.tracking) unawaited(widget.state.set(ladderKey, serializeLadder(next)));
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    // Повторной сдачи партии нажатием здесь нет: `press()` после ответа возвращает null.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.gonogo, color: const Color(0xFFEE0979),
          win: _timer.tracking
              ? () => _ladder.win(score: g.score, errors: errors, timeSeconds: seconds, details: details)
              : null);
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      if (_timer.tracking) {
        await _ladder.fail(score: g.score, errors: errors, timeSeconds: seconds, details: details);
      } else {
        await _ladder.fail();
      }
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _state = next;
      _estimate = estimate;
      _phase = StopSignalPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  /// Примеры разбора: обычная проба GO и стоп-проба. Ответ во второй —
  /// «не нажимать», хотя движение уже началось: в этом и упражнение.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(
          text: '',
          art: const StopSignalStimulus(stop: false),
          answer: L.t('demoPress'),
          ruleKey: 'stopSignalDesc',
        ),
        DemoTrial(
          text: '',
          art: const StopSignalStimulus(stop: true),
          answer: L.t('demoHold'),
          ruleKey: 'stopSignalDesc',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final g = _game;
    final text = _text;
    if (g == null || text == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final home = showPersonalGameHome(_phase == StopSignalPhase.ready);
    return _timer.withDepartureSave(GameShell(
      attentionPlayfield: _phase == StopSignalPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('stopSignal'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.numbers),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        HudItem(label: L.t('hud_held'), value: '${g.inhibited}', icon: Icons.pan_tool_outlined),
      ],
      onLesson: () => openDemoLesson(context, title: L.t('stopSignal'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        text: text,
        estimate: _estimate,
        pool: _state,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/stop-signal', state: widget.state, ladder: _ladder,
          preview: const FittedBox(
            fit: BoxFit.scaleDown,
            child: StopSignalStimulus(stop: true, preview: true),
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
        onPress: _press,
      ),
        ),
      toolbar: _phase == StopSignalPhase.playing
          ? AttentionActionRow(children: [
              AttentionAction(
                buttonKey: const Key('stopsignal-response'),
                // Не отключать при STOP: нажатие должно считаться срывом.
                onPressed: _press,
                icon: Icons.arrow_forward,
                label: L.t('demoPress'),
                latency: 'Flutter/StopSignal',
              ),
            ])
          : null,
    ));
  }
}

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFEF4444);
const Color _stopRed = Color(0xFFDC2626);

/// Текст причины, по которой числа нет. Ключи те же, что у веб-версии.
String _doubtText(StopSignalStrings text, SsrtEstimate est) {
  switch (est.doubt) {
    case SsrtDoubt.noStopTrials:
    case SsrtDoubt.noGoResponses:
      return text.t('doubtNoData');
    case SsrtDoubt.tooFewStopTrials:
      return text.fill('doubtFewStops', {'have': est.stopTrials, 'need': minStopTrials});
    case SsrtDoubt.pRespondOffTarget:
      return text.fill('doubtOffTarget', {'pct': (est.pInhibit * 100).round()});
    case SsrtDoubt.raceModelViolated:
      return text.t('doubtRaceViolated');
    case SsrtDoubt.tooManyOmissions:
      return text.fill('doubtOmissions', {
        'pct': est.goTrials == 0 ? 0 : (est.goOmissions / est.goTrials * 100).round(),
      });
    case null:
      return '';
  }
}

/// 🔴 СТИМУЛ ОТДЕЛЬНЫМ ВИДЖЕТОМ — ЧТОБЫ РАЗБОР ПОКАЗЫВАЛ ТО ЖЕ САМОЕ.
///
/// Стоп-сигнал приходит ПОВЕРХ уже показанного GO: движение надо не «не начать»,
/// а ОТМЕНИТЬ начатое — в этом вся разница со «жми и держись». Разбор со своей
/// картинкой мог бы показать их рядом, и тогда объяснялась бы другая задача.
class StopSignalStimulus extends StatelessWidget {
  const StopSignalStimulus({super.key, required this.stop, this.preview = false});

  /// true — кадр со знаком «стоп», false — кадр с GO.
  final bool stop;
  final bool preview;

  @override
  Widget build(BuildContext context) => stop
      ? Container(
          key: Key(preview ? 'setup-stopsignal-stop' : 'stopsignal-stop'),
          width: 150,
          height: 150,
          decoration: const BoxDecoration(color: _stopRed, shape: BoxShape.circle),
          child: const Icon(Icons.pan_tool, size: 72, color: Colors.white),
        )
      : Icon(Icons.arrow_forward,
          key: Key(preview ? 'setup-stopsignal-go' : 'stopsignal-go'),
          size: 96,
          color: Theme.of(context).colorScheme.primary);
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.text,
    required this.estimate,
    required this.pool,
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
    required this.onPress,
  });

  final StopSignalGame game;
  final StopSignalStrings text;
  final SsrtEstimate? estimate;
  final LadderState pool;
  final StopSignalPhase phase;
  final StopOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;
  final VoidCallback onPress;

  Widget _ssrtBlock(BuildContext context) {
    final est = estimate;
    if (est == null) return const SizedBox.shrink();
    final small = Theme.of(context).textTheme.bodySmall;
    if (est.trustworthy && est.ssrtMs != null) {
      return Column(
        children: [
          Text('${text.t('ssrtLabel')}: ${est.ssrtMs} ${L.t('msShort')}',
              key: const Key('stopsignal-ssrt'),
              style: Theme.of(context).textTheme.titleMedium),
          Text(text.fill('poolLabel', {'n': pool.trials.length, 'stop': est.stopTrials}), style: small),
        ],
      );
    }
    return Column(
      children: [
        // 🔴 Вместо правдоподобного числа — причина, по которой числа нет.
        Text(text.t('ssrtUnsure'), key: const Key('stopsignal-no-ssrt'), textAlign: TextAlign.center),
        Text(_doubtText(text, est), style: small, textAlign: TextAlign.center),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case StopSignalPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(text.t('raceHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              text.fill('lvlParams', {
                'n': game.trialsTotal,
                'p': (stopProb * 100).round(),
                'w': (game.params.goWindowMs / 1000).toStringAsFixed(1),
                'f': (game.params.fixMinMs / 1000).toStringAsFixed(1),
              }),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            // Ступень лестницы видна ДО партии и спрятана во время неё.
            Text('${text.t('ssdLabel')}: ${game.ssdMs} ${L.t('msShort')}',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            _ssrtBlock(context),
          ],
        );
      case StopSignalPhase.done:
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
                  Text(
                    '${L.t('hud_correct')}: ${game.hits} · ${L.t('hud_held')}: ${game.inhibited}',
                  ),
                  Text(
                    '${L.t('hud_missed')}: ${game.misses} · ${L.t('hud_errors')}: ${game.failedStops}',
                  ),
                  Text(
                    game.meanGoRtMs == null
                        ? '${text.t('goRtLabel')}: —'
                        : '${text.t('goRtLabel')}: ${game.meanGoRtMs} ${L.t('msShort')}',
                  ),
                  const SizedBox(height: 12),
                  _ssrtBlock(context),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case StopSignalPhase.playing:
        return TapLatency(
          where: 'Flutter/StopSignal',
          child: GestureDetector(
            key: const Key('stopsignal-field'),
            behavior: HitTestBehavior.opaque,
            onTap: onPress,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: SizedBox(
                      height: 200,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: !game.goShown
                              // Пауза фиксации: крестик, куда смотреть.
                              ? const Text('+', style: TextStyle(fontSize: 44))
                              // Знак «стоп» приходит ПОВЕРХ GO: движение отменяют.
                              : StopSignalStimulus(stop: game.stopShown),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(text.t('ssdHidden'),
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 28,
                    child: switch (flash) {
                      StopOutcome.go => const Icon(Icons.check_circle, color: _good, key: Key('stopsignal-hit')),
                      StopOutcome.inhibited =>
                        const Icon(Icons.verified, color: _good, key: Key('stopsignal-inhibited')),
                      StopOutcome.failedStop =>
                        const Icon(Icons.cancel, color: _bad, key: Key('stopsignal-failed')),
                      StopOutcome.goMiss => const Icon(Icons.timer_off, color: _bad, key: Key('stopsignal-miss')),
                      null => const SizedBox.shrink(),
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

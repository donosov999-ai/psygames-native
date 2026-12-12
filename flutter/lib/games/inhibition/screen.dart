/// «Торможение» — одиннадцатый экран раздела «Конфликт внимания» на Flutter.
///
/// 🔴 ДВЕ ПАРАДИГМЫ РАЗНО УСТРОЕНЫ ВО ВРЕМЕНИ, и это главное при переезде.
/// В Go/No-Go стимул показывается СРАЗУ, и отсчёт идёт от него. В стоп-сигнальной
/// пробе сперва пауза со случайной длиной (600…1000 мс), потом «жми», и только
/// потом — если проба стоп-сигнальная — через SSD приходит «стоп». Считать время
/// от начала пробы нельзя ни там, ни там: в одном случае в него попала бы пауза,
/// в другом — задержка сигнала.
library;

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
import '../../shell/level_ladder.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

import '../../shell/tap_latency.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail_phase_timer.dart';
import 'model.dart';
import 'trail_replay.dart';

enum InhibitionPhase { ready, playing, done }

/// Пауза после ответа и между пробами, мс. Числа из веб-версии.
const int inhibitionFeedbackMs = 500;
const int inhibitionGngGapMinMs = 500;
const int inhibitionGngGapSpreadMs = 300;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool inhibitionAutostart = bool.fromEnvironment('AUTOSTART');

/// Парадигма из адреса — как веб (`params.mode`: `go_no_go` | `stop_signal` | `mixed`, иное — как было).
/// Без параметра — [fallback]. Шаг зарядки и ссылка из набора «Торможение» задают режим этим же именем.
SubMode inhibitionModeFor(SubMode fallback) => switch (GamePreset.str('mode')) {
      'go_no_go' => SubMode.goNoGo,
      'stop_signal' => SubMode.stopSignal,
      'mixed' => SubMode.mixed,
      _ => fallback,
    };

class InhibitionScreen extends StatefulWidget {
  const InhibitionScreen({super.key, required this.state, this.mode = SubMode.goNoGo, this.clock, this.rnd});

  final SharedState state;

  /// Парадигма. Режим меняет ПРАВИЛО игры, а не сложность.
  final SubMode mode;
  final int Function()? clock;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  @override
  State<InhibitionScreen> createState() => _InhibitionScreenState();
}

class _InhibitionScreenState extends State<InhibitionScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  InhibitionGame? _game;
  InhibitionPhase _phase = InhibitionPhase.ready;
  InhibitionOutcome? _flash;
  late final TrailPhaseTimer<InhibitionStage> _timer;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было
  late SubMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = inhibitionModeFor(widget.mode);
    _ladder = LevelLadder(gameId: 'inhibition', store: SharedLevelStore(widget.state), maxLevel: inhibitionMaxLevel);
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == InhibitionPhase.playing && !_finishing,
      capture: (phase, remaining) =>
          snapshotInhibition(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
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
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (inhibitionAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restoreInhibition(
      raw, _ladder.level, _mode, inhibitionFeedbackMs, widget.clock ?? gameNow,
    );
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = InhibitionPhase.playing;
      _flash = saved.flash;
    });
    _timer.arm(saved.stage, saved.remainingMs);
    return true;
  }

  /// Лестница поднялась этой партией — кнопка ведёт на новый уровень и сразу его начинает, как
  /// «Дальше» у Струпа и `nextNow` веба. «Ещё раз» после победы читалось как повтор (отзыв ec36e399).
  /// Выбор парадигмы — только до начала партии (веб `setSubMode`): режим меняет ПРАВИЛО игры.
  void _pickMode(SubMode m) {
    if (_phase != InhibitionPhase.ready || m == _mode) return;
    setState(() {
      _mode = m;
      _reset();
    });
  }

  void _reset() {
    _timer.reset();
    _finishing = false;
    final level = _ladder.level;
    _game = InhibitionGame(
      level: level,
      mode: _mode,
      rnd: widget.rnd,
      nowMs: widget.clock ?? gameNow,
      schedule: _timer.tracking
          ? inhibitionSchedule(InhibitionLevel.of(level), _mode, widget.rnd ?? Random())
          : null,
    );
    _phase = InhibitionPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    _game!.begin();
    setState(() {
      _phase = InhibitionPhase.playing;
      _flash = null;
    });
    _nextTrial();
  }

  void _nextTrial() {
    final g = _game!;
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() => _flash = null);
    if (g.kind == TrialKind.gng) {
      // Стимул уже на экране: отсчёт пошёл в nextTrial().
      measureStimulusFrame('Flutter/Inhibition');
      _timer.arm(InhibitionStage.response, g.params.goWindowMs);
      return;
    }
    _timer.arm(InhibitionStage.fixation, g.fixationMs());
  }

  void _advanceStage(InhibitionStage stage) {
    final g = _game!;
    switch (stage) {
      case InhibitionStage.fixation:
        setState(g.showSsGo);
        measureStimulusFrame('Flutter/Inhibition');
        if (g.isStopTrial) {
          _timer.arm(InhibitionStage.beforeStop, g.params.ssdMs);
        } else {
          _timer.arm(InhibitionStage.response, g.params.goWindowMs);
        }
      case InhibitionStage.beforeStop:
        setState(g.showSsStop);
        _timer.arm(
          InhibitionStage.response,
          max(0, g.params.goWindowMs - g.params.ssdMs - _timer.latenessMs),
        );
      case InhibitionStage.response:
        _after(g.timeout());
      case InhibitionStage.feedback:
        _nextTrial();
    }
  }

  void _press() {
    if (!_timer.accepts(InhibitionStage.beforeStop) &&
        !_timer.accepts(InhibitionStage.response)) {
      return;
    }
    _after(_game!.press());
  }

  void _after(InhibitionOutcome? outcome) {
    if (outcome == null) return;
    final right = outcome == InhibitionOutcome.hit || outcome == InhibitionOutcome.correctReject;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    final g = _game!;
    setState(() {
      _flash = outcome;
      // Стимул гаснет вместе с ответом: круг, висящий всю паузу, читается как
      // «всё ещё жми», и границы проб пропадают.
      g.clearStimulus();
    });
    // Пауза между пробами: у Go/No-Go со случайной добавкой, как в веб-версии —
    // ровная пауза учила бы жать по счёту.
    final gap = g.kind == TrialKind.gng ? g.gngGapMs() : inhibitionFeedbackMs;
    _timer.arm(InhibitionStage.feedback, gap);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer.reset();
    final passed = g.accuracy >= inhibitionPassAccuracy;
    final seconds = g.elapsedSeconds.round();
    final errors = g.falseAlarms + g.misses;
    final details = _timer.tracking ? {
      'level': g.level,
      ...g.params.condition,
      'submode': g.mode.name,
      'inhibition_commission': g.inhibitionCommission,
      'misses': g.misses,
      'correctRej': g.correctRejections,
      'avgRT': g.meanRtMs ?? 0,
      'ssd_ms': g.params.ssdMs,
    } : null;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    // Повторной сдачи партии нажатием нет: `press()` после закрытой пробы возвращает null.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.gonogo,
          color: const Color(0xFF11998E),
          win: () => _ladder.win(score: g.score, timeSeconds: seconds, errors: errors, mode: _mode.name, details: details));
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail(score: g.score, timeSeconds: seconds, errors: errors, mode: _mode.name, details: details);
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = InhibitionPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  /// Примеры разбора — по ПОДРЕЖИМУ, а не все четыре подряд: человек играет
  /// либо «жми и держись», либо стоп-сигнал, либо их смесь, и показывать ему
  /// чужой стимул значит объяснять не ту задачу.
  List<DemoTrial> _demoTrials() {
    final mode = _mode;
    final rule = switch (mode) {
      SubMode.goNoGo => L.t('inhibitionGngHint'),
      SubMode.stopSignal => L.t('inhibitionSsHint'),
      SubMode.mixed => L.t('inhibitionMixedHint'),
    };
    return [
      if (mode != SubMode.stopSignal) ...[
        DemoTrial(
          text: '',
          art: const InhibitionStimulus.fixed(gng: GngStim.go),
          answer: L.t('demoPress'),
          rule: rule,
        ),
        DemoTrial(
          text: '',
          art: const InhibitionStimulus.fixed(gng: GngStim.nogo),
          answer: L.t('demoHold'),
          rule: rule,
        ),
      ],
      if (mode != SubMode.goNoGo) ...[
        DemoTrial(
          text: '',
          art: const InhibitionStimulus.fixed(ss: SsSignal.go),
          answer: L.t('demoPress'),
          rule: rule,
        ),
        DemoTrial(
          text: '',
          art: const InhibitionStimulus.fixed(ss: SsSignal.stop),
          answer: L.t('demoHold'),
          rule: rule,
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == InhibitionPhase.ready);
    return _timer.withDepartureSave(GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('inhibition'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        // Удержанные — вторая половина точности, и без неё счётчик врал бы:
        // «ничего не нажал» в этой игре тоже бывает верным ответом.
        HudItem(label: L.t('hud_held'), value: '${g.correctRejections}', icon: Icons.pan_tool_outlined),
      ],
      onLesson: () => openDemoLesson(context, title: L.t('inhibition'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        mode: _mode,
        onMode: _pickMode,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/inhibition', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: _mode == SubMode.mixed
                ? const Row(mainAxisSize: MainAxisSize.min, children: [
                    InhibitionStimulus.fixed(gng: GngStim.go, preview: true),
                    SizedBox(width: 14),
                    InhibitionStimulus.fixed(ss: SsSignal.stop, preview: true),
                  ])
                : _mode == SubMode.goNoGo
                    ? const InhibitionStimulus.fixed(gng: GngStim.go, preview: true)
                    : const InhibitionStimulus.fixed(ss: SsSignal.stop, preview: true),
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
      ),
        ),
      toolbar: _phase == InhibitionPhase.playing ? _GoButton(onTap: _press) : null,
    ));
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.mode,
    required this.onMode,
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
  });

  final InhibitionGame game;
  final SubMode mode;
  final ValueChanged<SubMode> onMode;
  final InhibitionPhase phase;
  final InhibitionOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;

  String get _hint => switch (mode) {
        SubMode.goNoGo => L.t('inhibitionGngHint'),
        SubMode.stopSignal => L.t('inhibitionSsHint'),
        SubMode.mixed => L.t('inhibitionMixedHint'),
      };

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case InhibitionPhase.ready:
        final p = game.params;
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            // Парадигма — выбором, как в вебе (`setSubMode`): без него «Торможение» всегда шло как Go/No-Go,
            // а «Стоп-сигнал» и «Микс» были недостижимы (задача 3667c6d2).
            SetupChoice<SubMode>(
              label: L.t('inhibitionModeLabel'),
              options: [
                (SubMode.goNoGo, L.t('goNoGo'), 'inhibition-mode-go_no_go'),
                (SubMode.stopSignal, L.t('stopSignal'), 'inhibition-mode-stop_signal'),
                (SubMode.mixed, L.t('mixedMode'), 'inhibition-mode-mixed'),
              ],
              value: mode,
              onPick: onMode,
            ),
            const SizedBox(height: 8),
            Text(_hint, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              // У стоп-сигнала своя строка параметров: там есть и доля, и задержка.
              mode == SubMode.goNoGo
                  ? L.t('trialsWindowParams')
                      .replaceAll('{n}', '${game.trialsTotal}')
                      .replaceAll('{w}', (p.goWindowMs / 1000).toStringAsFixed(1))
                  : L.t('inhibStopLvlParams')
                      .replaceAll('{n}', '${game.trialsTotal}')
                      .replaceAll('{w}', (p.goWindowMs / 1000).toStringAsFixed(1))
                      .replaceAll('{p}', '${(p.stopProb * 100).round()}')
                      .replaceAll('{d}', '${p.ssdMs}'),
              key: const Key('inhibition-params'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case InhibitionPhase.done:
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
            titleKey: const Key('inhibition-verdict'),
            details: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${L.t('hud_correct')}: ${game.hits} · ${L.t('hud_held')}: ${game.correctRejections}',
                  ),
                  Text(
                    game.meanRtMs == null
                        ? '${L.t('meanReaction')}: —'
                        : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                  const SizedBox(height: 8),
                  Text(
                    L.t('inhibPass'),
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
          ),
        );
      case InhibitionPhase.playing:
        return SizedBox(
          height: height,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InhibitionStimulus(game: game),
                const SizedBox(height: 16),
                SizedBox(
                  height: 28,
                  child: switch (flash) {
                    InhibitionOutcome.hit => const Icon(Icons.check_circle, color: Color(0xFF22C55E), key: Key('inhibition-hit')),
                    InhibitionOutcome.correctReject => const Icon(Icons.verified_outlined, color: Color(0xFF22C55E), key: Key('inhibition-held')),
                    InhibitionOutcome.falseAlarm => const Icon(Icons.cancel, color: Color(0xFFEF4444), key: Key('inhibition-wrong')),
                    InhibitionOutcome.miss => const Icon(Icons.timer_off, color: Color(0xFFEF4444), key: Key('inhibition-miss')),
                    null => const SizedBox.shrink(),
                  },
                ),
              ],
            ),
          ),
        );
    }
  }
}

/// Сам стимул. Ключ фигуры называет, ЧТО сейчас на экране: пробе этого хватает,
/// чтобы играть по правилам, не заглядывая в модель.
class InhibitionStimulus extends StatelessWidget {
  const InhibitionStimulus({super.key, required this.game})
      : gng = null, ss = null, preview = false;

  /// Стимул БЕЗ партии — для разбора: там партии ещё нет, а показать надо ровно
  /// те же четыре вида, что увидит человек.
  const InhibitionStimulus.fixed({super.key, this.gng, this.ss, this.preview = false})
      : game = null;

  final InhibitionGame? game;
  final GngStim? gng;
  final SsSignal? ss;
  final bool preview;

  TrialKind get _kind => game?.kind ?? (gng != null ? TrialKind.gng : TrialKind.ss);

  @override
  Widget build(BuildContext context) {
    final game = this.game;
    Key key(String stimulus) => Key('${preview ? 'setup-' : ''}$stimulus');
    if (_kind == TrialKind.gng) {
      final stim = game?.gngStim ?? gng;
      if (stim == null) return const SizedBox(width: 160, height: 160, key: Key('inhibition-blank'));
      final go = stim == GngStim.go;
      return Container(
        key: key(go ? 'inhibition-gng-go' : 'inhibition-gng-nogo'),
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          color: go ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
          shape: BoxShape.circle,
        ),
      );
    }
    // Стоп-сигнальная: пока идёт пауза, поле пустое — и это не «экран завис».
    switch (game?.ssSignal ?? ss ?? SsSignal.idle) {
      case SsSignal.idle:
      case SsSignal.feedback:
        return const SizedBox(width: 160, height: 160, key: Key('inhibition-blank'));
      case SsSignal.go:
        return Container(
          key: key('inhibition-ss-go'),
          width: 160,
          height: 160,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
          child: Text(L.t('goBtn'), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900)),
        );
      case SsSignal.stop:
        return Container(
          key: key('inhibition-ss-stop'),
          width: 160,
          height: 160,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
          child: const Icon(Icons.pan_tool, color: Colors.white, size: 64),
        );
    }
  }
}

class _GoButton extends StatelessWidget {
  const _GoButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: TapLatency(
          where: 'Flutter/Inhibition',
          child: SizedBox(
            height: 56,
            width: double.infinity,
            child: FilledButton(
              key: const Key('inhibition-press'),
              onPressed: onTap,
              child: FittedBox(
                child: Text(L.t('goBtn'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
              ),
            ),
          ),
        ),
      );
}

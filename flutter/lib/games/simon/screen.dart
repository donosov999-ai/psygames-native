import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/tap_latency.dart';
import '../../shell/attention_controls.dart';
import '../../shell/attention_presentation.dart';
import '../../shell/phased_trail_attempt.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

/// «Цвет против позиции» (проба Саймона) на Flutter.
///
/// Два срока подряд, как у «Стрелок»: пауза перед стимулом (preMin + дрожание),
/// потом окно ответа уровня. Просрочка — ошибка. Таймеры умирают с экраном.
enum SimonPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных, как в веб-версии.
const double simonPassAccuracy = 0.8;

/// Партия начинается сама (флаг сборки AUTOSTART) — нужен замеру отклика.
const bool simonAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза на общий отклик между пробами.
const int simonFeedbackMs = 600;

class SimonScreen extends StatefulWidget {
  const SimonScreen({super.key, required this.state, this.clock, this.rnd, this.extended = false});

  final SharedState state;
  final bool extended;

  /// Часы для замеров и проб. Не заданы — настоящие.
  final int Function()? clock;

  /// Случайность. Не задана — настоящая; пробе нужна заданная.
  final Random? rnd;

  @override
  State<SimonScreen> createState() => _SimonScreenState();
}

class _SimonScreenState extends State<SimonScreen> with WidgetsBindingObserver {
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  SimonGame? _game;
  SimonPhase _phase = SimonPhase.ready;
  SimonOutcome? _flash;
  GameTimer? _timer;
  TrailCheckpoint? _trail;
  final _answers = <TimedTrailAnswer>[];
  TrailTrialPhase _trialPhase = TrailTrialPhase.between;
  int _phaseAt = 0;
  bool _leaving = false;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trail = TrailCheckpoint.current(widget.state, host: 'attention_trail');
    _ladder = LevelLadder(
      gameId: widget.extended ? 'simon_extended' : 'simon',
      store: SharedLevelStore(widget.state),
      maxLevel: widget.extended ? simonExtraLevels : 999,
    );
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sealDeparture();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (simonAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  int _now() => widget.clock?.call() ?? gameNow();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushTrail();
  }

  void _flushTrail() {
    final trail = _trail;
    final game = _game;
    if (trail == null || game == null || _leaving || _finishing ||
        _phase != SimonPhase.playing || game.finished) {
      return;
    }
    final limit = switch (_trialPhase) {
      TrailTrialPhase.between => 0,
      TrailTrialPhase.fixation => game.preDelayMs,
      TrailTrialPhase.stimulus => game.params.windowMs,
    };
    final elapsed = game.elapsedMs;
    final attempt = PhasedTrailAttempt(
      schedule: game.schedule!,
      answers: _answers,
      phase: _trialPhase,
      phaseMs: (_now() - _phaseAt).clamp(0, min(limit, elapsed)),
      elapsedMs: elapsed,
      usedLesson: LessonUsed.inRound,
    );
    unawaited(trail.save(attempt.encode(game.level, encodeSimonTrial))
        .onError((Object _, StackTrace _) {}));
  }

  void _sealDeparture() {
    if (_leaving) return;
    _flushTrail();
    _leaving = true;
    _timer?.cancel();
  }

  bool _restoreTrail() {
    final saved = _trail?.read();
    if (saved == null) return false;
    final restored = restoreSimon(saved, _ladder.level, _now);
    if (restored == null) return false;
    final attempt = restored.attempt;
    if (attempt.usedLesson) LessonUsed.mark();
    setState(() {
      _game = restored.game;
      _answers.addAll(attempt.answers);
      _phase = SimonPhase.playing;
    });
    _nextTrial(phase: attempt.phase, elapsedMs: attempt.phaseMs);
    return true;
  }

  /// Лестница поднялась этой партией — кнопка ведёт на новый уровень и сразу его начинает, как
  /// «Дальше» у Струпа и `nextNow` веба. «Ещё раз» после победы читалось как повтор (отзыв ec36e399).
  void _reset() {
    _timer?.cancel();
    _feedback.clear();
    _answers.clear();
    _trialPhase = TrailTrialPhase.between;
    _finishing = false;
    final gameLevel = _ladder.level;
    _game = SimonGame(
      level: gameLevel,
      extended: widget.extended,
      nowMs: _now,
      rnd: widget.rnd,
      schedule: _trail == null
          ? null
          : simonSchedule(gameLevel, _trail!.seed),
    );
    _phase = SimonPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = SimonPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _nextTrial();
  }

  /// Примеры разбора: согласованная проба и конфликтная — обе рисуются ТЕМ ЖЕ
  /// полем, что в партии, иначе помеха позиции из задачи исчезнет.
  List<DemoTrial> _demoTrials() => [
    for (final t in simonDemoTrials())
      DemoTrial(
        text: '',
        art: SimonStimulus(trial: t, stimulusSize: _game!.params.stimulusSize),
        answer: correctSide(t.color) == SimonSide.left
            ? L.t('a11yLeft')
            : L.t('a11yRight'),
        ruleKey: 'hint_simon_color_rule',
      ),
  ];

  void _nextTrial({
    TrailTrialPhase phase = TrailTrialPhase.between,
    int elapsedMs = 0,
  }) {
    final g = _game!;
    _timer?.cancel();
    if (!g.nextTrial()) {
      _finish();
      return;
    }
    setState(() {});
    if (phase == TrailTrialPhase.stimulus) {
      _showStimulus(elapsedMs: elapsedMs);
      return;
    }
    _trialPhase = TrailTrialPhase.fixation;
    _phaseAt = _now() - elapsedMs;
    _flushTrail();
    _timer = gameTimeout(Duration(milliseconds: g.preDelayMs - elapsedMs), () {
      if (!mounted || _leaving || _phase != SimonPhase.playing) return;
      _showStimulus();
    });
  }

  void _showStimulus({int elapsedMs = 0}) {
    final game = _game!;
    _trialPhase = TrailTrialPhase.stimulus;
    _phaseAt = _now() - elapsedMs;
    setState(() => game.showStimulus(elapsedMs: elapsedMs));
    measureStimulusFrame('Flutter/Simon');
    _flushTrail();
    final window = game.params.windowMs;
    _timer = gameTimeout(Duration(milliseconds: window - elapsedMs), () {
      if (!mounted || _leaving || _phase != SimonPhase.playing) return;
      _after(game.timeout(), elapsedMs: window);
    });
  }

  void _answer(SimonSide side) {
    final g = _game;
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, последний квадрат на экране, и нажатие сдало бы партию
    // второй раз.
    if (g == null ||
        _leaving ||
        _finishing ||
        _phase != SimonPhase.playing ||
        !g.stimulusShown ||
        g.finished ||
        _feedback.busy) {
      return;
    }
    final elapsed = g.responseMs;
    final rt = _trail == null ? elapsed : elapsed.clamp(0, g.params.windowMs);
    _after(g.answer(side, elapsedMs: rt), picked: side, elapsedMs: rt);
  }

  Future<void> _after(
    SimonOutcome outcome, {
    SimonSide? picked,
    required int elapsedMs,
  }) async {
    final game = _game!;
    final trial = game.trial;
    final correct = trial == null ? null : correctSide(trial.color);
    _timer?.cancel();
    if (_trail != null) {
      _answers.add((choice: picked?.name, elapsedMs: elapsedMs));
      _trialPhase = TrailTrialPhase.between;
      _flushTrail();
    }
    setState(() => _flash = outcome);
    await _feedback.show(picked, correct, right: outcome == SimonOutcome.hit);
    if (!mounted || _leaving || !identical(game, _game)) return;
    setState(() => _flash = null);
    _nextTrial();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer?.cancel();
    final passed = g.accuracy >= simonPassAccuracy;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(
        context,
        _ladder,
        type: BossType.gonogo,
        color: const Color(0xFF1E3A8A),
      );
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail();
    }
    await _trail?.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = SimonPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final home = showPersonalGameHome(_phase == SimonPhase.ready);
    final shell = GameShell(
      attentionPlayfield: _phase == SimonPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Тексты — из общего словаря теми же ключами, что зовёт веб-версия игры.
      title: widget.extended ? L.t('simonExtended') : L.t('simon'),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('round'),
          value: '${g.round}/${g.trialsTotal}',
          icon: Icons.numbers,
        ),
        HudItem(
          label: L.t('hud_correct'),
          value: '${g.hits}',
          icon: Icons.check,
        ),
        HudItem(
          label: L.t('reaction'),
          value: '${g.meanRtMs ?? 0}',
          icon: Icons.bolt,
        ),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(
              context,
              title: L.t('simon'),
              trials: _demoTrials(),
            ),
      field: (context, h) => _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/simon', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 320,
              height: 160,
              child: SimonStimulus(trial: simonDemoTrials().last, preview: true, stimulusSize: g.params.stimulusSize),
            ),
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
      toolbar: _phase == SimonPhase.playing
          ? _Answers(feedback: _feedback, onPick: _answer)
          : null,
    );
    return _trail == null ? shell : PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _sealDeparture();
      },
      child: shell,
    );
  }
}

Color _hex(String hex) =>
    Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFEF4444);

/// 🔴 ПОЛЕ СТИМУЛА ОТДЕЛЬНЫМ ВИДЖЕТОМ — ЧТОБЫ РАЗБОР ПОКАЗЫВАЛ ТО ЖЕ САМОЕ.
///
/// Поле ШИРОКОЕ, и квадрат вспыхивает слева или справа от центра: именно эта
/// сторона и мешает ответу по цвету — в ней весь эффект Саймона. Нарисуй разбор
/// свой квадрат по центру — он показал бы задачу БЕЗ помехи, то есть другую.
class SimonStimulus extends StatelessWidget {
  const SimonStimulus({
    super.key,
    required this.trial,
    this.shown = true,
    this.border,
    this.thick = false,
    this.preview = false,
    this.stimulusSize = 64,
  });

  final SimonTrial trial;
  final bool shown;
  final Color? border;
  final bool thick;
  final bool preview;
  final double stimulusSize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Container(
      // Ширина — явно во всю строку. Без неё рамка между пробами сжималась до крестика
      // и раздувалась со вспышкой: «зачем сужает рамку цели» (отзыв 2ceb3684). Где ширина
      // не ограничена (карточка разбора под FittedBox) — постоянные 320: «во всю строку»
      // там бесконечность, и раскладка падает.
      width: c.hasBoundedWidth ? double.infinity : 320,
      height: 160,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(1),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: border ?? Theme.of(context).dividerColor,
          width: thick ? 3 : 1,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Крестик фиксации: человек знает, куда смотреть до стимула.
          Opacity(
            opacity: 0.4,
            child: Text('+', style: Theme.of(context).textTheme.headlineSmall),
          ),
          if (shown)
            Align(
              alignment: trial.position == SimonSide.left
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Container(
                  key: Key('${preview ? 'setup-' : ''}simon-stimulus-${trial.position.name}'),
                  width: stimulusSize,
                  height: stimulusSize,
                  decoration: BoxDecoration(
                    color: _hex(
                      trial.color == SimonColor.blue
                          ? simonBlueHex
                          : simonRedHex,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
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
  });

  final SimonGame game;
  final SimonPhase phase;
  final SimonOutcome? flash;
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

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case SimonPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text(
              '${L.t('level')} ${game.level}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(L.t('hint_simon_color_rule'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L
                  .t('simonLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{p}', '${(simonIncongruentProb * 100).round()}')
                  .replaceAll(
                    '{w}',
                    (game.params.windowMs / 1000).toStringAsFixed(1),
                  ),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case SimonPhase.done:
        final effect = game.simonEffectMs;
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
                    '${L.t('hud_correct')}: ${game.hits}/${game.trialsTotal} · '
                    '${L.t('hud_errors')}: ${game.errors}',
                  ),
                  Text(
                    game.meanRtMs == null
                        ? '${L.t('meanReaction')}: —'
                        : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
                  ),
                  Text(
                    effect == null
                        ? '${L.t('hud_interference')}: —'
                        : '${L.t('hud_interference')}: $effect ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case SimonPhase.playing:
        final t = game.trial!;
        final border = switch (flash) {
          SimonOutcome.hit => _good,
          SimonOutcome.wrong => _bad,
          SimonOutcome.miss => _bad,
          null => AttentionPlayfield.contains(context)
              ? Colors.transparent : Theme.of(context).dividerColor,
        };
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Поле стимула ШИРОКОЕ: квадрат вспыхивает слева или справа от центра,
              // и именно эта сторона мешает ответу по цвету.
              SimonStimulus(
                trial: t,
                stimulusSize: game.params.stimulusSize,
                shown: game.stimulusShown,
                border: border,
                thick: flash != null,
              ),
              const SizedBox(height: 12),
              const _SimonRuleHint(),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: switch (flash) {
                  SimonOutcome.hit => const Icon(
                    Icons.check_circle,
                    color: _good,
                    key: Key('simon-hit'),
                  ),
                  SimonOutcome.wrong => const Icon(
                    Icons.cancel,
                    color: _bad,
                    key: Key('simon-wrong'),
                  ),
                  SimonOutcome.miss => const Icon(
                    Icons.timer_off,
                    color: _bad,
                    key: Key('simon-miss'),
                  ),
                  null => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        );
    }
  }
}

class _SimonRuleHint extends StatelessWidget {
  const _SimonRuleHint();

  @override
  Widget build(BuildContext context) {
    final rule = L.t('hint_simon_color_rule');
    final symbols = RegExp(r'🔵|🔴|⬅️?|➡️?');
    final parts = <InlineSpan>[];
    var cursor = 0;
    for (final match in symbols.allMatches(rule)) {
      parts.add(TextSpan(text: rule.substring(cursor, match.start)));
      final symbol = match.group(0)!;
      parts.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: switch (symbol) {
          '🔵' => Icon(Icons.circle, size: 12, color: _hex(simonBlueHex)),
          '🔴' => Icon(Icons.circle, size: 12, color: _hex(simonRedHex)),
          _ => Icon(symbol.startsWith('⬅') ? Icons.arrow_back : Icons.arrow_forward,
              size: 14, color: attentionControlColors(context).onCell),
        },
      ));
      cursor = match.end;
    }
    parts.add(TextSpan(text: rule.substring(cursor)));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text.rich(TextSpan(children: parts), textAlign: TextAlign.center,
        semanticsLabel: rule),
    );
  }
}

/// Кнопки ответа: синяя слева, красная справа.
///
/// ⚠️ RTL-ПИН. Стимул ставится физическими сторонами и не зеркалится, поэтому и
/// кнопки обязаны остаться физически на своих местах: зеркальная раскладка
/// ИНВЕРТИРОВАЛА БЫ согласованность проб — конфликтные стали бы согласованными.
class _Answers extends StatelessWidget {
  const _Answers({required this.feedback, required this.onPick});
  final AnswerFeedback feedback;
  final void Function(SimonSide) onPick;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Row(
        children: [
          for (final side in SimonSide.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AnswerMark(
                  radius: attentionControlRadius,
                  feedback: feedback,
                  value: side,
                  child: TapLatency(
                    where: 'Flutter/Simon',
                    child: SizedBox(
                      height: attentionActionHeightOf(context),
                      child: FilledButton(
                        key: Key('simon-answer-${side.name}'),
                        onPressed: () => onPick(side),
                        style: attentionControlStyle(context,
                          signal: _hex(
                            side == SimonSide.left ? simonBlueHex : simonRedHex,
                          ),
                        ),
                        child: Icon(
                          side == SimonSide.left
                              ? Icons.arrow_back
                              : Icons.arrow_forward,
                          size: 32,
                          semanticLabel: side == SimonSide.left
                              ? L.t('a11yLeft') : L.t('a11yRight'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

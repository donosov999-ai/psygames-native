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
import '../../shell/reaction_answer.dart';
import '../../shell/attention_controls.dart';
import '../../shell/attention_presentation.dart';
import '../../shell/tap_latency.dart' show measureStimulusFrame;
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

/// Поля партии для «Оценки» — как веб (`flanker.tsx`, saveSession details). Домен
/// «Тормозный контроль» читает `flanker_effect_ms` (норма 70±30); без ключа домен у
/// любого человека молча «средний». Формула — та же, что показывает итог партии.
///
/// 🔴 НЕ ОПРЕДЕЛЕНА — НЕ ПИШЕТСЯ. Веб в таком случае пишет число-мусор: пустое плечо (нет конфликтных или согласованных верных) он
/// считает нулём, и «Оценка» (`extractMetric`) берёт его как измерение. Нет ключа —
/// домен честно «без данных», а не фантастический z.
Map<String, Object?> flankerSessionDetails(FlankerGame g) {
  final effect = g.flankerEffectMs;
  final rt = g.meanRtMs;
  return {
    'level': g.level,
    'mean_rt': ?rt,
    'flanker_effect_ms': ?effect,
    'n_trials': g.trialsTotal,
  };
}

/// «Стрелки» — фланкерная проба Эриксена на Flutter.
///
/// Экран держит ДВА срока подряд: подготовительный интервал 500–1100 мс, потом
/// окно ответа уровня. Просрочка окна — ошибка. Оба таймера умирают вместе с
/// экраном, иначе партия продолжала бы идти на закрытом экране.
enum FlankerPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных, как в веб-версии (`accuracy >= 0.8`).
const double flankerPassAccuracy = 0.8;

/// Партия начинается сама, без нажатия «Начать» (флаг сборки AUTOSTART).
/// Нужен замеру: касания в нативный слой панель симулятора не доставляет.
const bool flankerAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза на общий отклик между пробами.
const int flankerFeedbackMs = 600;

class FlankerScreen extends StatefulWidget {
  const FlankerScreen({super.key, required this.state, this.clock, this.rnd, this.extended = false});

  final SharedState state;
  final bool extended;

  /// Часы для замеров и проб. Не заданы — настоящие.
  final int Function()? clock;

  /// Случайность. Не задана — настоящая. Пробе нужна заданная: иначе «обе половины
  /// набрались» верно лишь с какой-то вероятностью, и набор мигал бы раз в N прогонов.
  final Random? rnd;

  @override
  State<FlankerScreen> createState() => _FlankerScreenState();
}

class _FlankerScreenState extends State<FlankerScreen>
    with WidgetsBindingObserver {
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  FlankerGame? _game;
  FlankerPhase _phase = FlankerPhase.ready;
  FlankerOutcome? _flash;
  GameTimer? _timer;
  TrailCheckpoint? _trail;
  final _answers = <TimedTrailAnswer>[];
  var _trialPhase = FlankerTrailPhase.between;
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
      gameId: widget.extended ? 'flanker_extended' : 'flanker',
      store: SharedLevelStore(widget.state),
      maxLevel: widget.extended ? flankerExtraLevels : 999,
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
    if (flankerAutostart || GamePreset.autostart) {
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
        _phase != FlankerPhase.playing || game.finished) {
      return;
    }
    final limit = switch (_trialPhase) {
      FlankerTrailPhase.between => 0,
      FlankerTrailPhase.fixation => game.preDelayMs,
      FlankerTrailPhase.stimulus => game.params.windowMs,
    };
    unawaited(trail.save(snapshotFlanker(
      game, _answers,
      phase: _trialPhase,
      phaseMs: (_now() - _phaseAt).clamp(0, limit),
      usedLesson: LessonUsed.inRound,
    )).onError((Object _, StackTrace _) {}));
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
    final attempt = restoreFlanker(
      saved, level: _ladder.level, trials: _game!.trialsTotal, now: _now,
    );
    if (attempt == null) return false;
    if (attempt.usedLesson) LessonUsed.mark();
    setState(() {
      _game = attempt.game;
      _answers.addAll(attempt.answers);
      _phase = FlankerPhase.playing;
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
    _trialPhase = FlankerTrailPhase.between;
    _finishing = false;
    // Шаг «Оценки» и зарядки задаёт длину партии, как в вебе (`num('trials', 20)`): норма
    // домена снята в условиях шага, а не уровня.
    final level = _ladder.level;
    final trials = GamePreset.isPreset ? GamePreset.num('trials', 20) : null;
    _game = FlankerGame(
      level: level,
      extended: widget.extended,
      nowMs: _now,
      rnd: widget.rnd,
      trialsOverride: trials,
      schedule: _trail == null ? null : flankerSchedule(
        level, trials ?? FlankerLevel.of(level).trials, _trail!.seed,
      ),
    );
    _phase = FlankerPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = FlankerPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _nextTrial();
  }

  /// Примеры разбора: ряд рисует ТОТ ЖЕ виджет, что и партия (`FlankerRow`).
  ///
  /// ⚠️ Зазор берётся у уровня партии: он и есть ось трудности фланкера, и
  /// разбор с чужим зазором показывал бы другую задачу.
  List<DemoTrial> _demoTrials(BuildContext context) {
    final g = _game!;
    final color = Theme.of(context).colorScheme.onSurface;
    return [
      for (final t in flankerDemoTrials())
        DemoTrial(
          text: '',
          art: FlankerRow(trial: t, gapPx: g.params.gapPx, targetSize: g.params.targetSize, centerColor: color),
          // ⚠️ Ключи — ЛИТЕРАЛАМИ в каждой ветке. Сборщик словаря
          // (`tools/embed-l10n.mjs`) видит только `L.t('имя')`, и запись
          // `L.t(условие ? 'a' : 'b')` он молча пропустил бы: замер показал
          // словарь без обоих ключей, а экран показал бы человеку «a11yLeft».
          answer: flankerCorrect(t) == FlankerDirection.left
              ? L.t('a11yLeft')
              : L.t('a11yRight'),
          ruleKey: 'hint_center_arrow',
        ),
    ];
  }

  void _nextTrial({
    FlankerTrailPhase phase = FlankerTrailPhase.between,
    int elapsedMs = 0,
  }) {
    final g = _game!;
    _timer?.cancel();
    if (!g.nextTrial()) {
      _finish();
      return;
    }
    setState(() {});
    if (phase == FlankerTrailPhase.stimulus) {
      _showStimulus(elapsedMs: elapsedMs);
      return;
    }
    _trialPhase = FlankerTrailPhase.fixation;
    _phaseAt = _now() - elapsedMs;
    _flushTrail();
    _timer = gameTimeout(Duration(milliseconds: g.preDelayMs - elapsedMs), () {
      if (!mounted || _leaving || _phase != FlankerPhase.playing) return;
      _showStimulus();
    });
  }

  void _showStimulus({int elapsedMs = 0}) {
    final g = _game!;
    _trialPhase = FlankerTrailPhase.stimulus;
    _phaseAt = _now() - elapsedMs;
    setState(() => g.showStimulus(elapsedMs: elapsedMs));
    measureStimulusFrame('Flutter/Flanker');
    _flushTrail();
    _timer = gameTimeout(Duration(milliseconds: g.params.windowMs - elapsedMs), () {
      if (!mounted || _leaving || _phase != FlankerPhase.playing) return;
      _after(g.timeout(), elapsedMs: g.params.windowMs);
    });
  }

  void _answer(FlankerDirection d) {
    final g = _game;
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, последняя стрелка на экране, и нажатие засчиталось бы
    // второй раз — с повторной сдачей партии.
    if (g == null ||
        _leaving || _finishing ||
        _phase != FlankerPhase.playing ||
        !g.stimulusShown ||
        g.finished ||
        _feedback.busy) {
      return;
    }
    final elapsed = g.responseMs;
    final trailElapsed = _trail == null ? elapsed : elapsed.clamp(0, g.params.windowMs);
    _after(g.answer(d, elapsedMs: trailElapsed), picked: d, elapsedMs: trailElapsed);
  }

  /// Общий хвост ответа и просрочки: отклик, пауза на него и следующая проба.
  Future<void> _after(
    FlankerOutcome outcome, {
    FlankerDirection? picked,
    required int elapsedMs,
  }) async {
    final game = _game!;
    final correct = game.trial?.center;
    _timer?.cancel();
    if (_trail != null) {
      _answers.add((
        choice: picked?.name,
        elapsedMs: elapsedMs,
      ));
      _trialPhase = FlankerTrailPhase.between;
      _flushTrail();
    }
    setState(() => _flash = outcome);
    await _feedback.show(picked, correct, right: outcome == FlankerOutcome.hit);
    if (!mounted || _leaving || !identical(game, _game)) return;
    setState(() => _flash = null);
    _nextTrial();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer?.cancel();
    final passed = g.accuracy >= flankerPassAccuracy;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(
        context,
        _ladder,
        type: BossType.gonogo,
        color: const Color(0xFF16222A),
        win: () => _ladder.win(details: flankerSessionDetails(g)),
      );
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail(details: flankerSessionDetails(g));
    }
    await _trail?.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = FlankerPhase.done;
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
    final home = showPersonalGameHome(_phase == FlankerPhase.ready);
    final shell = GameShell(
      attentionPlayfield: _phase == FlankerPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Тексты — из общего словаря теми же ключами, что зовёт веб-версия игры.
      title: widget.extended ? L.t('flankerExtended') : L.t('flanker'),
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
              title: L.t('flanker'),
              trials: _demoTrials(context),
            ),
      field: (context, h) => _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/flanker', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: FlankerRow(
              preview: true,
              trial: flankerDemoTrials().firstWhere((t) => t.kind == FlankerKind.incongruent),
              gapPx: g.params.gapPx,
              targetSize: g.params.targetSize,
              centerColor: Theme.of(context).colorScheme.onSurface,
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
      toolbar: _phase == FlankerPhase.playing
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

const Color _good = Color(0xFF22C55E);
const Color _bad = Color(0xFFEF4444);

/// Цвет флангов — серый: они НЕ ответ, и цветом их выделять нельзя.
const Color _flankGrey = Color(0xFF888888);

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

  final FlankerGame game;
  final FlankerPhase phase;
  final FlankerOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;

  /// Высота поля приходит числом от каркаса — ряд не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case FlankerPhase.ready:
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
            Text(L.t('hint_center_arrow'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L
                  .t('flankerLvlParams')
                  .replaceAll('{p}', '${(flankerPIncong * 100).round()}')
                  .replaceAll(
                    '{w}',
                    (game.params.windowMs / 1000).toStringAsFixed(1),
                  ),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case FlankerPhase.done:
        final effect = game.flankerEffectMs;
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
                    // Прочерк честнее нуля: ноль означал бы «конфликт не мешает».
                    effect == null
                        ? '${L.t('hud_interference')}: —'
                        : '${L.t('hud_interference')}: $effect ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case FlankerPhase.playing:
        final t = game.trial!;
        final fb = switch (flash) {
          FlankerOutcome.hit => _good,
          FlankerOutcome.wrong => _bad,
          FlankerOutcome.miss => _bad,
          null => Theme.of(context).colorScheme.onSurface,
        };
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 25,
                  horizontal: 9,
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: flash == null
                        ? AttentionPlayfield.contains(context)
                            ? Colors.transparent
                            : Theme.of(context).dividerColor
                        : fb,
                    width: flash == null ? 1 : 3,
                  ),
                ),
                child: game.stimulusShown
                    ? FlankerRow(
                        trial: t,
                        gapPx: game.params.gapPx,
                        targetSize: game.params.targetSize,
                        centerColor: fb,
                      )
                    // До показа — точка фиксации: человек знает, куда смотреть.
                    : const SizedBox(
                        height: 56,
                        child: Center(
                          child: Text('•', style: TextStyle(fontSize: 36)),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(L.t('hint_center_arrow'), textAlign: TextAlign.center),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: switch (flash) {
                  FlankerOutcome.hit => const Icon(
                    Icons.check_circle,
                    color: _good,
                    key: Key('flanker-hit'),
                  ),
                  FlankerOutcome.wrong => const Icon(
                    Icons.cancel,
                    color: _bad,
                    key: Key('flanker-wrong'),
                  ),
                  FlankerOutcome.miss => const Icon(
                    Icons.timer_off,
                    color: _bad,
                    key: Key('flanker-miss'),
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

/// Ряд стимулов: два фланга, цель, два фланга. Зазор ОДИНАКОВЫЙ между всеми —
/// как у Эриксена, где знаки расставлены ровно. Свой отступ у центра означал бы
/// не «разнос цель ↔ фланги», а что-то другое.
class FlankerRow extends StatelessWidget {
  const FlankerRow({
    super.key,
    required this.trial,
    required this.gapPx,
    required this.centerColor,
    this.targetSize = 56,
    this.preview = false,
  });

  final FlankerTrial trial;
  final double gapPx;
  final Color centerColor;
  final double targetSize;
  final bool preview;

  Widget _arrow(FlankerDirection d, double size, Color color) => Icon(
    d == FlankerDirection.left ? Icons.arrow_back : Icons.arrow_forward,
    size: size,
    color: color,
  );

  /// Нейтральная проба: вместо стрелок чёрточки — помеха есть, направления нет.
  Widget _dash() => const SizedBox(
    width: 36,
    child: Center(
      child: Text('—', style: TextStyle(fontSize: 36, color: _flankGrey)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final f = trial.flankers;
    Widget flank(int i) => f == null ? _dash() : _arrow(f[i], 36, _flankGrey);
    // The entire row scales together when necessary. Target size is a level
    // parameter; the gaps between adjacent symbols remain equal.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(height: 56, child: Row(
        key: Key(preview ? 'setup-flanker-row' : 'flanker-row'),
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        textDirection: TextDirection.ltr,
        children: [
          flank(0),
          SizedBox(width: gapPx),
          flank(1),
          SizedBox(width: gapPx),
          // Цель крупнее флангов и постепенно уменьшается на новых уровнях.
          Container(
            key: Key(preview ? 'setup-flanker-stimulus' : 'flanker-stimulus'),
            child: _arrow(trial.center, targetSize, centerColor),
          ),
          SizedBox(width: gapPx),
          flank(2),
          SizedBox(width: gapPx),
          flank(3),
        ],
      )),
    );
  }
}

/// Две кнопки ответа.
///
/// ⚠️ RTL-ПИН: кнопка «влево» обязана быть ФИЗИЧЕСКИ слева. Это совместимость
/// «стимул — ответ»: при зеркальной раскладке (арабский, иврит) проба мерила бы
/// ещё и перекодировку стороны, а не торможение. В веб-версии это сделано
/// принудительным `direction: ltr` у ряда.
class _Answers extends StatelessWidget {
  const _Answers({required this.feedback, required this.onPick});
  final AnswerFeedback feedback;
  final void Function(FlankerDirection) onPick;

  @override
  Widget build(BuildContext context) => ReactionAnswerBar(children: [
    for (final side in FlankerDirection.values)
      AnswerMark(
        radius: attentionControlRadius,
        feedback: feedback,
        value: side,
        child: ReactionAnswerButton.arrow(
          attentionStyle: true,
          controlKey: Key('flanker-answer-${side.name}'),
          onPressed: () => onPick(side),
          latencySource: 'Flutter/Flanker',
          left: side == FlankerDirection.left,
        ),
      ),
  ]);
}

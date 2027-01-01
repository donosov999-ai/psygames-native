import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/level_ladder.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/reaction_answer.dart';
import '../../shell/tap_latency.dart' show measureStimulusFrame;
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail_phase_timer.dart';
import 'model.dart';
import 'trail_replay.dart';

/// Поля партии для «Оценки» — как веб (`posner.tsx`, saveSession details). Домен
/// «Внимание-orienting» читает `validity_effect_ms` (норма 50±30); без ключа домен
/// молча «средний». Формула — та же, что показывает итог партии.
///
/// 🔴 НЕ ОПРЕДЕЛЕНА — НЕ ПИШЕТСЯ. Веб в таком случае пишет число-мусор: пустое плечо (нет верных на обманных или на верных подсказках) он
/// считает нулём, и «Оценка» (`extractMetric`) берёт его как измерение. Нет ключа —
/// домен честно «без данных», а не фантастический z.
/// ⚠️ Для Позиции это не редкость: в шаге 15 проб, обманных подсказок ~20 %, и плечо пусто
/// в 0,8¹⁵ ≈ 3,5 % партий — веб записал бы тогда эффект ≈ −среднее, z ≈ −15.
Map<String, Object?> posnerSessionDetails(PosnerGame g) {
  final effect = g.validityEffectMs;
  final rt = g.meanRtMs;
  return {
    'level': g.level,
    'mean_rt': ?rt,
    'validity_effect_ms': ?effect,
    'n_trials': g.trialsTotal,
  };
}

/// «Позиция» (проба Познера) на Flutter.
///
/// Три срока подряд: пауза до подсказки → подсказка 100 мс → пауза SOA → мишень
/// и окно ответа. Все таймеры умирают вместе с экраном.
enum PosnerPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных, как в веб-версии.
const double posnerPassAccuracy = 0.8;

/// Подсказка видна 100 мс — как в веб-версии.
const int posnerCueMs = 100;

/// Пауза на отклик между пробами, мс.
const int posnerFeedbackMs = 350;

/// Партия начинается сама (флаг сборки AUTOSTART) — нужен замеру отклика.
const bool posnerAutostart = bool.fromEnvironment('AUTOSTART');

class PosnerScreen extends StatefulWidget {
  const PosnerScreen({super.key, required this.state, this.clock, this.rnd});

  final SharedState state;
  final int Function()? clock;
  final Random? rnd;

  @override
  State<PosnerScreen> createState() => _PosnerScreenState();
}

class _PosnerScreenState extends State<PosnerScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  PosnerGame? _game;
  PosnerPhase _phase = PosnerPhase.ready;
  PosnerOutcome? _flash;
  late final TrailPhaseTimer<PosnerStage> _timer;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'posner', store: SharedLevelStore(widget.state));
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == PosnerPhase.playing && !_finishing,
      capture: (phase, remaining) =>
          snapshotPosner(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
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
    if (posnerAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restorePosner(
      raw, _ladder.level, posnerCueMs, posnerFeedbackMs, widget.clock ?? gameNow,
    );
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = PosnerPhase.playing;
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
    final params = PosnerLevel.of(level);
    // Шаг «Оценки» и зарядки задаёт длину партии, как в вебе (`num('trials', p.trials)`).
    _game = PosnerGame(
        level: level,
        nowMs: widget.clock ?? gameNow,
        rnd: widget.rnd,
        trialsOverride: GamePreset.isPreset ? GamePreset.num('trials', params.trials) : null,
        schedule: _timer.tracking ? posnerSchedule(params, widget.rnd ?? Random()) : null);
    _phase = PosnerPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  void _start() {
    setState(() {
      _phase = PosnerPhase.playing;
      _flash = null;
    });
    _game!.begin();
    _nextTrial();
  }

  /// Примеры разбора: подсказка ВЕРНАЯ и подсказка ОБМАНУВШАЯ.
  ///
  /// Вторая и есть смысл упражнения: рамка мигнула слева, мишень вышла справа —
  /// отвечать надо по МИШЕНИ. Доля обманов у уровня своя, но обе пробы в партии
  /// встречаются с первого уровня.
  List<DemoTrial> _demoTrials() => [
        for (final t in posnerDemoTrials())
          DemoTrial(
            text: '',
            art: PosnerBoxes(trial: t),
            answer: t.targetSide == PosnerSide.left ? L.t('a11yLeft') : L.t('a11yRight'),
            ruleKey: 'posnerHint',
          ),
      ];

  void _nextTrial() {
    final g = _game!;
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() => _flash = null);
    _timer.arm(PosnerStage.fixation, g.cueDelayMs);
  }

  void _advanceStage(PosnerStage stage) {
    final g = _game!;
    switch (stage) {
      case PosnerStage.fixation:
        setState(g.showCue);
        _timer.arm(PosnerStage.cue, posnerCueMs);
      case PosnerStage.cue:
        setState(g.hideCue);
        _timer.arm(PosnerStage.blank, g.soaMs);
      case PosnerStage.blank:
        setState(g.showTarget);
        measureStimulusFrame('Flutter/Posner');
        _timer.arm(PosnerStage.response, g.params.windowMs);
      case PosnerStage.response:
        _after(g.timeout());
      case PosnerStage.feedback:
        _nextTrial();
    }
  }

  void _answer(PosnerSide side) {
    final g = _game;
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, последняя мишень на экране, и нажатие сдало бы партию
    // второй раз.
    if (g == null || !_timer.accepts(PosnerStage.response) || !g.targetShown || g.finished) return;
    _after(g.answer(side));
  }

  void _after(PosnerOutcome outcome) {
    final right = outcome == PosnerOutcome.hit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _timer.arm(PosnerStage.feedback, posnerFeedbackMs);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer.reset();
    final passed = g.accuracy >= posnerPassAccuracy;
    final details = posnerSessionDetails(g);
    final score = _timer.tracking ? g.score : 0;
    final errors = _timer.tracking ? g.errors : null;
    final seconds = _timer.tracking ? g.elapsedSeconds.ceil() : 0;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.gonogo, color: const Color(0xFF3A6186),
          win: () => _ladder.win(details: details, score: score, errors: errors, timeSeconds: seconds));
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail(details: details, score: score, errors: errors, timeSeconds: seconds);
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = PosnerPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == PosnerPhase.ready);
    return _timer.withDepartureSave(GameShell(
      attentionPlayfield: _phase == PosnerPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Тексты — из общего словаря теми же ключами, что зовёт веб-версия игры.
      title: L.t('posner'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.numbers),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        HudItem(label: L.t('reaction'), value: '${g.meanRtMs ?? 0}', icon: Icons.bolt),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(context, title: L.t('posner'), trials: _demoTrials()),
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
          route: '/games/posner', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: PosnerBoxes(trial: posnerDemoTrials().first, cueShown: false, preview: true),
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
      toolbar: _phase == PosnerPhase.playing ? _Answers(onPick: _answer) : null,
    ));
  }
}

/// 🔴 ПАРА РАМОК ОТДЕЛЬНЫМ ВИДЖЕТОМ — ЧТОБЫ РАЗБОР ПОКАЗЫВАЛ ТО ЖЕ САМОЕ.
///
/// Подсказка здесь — ВСПЫШКА РАМКИ стороны, а не стрелка в центре: так проба
/// меряет непроизвольное ориентирование, а не чтение знака. Нарисуй разбор
/// стрелку — он объяснял бы другую задачу.
///
/// ⚠️ В разборе подсказка и мишень показаны ОДНОВРЕМЕННО, хотя в партии идут
/// одна за другой. Это и есть смысл картинки: видно, совпали они или разошлись.
class PosnerBoxes extends StatelessWidget {
  const PosnerBoxes({
    super.key,
    required this.trial,
    this.cueShown = true,
    this.targetShown = true,
    this.preview = false,
  });

  final PosnerTrial? trial;
  final bool cueShown;
  final bool targetShown;
  final bool preview;

  Widget _box(BuildContext context, PosnerSide side) {
    final t = trial;
    final roles = GameColors.of(context);
    final cueHere = cueShown && t?.cueDir == side;
    final targetHere = targetShown && t?.targetSide == side;
    return Container(
      key: Key('${preview ? 'setup-' : ''}posner-box-${side.name}'),
      width: 96,
      height: 120,
      decoration: BoxDecoration(
        color: roles.cell,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: cueHere ? roles.selected : roles.boardLine,
          width: cueHere ? 4 : 1,
        ),
      ),
      child: Center(
        child: targetHere
            ? Container(
                key: Key('${preview ? 'setup-' : ''}posner-target-${side.name}'),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: roles.highlight,
                  shape: BoxShape.circle,
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _box(context, PosnerSide.left),
          // Точка фиксации между рамками: смотреть надо в центр.
          const SizedBox(width: 24),
          const Text('+', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 24),
          _box(context, PosnerSide.right),
        ],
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

  final PosnerGame game;
  final PosnerPhase phase;
  final PosnerOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;

  /// Уровень, на который партия подняла лестницу; `null` — не подняла (проигрыш, зарядка, транзит).
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case PosnerPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('posnerHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('posnerLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{p}', '${(validRatio * 100).round()}')
                  .replaceAll('{w}', (game.params.windowMs / 1000).toStringAsFixed(1)),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(L.t('passCorrect80Window'),
                style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ],
        );
      case PosnerPhase.done:
        final effect = game.validityEffectMs;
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
                  // Прочерк честнее нуля: ноль означал бы «подсказка не помогает».
                  Text(
                    effect == null
                        ? '${L.t('hud_cueGain')}: —'
                        : '${L.t('hud_cueGain')}: $effect ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case PosnerPhase.playing:
        final roles = GameColors.of(context);
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PosnerBoxes(
                trial: game.trial,
                cueShown: game.cueShown,
                targetShown: game.targetShown,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(L.t('posnerHint'), textAlign: TextAlign.center),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: switch (flash) {
                  PosnerOutcome.hit => Icon(Icons.check_circle, color: roles.correct, key: const Key('posner-hit')),
                  PosnerOutcome.wrong => Icon(Icons.cancel, color: roles.wrong, key: const Key('posner-wrong')),
                  PosnerOutcome.miss => Icon(Icons.timer_off, color: roles.wrong, key: const Key('posner-miss')),
                  null => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        );
    }
  }
}

/// Две кнопки ответа.
///
/// ⚠️ RTL-пин: сторона ответа обязана совпадать со стороной мишени физически.
/// Зеркальная раскладка превратила бы валидные подсказки в обманные.
class _Answers extends StatelessWidget {
  const _Answers({required this.onPick});
  final void Function(PosnerSide) onPick;

  @override
  Widget build(BuildContext context) => ReactionAnswerBar(children: [
    for (final side in PosnerSide.values)
      ReactionAnswerButton.arrow(
        attentionStyle: true,
          controlKey: Key('posner-answer-${side.name}'),
          onPressed: () => onPick(side),
          latencySource: 'Flutter/Posner',
          left: side == PosnerSide.left,
        ),
  ]);
}

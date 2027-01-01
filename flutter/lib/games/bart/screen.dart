/// BART — «Воздушный шар», пятнадцатый экран раздела «Конфликт внимания».
///
/// 🔴 ПРЕДЕЛ ШАРА ЧЕЛОВЕКУ НЕ ПОКАЗЫВАЕТСЯ — в этом вся проба. На экране видно
/// только, сколько уже накачано и сколько поставлено на кон; где рванёт,
/// узнаётся единственным способом.
///
/// ⚠️ С третьего уровня предел у КАЖДОГО ШАРА свой (разброс вокруг `maxBurst`),
/// и выучить одно безопасное число больше нельзя. Среднее при этом не меняется,
/// поэтому мера прохода `adj_avg_pumps` остаётся сравнимой сама с собой.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/delayed_trial_flow.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/attention_controls.dart';
import '../../shell/attention_presentation.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

/// Поля партии для «Оценки» — как веб (`bart.tsx`, saveSession details). Домен
/// «Риск/решения» читает `adj_avg_pumps` (норма 16±5) — среднее накачек по НЕлопнувшим
/// шарам, один знак, как `Math.round(adjAvg * 10) / 10`; без ключа домен молча «средний».
///
/// 🔴 НЕ ОПРЕДЕЛЕНА — НЕ ПИШЕТСЯ. Веб в таком случае пишет число-мусор: пустое плечо он
/// считает нулём, и «Оценка» (`extractMetric`) берёт его как измерение. Нет ключа —
/// домен честно «без данных», а не фантастический z.
Map<String, Object?> bartSessionDetails(BartGame g) {
  final m = g.metrics;
  return {
    'level': g.level,
    if (m.balloonsPlayed > m.popped) 'adj_avg_pumps': (m.adjAvgPumps * 10).round() / 10,
    'balloons': m.balloonsPlayed,
    'popped': m.popped,
  };
}

enum BartPhase { ready, playing, done }

/// Сколько держится отклик, мс. Из веб-версии: взрыв дольше, чем кэш.
const int bartPopMs = 1200;
const int bartCashMs = 800;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool bartAutostart = bool.fromEnvironment('AUTOSTART');

class BartScreen extends StatefulWidget {
  const BartScreen({super.key, required this.state, this.classic, this.rnd});

  final SharedState state;

  /// Классический режим: предел из пресета, лестница не трогается.
  final Difficulty? classic;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  @override
  State<BartScreen> createState() => _BartScreenState();
}

class _BartScreenState extends State<BartScreen> {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const InlineAnswerFeedbackAdapter(keepInputHold: true),
  );
  late LevelLadder _ladder;
  BartGame? _game;
  BartPhase _phase = BartPhase.ready;
  bool _counted = false;
  late final DelayedTrialFlow _feedbackFlow;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'bart', store: SharedLevelStore(widget.state), maxLevel: bartMaxLevel);
    _feedbackFlow = DelayedTrialFlow(
      widget.classic == null && !GamePreset.isPreset
          ? TrailCheckpoint.current(widget.state, host: 'attention_trail')
          : null,
      active: () => mounted && _phase == BartPhase.playing && !_finishing,
      visibleMs: bartCashMs,
      reveal: () {},
      close: _nextBalloon,
      capture: (phase, remaining) =>
          snapshotBart(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
    );
    _boot();
  }

  @override
  void dispose() {
    _feedbackFlow.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (bartAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _feedbackFlow.read();
    if (raw == null) return false;
    final saved = restoreBart(raw, _ladder.level, bartCashMs, bartPopMs);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = BartPhase.playing;
    });
    _feedbackFlow.resume(saved.stage, saved.remaining);
    return true;
  }

  void _reset() {
    _feedbackFlow.reset();
    _finishing = false;
    // Шаг «Оценки» и зарядки — классический BART в условиях шага, как в вебе: предел по
    // трудности шага (`maxBurstByDiff`: medium → 32), число шаров — из шага (`balloons`).
    // Норма домена (16±5) снята именно так; лестница уровня её бы сдвинула.
    final preset = GamePreset.isPreset && widget.classic == null;
    final level = _ladder.level;
    _game = BartGame(
      level: level,
      useLevels: widget.classic == null && !preset,
      classicDifficulty: preset
          ? (Difficulty.values.asNameMap()[GamePreset.str('diff', 'medium')] ?? Difficulty.medium)
          : widget.classic,
      balloonsOverride: preset ? GamePreset.num('balloons', 15) : null,
      rnd: widget.rnd,
      burstSchedule: _feedbackFlow.seed == null
          ? null
          : bartSchedule(BartLevel.of(level), widget.rnd ?? Random()),
    );
    _phase = BartPhase.ready;
    _counted = false;
  }

  void _start() {
    _game!.begin();
    setState(() => _phase = BartPhase.playing);
    _feedbackFlow.persist();
  }

  void _pump() {
    if (!_feedbackFlow.accepts) return;
    final g = _game!;
    final out = g.pump();
    if (out == null) return;
    final right = out != PumpOutcome.popped;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() {});
    if (out == PumpOutcome.popped) {
      _feedbackFlow.resume(DelayedTrialStage.shown, bartPopMs);
    } else {
      _feedbackFlow.persist();
    }
  }

  void _cash() {
    if (!_feedbackFlow.accepts) return;
    if (!_game!.cashOut()) return;
    unawaited(_answerFeedback.show('answer', 'answer'));
    setState(() {});
    _feedbackFlow.resume(DelayedTrialStage.shown, bartCashMs);
  }

  void _nextBalloon() {
    final g = _game!;
    if (g.finished) {
      unawaited(_finish());
      return;
    }
    setState(g.newBalloon);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    var counted = false;
    // Presets still report the diagnostic/workout session, without a personal win.
    if (widget.classic == null) {
      final details = bartSessionDetails(g);
      if (g.passed) {
        counted = await _ladder.win(score: g.bank, errors: g.metrics.popped, details: details);
      } else {
        await _ladder.fail(
          score: g.bank, errors: g.metrics.popped, details: details,
          advance: g.useLevels,
        );
      }
    }
    await _feedbackFlow.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _counted = counted;
      _phase = BartPhase.done;
    });
  }

  /// 🔴 КАРТОЧКИ БЕЗ ОТВЕТА — И ЭТО НЕ ПРОПУСК. Верного хода на ОТДЕЛЬНОЙ пробе
  /// здесь нет: выигрывает стратегия. Подписать карточке «верно: так» значило бы
  /// соврать — человек сделает так и проиграет на следующем шаге.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', art: const BartBalloon(pumps: 1, preview: true),
          sub: '${L.t('bartPump')} · +1', rule: L.t('teachBartPlan')),
        DemoTrial(text: '', art: const BartBalloon(pumps: 5, preview: true),
          sub: L.t('bartCash'), rule: L.t('teachBartScout')),
      ];

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == BartPhase.ready);
    void startLevel(int? level) {
      setState(() {
        if (level != null) _ladder.selectForSetup(level);
        _reset();
      });
      _start();
    }
    return _feedbackFlow.withDepartureSave(GameShell(
      attentionPlayfield: _phase == BartPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('bart'),
      onLesson: () => openDemoLesson(context, title: L.t('bart'), trials: _demoTrials()),
      hud: [
        if (g.useLevels)
          HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('label_balloon'), value: '${g.round}/${g.params.balloons}', icon: Icons.circle_outlined),
        HudItem(label: L.t('hud_bank'), value: '${g.bank}', icon: Icons.account_balance_wallet_outlined),
        // «В игре» — сколько потеряется при взрыве прямо сейчас.
        HudItem(label: L.t('hud_atRisk'), value: '${g.pending}', icon: Icons.warning_amber_outlined),
        HudItem(label: L.t('hud_pops'), value: '${g.metrics.popped}', icon: Icons.local_fire_department_outlined),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        classic: !g.useLevels,
        phase: _phase,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/bart', state: widget.state,
          ladder: g.useLevels ? _ladder : null,
          preview: const BartBalloon(pumps: 5, preview: true),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: () => startLevel(g.useLevels ? g.level : null),
        onContinue: () => startLevel(null),
      ),
        ),
      toolbar: _phase == BartPhase.playing
          ? _Buttons(
              onPump: g.popped || g.cashed ? null : _pump,
              onCash: g.popped || g.cashed ? null : _cash,
            )
          : null,
    ));
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.classic,
    required this.phase,
    required this.counted,
    required this.ladder,
    required this.setupLead,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
  });

  final BartGame game;
  final bool classic;
  final BartPhase phase;
  final bool counted;
  final LevelLadder ladder;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case BartPhase.ready:
        final p = game.params;
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text(L.t('bart'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('bartHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('bartLvlParams').replaceAll('{n}', '${p.balloons}').replaceAll('{m}', '${p.maxBurst}'),
              key: const Key('bart-params'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case BartPhase.done:
        final m = game.metrics;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${L.t('hud_bank')}: ${game.bank} · ${L.t('hud_pops')}: ${m.popped}',
            ),
            // Биомаркер показывается числом: это главное, что уносит партия.
            Text(
              '${L.t('bartPump')}: ${m.adjAvgPumps}',
              key: const Key('bart-adj'),
            ),
            const SizedBox(height: 8),
            Text(
              L.t('bartPass'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
        return SizedBox(
          height: height,
          child: classic
                ? LevelResult.adapt(ReportOutcomeAdapter(
                    title: '${L.t('hud_bank')}: ${game.bank}',
                    titleKey: const Key('bart-verdict'),
                    action: GameResultAction(
                      label: L.t('start'),
                      icon: Icons.replay,
                      onTap: onAgain,
                    ),
                    details: details,
                  ))
                : attentionRoundResult(
                    ladder: ladder,
                    passed: game.passed,
                    counted: counted,
                    played: game.level,
                    titleKey: const Key('bart-verdict'),
                    nextLevelKey: const Key('level-next'),
                    retry: onAgain,
                    playOn: onContinue,
                    details: details,
                  ),
        );
      case BartPhase.playing:
        // Размер шара растёт с каждым нажатием — единственная подсказка о том,
        // сколько уже накачано. Про ПРЕДЕЛ она не говорит ничего.
        final scale = MediaQuery.textScalerOf(context);
        final balloonArea = min(240.0, max(0.0, height -
            (scale.scale(28) + scale.scale(16) * 2 + 18)));
        return SizedBox(
          height: height,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: balloonArea,
                  child: Center(
                    child: game.popped
                        ? const Icon(Icons.local_fire_department,
                            key: Key('bart-popped'), size: 96, color: Color(0xFFEF4444))
                        : (game.cashed
                            ? const Icon(Icons.check_circle,
                                key: Key('bart-cashed'), size: 96, color: Color(0xFF22C55E))
                            : BartBalloon(pumps: game.pumps, maxSize: balloonArea)),
                  ),
                ),
                const SizedBox(height: 8),
                Text('${game.pumps}',
                    key: const Key('bart-pumps'),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                Text(
                  game.popped ? L.t('bartPopped') : (game.cashed ? L.t('bartCashed') : L.t('hud_atRisk')),
                  key: const Key('bart-state'),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
    }
  }
}

class BartBalloon extends StatelessWidget {
  const BartBalloon({super.key, required this.pumps, this.preview = false, this.maxSize = 220});

  final int pumps;
  final bool preview;
  final double maxSize;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: Key(preview ? 'bart-setup-balloon' : 'bart-balloon'),
    dimension: min((preview ? 78.0 : 112.0) + pumps * 6.0, 220) *
        min(1.0, maxSize / 220),
    child: const AttentionIllustration(
      asset: 'risk-balloon',
      fallback: CustomPaint(painter: _BalloonPainter()),
    ),
  );
}

class _BalloonPainter extends CustomPainter {
  const _BalloonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    const skin = Color(0xFFF43F5E);
    final body = Path()
      ..moveTo(.5, .86)
      ..cubicTo(.30, .85, .09, .58, .09, .36)
      ..cubicTo(.09, -.10, .91, -.10, .91, .36)
      ..cubicTo(.91, .58, .70, .85, .5, .86)
      ..close();
    canvas.drawPath(body, Paint()..color = skin);
    canvas.drawOval(
      const Rect.fromLTWH(.23, .16, .16, .23),
      Paint()..color = Colors.white.withValues(alpha: .48),
    );
    canvas.drawPath(
      Path()..moveTo(.5, .82)..lineTo(.43, .95)..lineTo(.57, .95)..close(),
      Paint()..color = skin,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BalloonPainter oldDelegate) => false;
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.onPump, required this.onCash});
  final VoidCallback? onPump;
  final VoidCallback? onCash;

  @override
  Widget build(BuildContext context) => AttentionActionRow(children: [
    AttentionAction(
      buttonKey: const Key('bart-pump'),
      onPressed: onPump,
      label: L.t('bartPump'),
      icon: Icons.air,
      latency: 'Flutter/BART',
    ),
    AttentionAction(
      buttonKey: const Key('bart-cash'),
      onPressed: onCash,
      label: L.t('bartCash'),
      icon: Icons.savings_outlined,
      latency: 'Flutter/BART',
    ),
  ]);
}

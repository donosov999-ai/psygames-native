/// PRL — «Смена правил», четырнадцатый экран раздела «Конфликт внимания».
///
/// 🔴 ПРАВИЛО НАЗВАНО СРАЗУ, ДО ПЕРВОЙ ПРОБЫ. Отчёт тестировщицы 15.08.2026:
/// «Что значит скрытно меняется? Как угадать???? Что за тупая игра». Игра,
/// смысл которой не назван, читается как издевательство — поэтому подсказка
/// «угадывать не нужно, нужно замечать» стоит на экране готовности с первого
/// уровня, а не с какого-то порога.
///
/// ⚠️ САМ РАЗВОРОТ ЧЕЛОВЕКУ НЕ ПОКАЗЫВАЕТСЯ — в этом вся проба. На экране нет
/// ни отметки «правило сменилось», ни подсветки «хорошей» карточки: заметить
/// смену можно только по обратной связи.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/game_preset.dart';
import '../../shell/delayed_trial_flow.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/session_report.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/tap_latency.dart';
import '../../shell/attention_controls.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

enum PrlPhase { ready, playing, done }

/// Сколько держится исход, мс. Из веб-версии.
const int prlFeedbackMs = 600;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool prlAutostart = bool.fromEnvironment('AUTOSTART');

class PrlScreen extends StatefulWidget {
  const PrlScreen({super.key, required this.state, this.classic = false, this.preset, this.rnd});

  final SharedState state;

  /// Классический режим: пресет вместо лестницы, исхода нет.
  final bool classic;
  final String? preset;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  @override
  State<PrlScreen> createState() => _PrlScreenState();
}

class _PrlScreenState extends State<PrlScreen> {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const InlineAnswerFeedbackAdapter(keepInputHold: true),
  );
  late LevelLadder _ladder;
  PrlGame? _game;
  PrlPhase _phase = PrlPhase.ready;
  bool _counted = false;
  late final DelayedTrialFlow _feedbackFlow;
  bool _finishing = false;

  late final SessionLaunch _sessionLaunch;

  @override
  void initState() {
    super.initState();
    _sessionLaunch = SessionLaunch.capture();
    _ladder = LevelLadder(gameId: 'prl', store: SharedLevelStore(widget.state), maxLevel: prlMaxLevel);
    _feedbackFlow = DelayedTrialFlow(
      _classic ? null : TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == PrlPhase.playing && !_finishing,
      visibleMs: prlFeedbackMs,
      reveal: _reveal,
      close: _closeTrial,
      capture: (phase, remaining) =>
          snapshotPrl(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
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
    if (prlAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _feedbackFlow.read();
    if (raw == null) return false;
    final saved = restorePrl(raw, _ladder.level, prlFeedbackMs);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = PrlPhase.playing;
    });
    _feedbackFlow.resume(saved.phase, saved.remaining);
    return true;
  }

  void _reset() {
    _feedbackFlow.reset();
    _finishing = false;
    final seed = _feedbackFlow.seed;
    final level = _ladder.level;
    _game = PrlGame(
      level: level,
      classic: _classic,
      preset: _classic ? (prlClassicPresets[_diff] ?? prlClassicPresets['medium']) : null,
      rnd: widget.rnd,
      schedule: seed == null ? null : prlSchedule(PrlLevel.of(level), seed),
    );
    _phase = PrlPhase.ready;
    _counted = false;
  }

  void _start() {
    _game!.begin();
    setState(() => _phase = PrlPhase.playing);
    _feedbackFlow.persist();
  }

  void _choose(Choice c) {
    if (!_feedbackFlow.accepts) return;
    final g = _game!;
    if (g.choose(c) == null) return;
    if (g.params.feedbackDelayMs > 0) _answerFeedback.acceptedInput();
    setState(() {});
    _feedbackFlow.waitForPayout(g.params.feedbackDelayMs);
  }

  void _reveal() {
    final g = _game!;
    setState(g.revealPending);
    final right = g.pending?.rewarded == true;
    unawaited(_answerFeedback.show(
      'answer', right ? 'answer' : null,
      right: right, haptic: !right || g.params.feedbackDelayMs == 0,
    ));
  }

  void _closeTrial() {
    final g = _game!;
    setState(g.closeTrial);
    if (g.finished) unawaited(_finish());
  }

  /// Шаг зарядки — классика (веб: `const classic = isPreset || runMode === 'classic'`):
  /// чистая метрика на стандартных параметрах `DIFF_CFG`, без задержки обратной связи. До
  /// 08.10.2026 натив брал классику только из конструктора, и шаг с адреса — в том числе
  /// замерный «ядро-снимок» `60t-80%` — играл уровневый режим (сторож параметров, 9137fda8).
  bool get _classic => _free || GamePreset.isPreset;

  /// «Свободно» (классика) — выбор на настройке, как у веба (`GameModeSwitch`); иначе уровни.
  late bool _free = widget.classic;

  /// Сложность свободной классики — выбор на настройке.
  late String _diffChoice = widget.preset ?? 'medium';

  /// Выбор режима и сложности — только до начала партии.
  void _pickFree(bool v) {
    if (_phase != PrlPhase.ready || v == _free) return;
    setState(() {
      _free = v;
      _reset();
    });
  }

  void _pickDiff(String d) {
    if (_phase != PrlPhase.ready || d == _diffChoice) return;
    setState(() {
      _diffChoice = d;
      _reset();
    });
  }

  /// Сложность классики — из адреса (`str('diff', 'medium')`), иначе — из конструктора.
  String get _diff => GamePreset.isPreset ? GamePreset.str('diff', _diffChoice) : _diffChoice;

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    var counted = false;
    // ⚠️ В классике лестницы нет вовсе: партия не двигает уровень ни в какую
    // сторону, потому что там нет и уровня. Шаг зарядки — тоже классика, но его партия
    // ПИШЕТСЯ (как у веба): лестница на шаге заморожена и только отдаёт запись и исход.
    if (_classic && !GamePreset.isPreset) {
      // Свободная классика уровня не двигает, но партия — партия (веб `saveSession`): метки —
      // сложность и «Nt-P%», по ним «Оценка» узнаёт классику на стандартных параметрах.
      await SessionReport.send(
        launch: _sessionLaunch,
        gameType: 'prl',
        score: g.bank < 0 ? 0 : g.bank,
        timeSeconds: 0,
        errors: g.metrics.totalErrors,
        difficulty: _diff,
        mode: '${g.params.trialsTotal}t-${(g.params.rewardProb * 100).round()}%',
      );
    } else if (g.passed) {
      counted = await _ladder.win(
        score: g.bank < 0 ? 0 : g.bank, errors: g.metrics.totalErrors,
      );
    } else {
      await _ladder.fail(
        score: g.bank < 0 ? 0 : g.bank, errors: g.metrics.totalErrors,
      );
    }
    await _feedbackFlow.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _counted = counted;
      _phase = PrlPhase.done;
    });
  }

  /// 🔴 КАРТОЧКИ БЕЗ ОТВЕТА — И ЭТО НЕ ПРОПУСК. Верного хода на ОТДЕЛЬНОЙ пробе
  /// здесь нет: выигрывает стратегия. Подписать карточке «верно: так» значило бы
  /// соврать — человек сделает так и проиграет на следующем шаге.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachPrlNoise'),
          art: const SizedBox(width: 260, child: PrlChoices())),
      ];

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == PrlPhase.ready);
    void startLevel(int? level) {
      setState(() {
        if (level != null) _ladder.selectForSetup(level);
        _reset();
      });
      _start();
    }
    final shell = GameShell(
      attentionPlayfield: _phase == PrlPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('prl'),
      onLesson: () => openDemoLesson(context, title: L.t('prl'), trials: _demoTrials()),
      hud: [
        if (!_classic) HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.trials.length}/${g.params.trialsTotal}', icon: Icons.repeat),
        HudItem(label: L.t('hud_bank'), value: '${g.bank}', icon: Icons.account_balance_wallet_outlined),
        // Число разворотов показывается ПОСТФАКТУМ: сам момент смены — нет.
        HudItem(label: L.t('hud_reversals'), value: '${g.blockIndex}', icon: Icons.swap_horiz),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        classic: _classic,
        phase: _phase,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/prl', state: widget.state,
          ladder: _classic ? null : _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 185,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${L.t('hud_bank')}: ${g.bank}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const PrlChoices(),
              ]),
            ),
          ),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: () => startLevel(_classic ? null : g.level),
        onContinue: () => startLevel(null),
        free: _free,
        diff: _diff,
        onFree: _pickFree,
        onDiff: _pickDiff,
      ),
        ),
      toolbar: _phase == PrlPhase.playing ? PrlChoices(onPick: _choose) : null,
    );
    return _feedbackFlow.withDepartureSave(shell);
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
    required this.free,
    required this.diff,
    required this.onFree,
    required this.onDiff,
  });

  final PrlGame game;
  final bool classic;
  final PrlPhase phase;
  final bool counted;
  final LevelLadder ladder;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;
  final bool free;
  final String diff;
  final ValueChanged<bool> onFree;
  final ValueChanged<String> onDiff;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case PrlPhase.ready:
        final p = game.params;
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text(L.t('prl'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            // 🔴 Правило — СРАЗУ: «угадывать не нужно, нужно замечать».
            Text(L.t('lr_prl_reversal_title'),
                key: const Key('prl-rule'),
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(L.t('prlHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('prlLvlParams')
                  .replaceAll('{n}', '${p.trialsTotal}')
                  .replaceAll('{p}', '${(p.rewardProb * 100).round()}')
                  .replaceAll('{a}', '${p.revMin}')
                  .replaceAll('{b}', '${p.revMax}'),
              key: const Key('prl-params'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            // «Уровни / Свободно» и сложность классики — как у веба. Шаг зарядки всегда
            // классика по адресу — выбора там нет.
            if (!GamePreset.isPreset) ...[
              const SizedBox(height: 12),
              SetupChoice<bool>(
                label: L.t('mode'),
                options: [(false, L.t('sudokuModeLevels'), 'prl-mode-levels'), (true, L.t('sudokuModeFree'), 'prl-mode-free')],
                value: free,
                onPick: onFree,
              ),
              const SizedBox(height: 4),
              Text(free ? L.t('prlModeClassic') : L.t('prlModeLevels'),
                  style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
              if (free) ...[
                const SizedBox(height: 8),
                SetupChoice<String>(
                  label: L.t('difficultyLabel'),
                  options: [
                    ('easy', L.t('easy'), 'prl-diff-easy'),
                    ('medium', L.t('medium'), 'prl-diff-medium'),
                    ('hard', L.t('hard'), 'prl-diff-hard'),
                  ],
                  value: diff,
                  onPick: onDiff,
                ),
              ],
            ],
          ],
        );
      case PrlPhase.done:
        final m = game.metrics;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${L.t('hud_bank')}: ${game.bank} · ${L.t('hud_reversals')}: ${m.reversals}',
            ),
            Text(
              L.t('prlPass'),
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
                    titleKey: const Key('prl-verdict'),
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
                    titleKey: const Key('prl-verdict'),
                    nextLevelKey: const Key('level-next'),
                    retry: onAgain,
                    playOn: onContinue,
                    details: details,
                  ),
        );
      case PrlPhase.playing:
        final t = game.pending;
        final revealed = t != null && game.revealed;
        return SizedBox(
          height: height,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${L.t('hud_bank')}: ${game.bank}',
                    key: const Key('prl-live-bank'),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                const SizedBox(height: 24),
                // Пока задержка идёт, коробка исхода ПУСТА — в этом ось сложности.
                SizedBox(
                  height: 72,
                  child: revealed
                      ? Text(
                          t.rewarded ? '+${t.bankDelta}' : '${t.bankDelta}',
                          key: Key(t.rewarded ? 'prl-reward' : 'prl-punish'),
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w900),
                        )
                      : const SizedBox.shrink(key: Key('prl-waiting')),
                ),
                const SizedBox(height: 8),
                // ⚠️ Ни отметки «правило сменилось», ни подсветки «хорошей»
                // карточки на поле нет: заметить смену можно только по исходам.
                Text(L.t('prlNote'),
                    style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
              ],
            ),
          ),
        );
    }
  }
}

class PrlChoices extends StatelessWidget {
  const PrlChoices({super.key, this.onPick});
  final void Function(Choice)? onPick;

  /// Цвета карточек постоянны и к правилу отношения не имеют: «хорошая»
  /// карточка меняется, а цвет — нет, иначе разворот читался бы с экрана.
  static const _colors = {Choice.a: Color(0xFF3B82F6), Choice.b: Color(0xFFF59E0B)};

  @override
  Widget build(BuildContext context) {
    final pick = onPick;
    Widget card(Choice c) {
      final button = SizedBox(
        height: attentionActionHeightOf(context),
        child: FilledButton(
          key: Key('${pick == null ? 'setup-' : ''}prl-choice-${c.name}'),
          onPressed: pick == null ? null : () => pick(c),
          style: attentionControlStyle(context, signal: _colors[c]).copyWith(
            backgroundColor: WidgetStatePropertyAll(_colors[c]),
          ),
          child: Semantics(label: c.name.toUpperCase(), child: const SizedBox.expand()),
        ),
      );
      return pick == null ? button : TapLatency(where: 'Flutter/PRL', child: button);
    }

    return AttentionActionRow(children: [for (final c in Choice.values) card(c)]);
  }
}

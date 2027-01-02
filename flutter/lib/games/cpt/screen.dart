/// CPT — «Поток букв», семнадцатый экран раздела «Конфликт внимания».
///
/// 🔴 ПАРТИЯ ИДЁТ ПО ЧАСАМ, А НЕ ПО ЧИСЛУ ПРОБ: девяносто секунд на любом
/// уровне. Сколько проб в них влезет, решает темп уровня — одна проба стоит ДВА
/// ISI (пауза до буквы плюс окно ответа).
///
/// ⚠️ БУКВА ВИДНА 250 мс, а окно ответа длится полный ISI: человек отвечает по
/// памяти о только что мелькнувшей букве. Гасить окно вместе с буквой значило бы
/// мерить скорость чтения, а не устойчивость внимания.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/reaction_answer.dart';
import '../../shell/tap_latency.dart' show measureStimulusFrame;
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail_phase_timer.dart';
import 'model.dart';
import 'trail_replay.dart';

/// Поля партии для «Оценки» — как веб (`cpt.tsx`, saveSession details). Домен
/// «Устойчивое внимание» читает `rt_variability` — CV-RT (норма 0,20±0,08), три знака,
/// как `Number(cvRt.toFixed(3))` в вебе; без ключа домен молча «средний».
///
/// 🔴 НЕ ОПРЕДЕЛЕНА — НЕ ПИШЕТСЯ. Веб в таком случае пишет число-мусор: пустое плечо он
/// считает нулём, и «Оценка» (`extractMetric`) берёт его как измерение. Нет ключа —
/// домен честно «без данных», а не фантастический z.
Map<String, Object?> cptSessionDetails(CptGame g) {
  final m = g.metrics;
  return {
    'level': g.level,
    if (m.hits > 0) 'mean_rt': m.meanRtMs.round(),
    if (m.hits >= 2) 'rt_variability': double.parse(m.cvRt.toStringAsFixed(3)),
    'n_trials': m.played,
  };
}

/// Длительность шага из его режима: `'<N>min'` → N минут, иначе — уровня. Перенос
/// `presetDurationSec` из `cpt.tsx`: шаг «Оценки» — '2min', зарядки — '4min'.
int cptPresetDurationSec(String mode, int fallbackSec) {
  final m = RegExp(r'^(\d+)min$').firstMatch(mode);
  return m == null ? fallbackSec : int.parse(m.group(1)!) * 60;
}

enum CptPhase { ready, playing, done }

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool cptAutostart = bool.fromEnvironment('AUTOSTART');

/// Цвета стимула. Значения те же, что в веб-версии.
const Map<StimColor, Color> cptColorHex = {
  StimColor.red: Color(0xFFE11D48),
  StimColor.blue: Color(0xFF2563EB),
  StimColor.green: Color(0xFF15803D),
  StimColor.ink: Color(0xFF1F2937),
};

Color cptStimulusInk(BuildContext context, StimColor color) =>
    color == StimColor.ink ? GameColors.of(context).onCell : cptColorHex[color]!;

class CptScreen extends StatefulWidget {
  const CptScreen({super.key, required this.state, this.clock, this.rnd, this.durationSec});

  final SharedState state;
  final int Function()? clock;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  /// Длительность партии. Не задана — 90 секунд уровня.
  final int? durationSec;

  @override
  State<CptScreen> createState() => _CptScreenState();
}

class _CptScreenState extends State<CptScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  CptGame? _game;
  CptPhase _phase = CptPhase.ready;
  bool _letterVisible = false;
  bool _flashWrong = false;
  bool _flashRight = false;
  bool? _boss; // итог боя на вехе; null — боя не было
  bool _counted = false;
  late final TrailPhaseTimer<CptStage> _timer;
  GameTimer? _flashTimer;
  int? _flashDue;
  bool _finishing = false;
  static const _flashDurationMs = 220;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'cpt', store: SharedLevelStore(widget.state), maxLevel: cptMaxLevel);
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == CptPhase.playing && !_finishing,
      capture: (phase, remaining) => snapshotCpt(
        _game!,
        phase,
        remaining,
        usedLesson: LessonUsed.inRound,
        flashRight: _flashRight ? true : (_flashWrong ? false : null),
        flashMs: _flashDue == null ? 0 : max(0, _flashDue! - gameNow()),
      ),
      advance: _advanceStage,
    );
    _boot();
  }

  @override
  void dispose() {
    _timer.dispose();
    _flashTimer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  void _cancelAll() {
    _timer.reset();
    _flashTimer?.cancel();
    _flashDue = null;
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (cptAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restoreCpt(
      raw, _ladder.level, _game!.durationSec, _flashDurationMs, widget.clock ?? gameNow,
    );
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = CptPhase.playing;
      _letterVisible = saved.stage == CptStage.visible;
    });
    final right = saved.flashRight;
    if (right != null && saved.flashMs > 0) _showFlash(right, saved.flashMs);
    _timer.arm(saved.stage, saved.remainingMs);
    return true;
  }

  void _reset() {
    _cancelAll();
    _finishing = false;
    final level = _ladder.level;
    final normalDuration = CptLevel.of(level).durationSec;
    final duration = widget.durationSec ??
        (GamePreset.isPreset ? cptPresetDurationSec(GamePreset.str('mode'), normalDuration) : normalDuration);
    _game = CptGame(
      level: level,
      rnd: widget.rnd,
      nowMs: widget.clock ?? gameNow,
      // Шаг «Оценки» и зарядки задаёт длительность режимом ('2min'), как в вебе.
      durationOverrideSec: duration,
      schedule: _timer.tracking ? cptSchedule(level, duration, widget.rnd ?? Random()) : null,
    );
    _phase = CptPhase.ready;
    _counted = false;
    _boss = null;
    _letterVisible = false;
    _flashWrong = false;
    _flashRight = false;
  }

  void _start() {
    _game!.begin();
    setState(() {
      _phase = CptPhase.playing;
      _letterVisible = false;
    });
    _schedule();
  }

  void _schedule() {
    final g = _game!;
    if (!mounted || _phase != CptPhase.playing) return;
    if (g.timeUp) {
      unawaited(_finish());
      return;
    }
    _timer.arm(CptStage.gap, g.nextIsiMs());
  }

  void _advanceStage(CptStage stage) {
    final g = _game!;
    switch (stage) {
      case CptStage.gap:
        setState(() {
          g.showNext();
          _letterVisible = true;
        });
        measureStimulusFrame('Flutter/CPT');
        _timer.arm(CptStage.visible, cptStimDurationMs);
      case CptStage.visible:
        setState(() => _letterVisible = false);
        _timer.arm(
          CptStage.response,
          max(0, g.trialWindowMs - cptStimDurationMs - _timer.latenessMs),
        );
      case CptStage.response:
        final trial = g.current;
        if (trial != null && !trial.responded && trial.isTarget) _flash(false);
        setState(g.closeTrial);
        _schedule();
    }
  }

  void _tap() {
    if (!_timer.accepts(CptStage.visible) && !_timer.accepts(CptStage.response)) return;
    final g = _game!;
    final t = g.current;
    if (t == null) return;
    if (!g.tap()) return;
    _flash(t.isTarget);
    _timer.persist();
  }

  void _flash(bool right) {
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    _showFlash(right, _flashDurationMs);
  }

  void _showFlash(bool right, int remainingMs) {
    _flashTimer?.cancel();
    _flashDue = gameNow() + remainingMs;
    setState(() {
      _flashRight = right;
      _flashWrong = !right;
    });
    _flashTimer = gameTimeout(Duration(milliseconds: remainingMs), () {
      if (!mounted) return;
      _flashDue = null;
      setState(() {
        _flashRight = false;
        _flashWrong = false;
      });
      _timer.persist();
    });
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _cancelAll();
    // Охраны от нажатия, пока пишется победа, здесь НЕ нужно, в отличие от соседей: `_finish`
    // зовётся только из `_schedule` после `closeTrial`, проба уже закрыта (`current == null`),
    // и `_tap` такое нажатие не берёт.
    // 🔴 Оборванная партия уровень НЕ ДВИГАЕТ — ни вверх, ни вниз.
    final verdict = g.passed;
    final errors = g.metrics.omissions + g.metrics.commissions;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «тапни гласную», потом итог.
    bool? boss;
    var counted = false;
    if (verdict == true) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.oddletter,
          color: const Color(0xFF0F4C75),
          win: () => _ladder.win(score: g.score, timeSeconds: g.elapsedSec.round(), errors: errors, details: cptSessionDetails(g)));
      boss = outcome.boss;
      counted = outcome.counted;
    } else if (verdict == false) {
      await _ladder.fail(score: g.score, timeSeconds: g.elapsedSec.round(), errors: errors, details: cptSessionDetails(g));
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = CptPhase.done;
      _boss = boss;
      _counted = counted;
    });
  }

  /// Примеры разбора: мишень, обманка и (на уровнях с цветом) мишенная буква
  /// НЕ того цвета. Что «перед этим было» — в подписи: в режиме AX верность
  /// ответа решает предыдущая буква, а не текущая.
  List<DemoTrial> _demoTrials() {
    final g = _game!;
    final p = g.params;
    final rule = cptRulesText(p, g.level);
    final ax = p.mode == CptMode.ax;
    return [
      for (final e in cptDemoTrials(p))
        DemoTrial(
          text: e.stim.letter,
          color: cptStimulusInk(context, e.stim.color),
          sub: ax ? L.t('cptPrevLetter').replaceAll('{letter}', e.prev) : null,
          answer: e.stim.isTarget ? L.t('demoPress') : L.t('demoHold'),
          rule: rule,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final m = g.metrics;
    final left = (g.durationSec - g.elapsedSec).clamp(0, g.durationSec.toDouble());
    final home = showPersonalGameHome(_phase == CptPhase.ready);
    final example = home ? cptDemoTrials(g.params).first.stim : null;
    void startLevel(int? level) {
      setState(() {
        if (level != null) _ladder.selectForSetup(level);
        _reset();
      });
      _start();
    }
    return _timer.withDepartureSave(GameShell(
      attentionPlayfield: _phase == CptPhase.playing,
      allowPause: !home,
      timeProgress: _phase == CptPhase.playing
          ? GameTimeProgress(
              elapsedMs: (g.elapsedSec * 1000).round(),
              totalMs: g.durationSec * 1000,
            )
          : null,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(gameId: 'cpt', level: _ladder.level, state: widget.state, calm: _phase != CptPhase.playing),
      title: L.t('cpt'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('timeLeftLabel'), value: '${left.round()}', icon: Icons.timer_outlined),
        HudItem(label: L.t('hud_correct'), value: '${m.hits}', icon: Icons.check),
        HudItem(label: L.t('hud_missed'), value: '${m.omissions}', icon: Icons.visibility_off_outlined),
        HudItem(label: L.t('hud_false'), value: '${m.commissions}', icon: Icons.close),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(context, title: L.t('cpt'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        phase: _phase,
        letterVisible: _letterVisible,
        flashRight: _flashRight,
        flashWrong: _flashWrong,
        boss: _boss,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/cpt', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: _CptGlyph(letter: example!.letter, color: example.color),
          ),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: () => startLevel(g.level),
        onContinue: () => startLevel(null),
      ),
        ),
      toolbar: _phase == CptPhase.playing ? _TapButton(onTap: _tap) : null,
    ));
  }
}

/// 🔴 ПРАВИЛО УРОВНЯ ОДНОЙ СТРОКОЙ — И ПАРТИЯ, И РАЗБОР ЗОВУТ ЭТУ ФУНКЦИЮ.
///
/// Правило CPT меняется с уровнем: «жми на каждую X» → «X только после A» →
/// «только КРАСНАЯ {letter} после A». Разбор со своей копией этого текста
/// однажды разошёлся бы с экраном — и объяснял бы другое упражнение.
String cptRulesText(CptLevel p, int level) {
  if (p.colorRule) return L.t('cptLvlParamsColor').replaceAll('{letter}', p.target);
  if (p.target != 'X') return L.t('cptLvlParamsLetter').replaceAll('{letter}', p.target);
  if (p.mode == CptMode.ax) {
    return level >= 11 ? L.t('cptLvlParamsAXHard') : L.t('cptLvlParamsAX');
  }
  return L.t('cptLvlParamsX');
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.letterVisible,
    required this.flashRight,
    required this.flashWrong,
    required this.boss,
    required this.counted,
    required this.ladder,
    required this.setupLead,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
  });

  final CptGame game;
  final CptPhase phase;
  final bool letterVisible;
  final bool flashRight;
  final bool flashWrong;
  final bool? boss;
  final bool counted;
  final LevelLadder ladder;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;

  /// Строка правил уровня: у каждой ступени своя, и она называет, ЧТО поменялось.
  String get _rules => cptRulesText(game.params, game.level);

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case CptPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(_rules, key: const Key('cpt-rules'), textAlign: TextAlign.center),
            if (game.params.colorRule) ...[
              const SizedBox(height: 6),
              Text(L.t('cptTapColor').replaceAll('{letter}', game.params.target),
                  key: const Key('cpt-color-rule'),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center),
            ],
          ],
        );
      case CptPhase.done:
        final m = game.metrics;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${L.t('hud_correct')}: ${m.hits} · ${L.t('hud_missed')}: ${m.omissions} · '
              '${L.t('hud_false')}: ${m.commissions}',
            ),
            Text(
              '${L.t('hud_trials')}: ${m.played}',
              key: const Key('cpt-played'),
            ),
            BossOutcomeLine(boss),
            const SizedBox(height: 8),
            Text(
              L.t('cptPass'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
        return SizedBox(
          height: height,
          child: game.passed == null
                ? LevelResult.adapt(ReportOutcomeAdapter(
                    title: L.t('hud_trials'),
                    titleKey: const Key('cpt-verdict'),
                    action: GameResultAction(
                      label: L.t('start'),
                      icon: Icons.replay,
                      onTap: onAgain,
                    ),
                    details: details,
                  ))
                : attentionRoundResult(
                    ladder: ladder,
                    passed: game.passed!,
                    counted: counted,
                    played: game.level,
                    titleKey: const Key('cpt-verdict'),
                    nextLevelKey: const Key('level-next'),
                    retry: onAgain,
                    playOn: onContinue,
                    details: details,
                  ),
        );
      case CptPhase.playing:
        final t = game.current;
        return SizedBox(
          height: height,
          child: Column(children: [
            CptTargetCue(game.params),
            Expanded(child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 160,
                  child: Center(
                    child: (letterVisible && t != null)
                        ? _CptGlyph(
                            letter: t.letter,
                            color: t.color,
                            glyphKey: Key('cpt-letter-${t.letter}-${t.color.name}'),
                          )
                        : const SizedBox.shrink(key: Key('cpt-blank')),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 32,
                  child: flashRight
                      ? const Icon(Icons.check_circle, color: Color(0xFF22C55E), key: Key('cpt-right'))
                      : (flashWrong
                          ? const Icon(Icons.cancel, color: Color(0xFFEF4444), key: Key('cpt-wrong'))
                          : const SizedBox.shrink()),
                ),
              ],
            ),
            )),
          ]),
        );
    }
  }
}

/// КАКАЯ БУКВА — МИШЕНЬ, видно всю партию (отчёт ed52d291, 02.01.2027: «не очевидно, что мишень»).
///
/// Правило стояло только на экране перед партией, а в партии кнопка говорила «Мишень» и не говорила
/// какая. Строка не мигает и не меняет высоту: «Мишень: X», с уровней пары — «Мишень: A → X», цвет
/// буквы — цвет правила.
class CptTargetCue extends StatelessWidget {
  const CptTargetCue(this.params, {super.key});
  final CptLevel params;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final style = TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink);
    final pair = params.mode == CptMode.ax;
    return Semantics(
      label: '${L.t('cptTapBtn')}: ${pair ? 'A, ' : ''}${params.target}',
      excludeSemantics: true,
      child: Padding(
        key: const Key('cpt-target-cue'),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('${L.t('cptTapBtn')}: ', style: style.copyWith(fontSize: 16, fontWeight: FontWeight.w600)),
            if (pair) ...[
              Text('A', style: style),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.arrow_forward_rounded, size: 20, color: ink),
              ),
            ],
            Text(params.target, style: params.colorRule ? style.copyWith(color: cptStimulusInk(context, StimColor.red)) : style),
          ]),
        ),
      ),
    );
  }
}

class _CptGlyph extends StatelessWidget {
  const _CptGlyph({required this.letter, required this.color, this.glyphKey});

  final String letter;
  final StimColor color;
  final Key? glyphKey;

  @override
  Widget build(BuildContext context) => Text(
    letter,
    key: glyphKey,
    style: TextStyle(
      fontSize: 120,
      fontWeight: FontWeight.w800,
      color: cptStimulusInk(context, color),
    ),
  );
}

class _TapButton extends StatelessWidget {
  const _TapButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ReactionAnswerBar(children: [
    ReactionAnswerButton.target(
      attentionStyle: true,
      controlKey: const Key('cpt-tap'),
      onPressed: onTap,
      latencySource: 'Flutter/CPT',
    ),
  ]);
}

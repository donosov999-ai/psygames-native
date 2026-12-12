/// ANT — «Сети внимания», двенадцатый экран раздела «Конфликт внимания» на Flutter.
///
/// 🔴 ПОСЛЕДОВАТЕЛЬНОСТЬ ПРОБЫ ЗДЕСЬ И ЕСТЬ МЕТОДИКА, а не оформление:
/// пред-пауза (400 мс + разброс уровня) → подсказка на 100 мс → пустой экран
/// (300 мс + разброс, а без подсказки 400 мс + разброс) → мишень. Отсчёт идёт
/// ОТ МИШЕНИ: посчитай от начала пробы — и в каждое время попадут обе паузы,
/// которые к сетям внимания отношения не имеют, зато гуляют на сотни
/// миллисекунд и растут с уровнем.
///
/// ⚠️ Пауза «без подсказки» длиннее ровно на время подсказки. Иначе пробы без
/// подсказки приходили бы раньше остальных, и alerting мерил бы разницу в
/// МОМЕНТЕ появления мишени, а не в готовности к ней.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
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

enum AntPhase { ready, playing, done }

/// Пауза на отклик после ответа, мс. Из веб-версии.
const int antFeedbackMs = 350;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool antAutostart = bool.fromEnvironment('AUTOSTART');

class AntScreen extends StatefulWidget {
  const AntScreen({super.key, required this.state, this.clock, this.rnd});

  final SharedState state;
  final int Function()? clock;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  @override
  State<AntScreen> createState() => _AntScreenState();
}

class _AntScreenState extends State<AntScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  AntGame? _game;
  AntPhase _phase = AntPhase.ready;
  AntOutcome? _flash;
  bool _cueVisible = false;
  late final TrailPhaseTimer<AntStage> _timer;
  bool _finishing = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'ant', store: SharedLevelStore(widget.state), maxLevel: antMaxLevel);
    _timer = TrailPhaseTimer(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == AntPhase.playing && !_finishing,
      capture: (phase, remaining) =>
          snapshotAnt(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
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
    if (antAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _timer.read();
    if (raw == null) return false;
    final saved = restoreAnt(raw, _ladder.level, antFeedbackMs, widget.clock ?? gameNow);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = AntPhase.playing;
      _flash = saved.flash;
      _cueVisible = saved.stage == AntStage.cue;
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
    _game = AntGame(
      level: level,
      rnd: widget.rnd,
      nowMs: widget.clock ?? gameNow,
      schedule: _timer.tracking ? antSchedule(AntLevel.of(level), widget.rnd ?? Random()) : null,
    );
    _phase = AntPhase.ready;
    _flash = null;
    _cueVisible = false;
    _passed = false;
    _counted = false;
  }

  void _start() {
    _game!.begin();
    setState(() {
      _phase = AntPhase.playing;
      _flash = null;
    });
    _nextTrial();
  }

  /// Примеры разбора: подсказка ЕСТЬ и подсказки НЕТ, конфликтная и
  /// согласованная проба. Отвечаем всегда по СРЕДНЕЙ стрелке.
  List<DemoTrial> _demoTrials() => [
        for (final t in antDemoTrials())
          DemoTrial(
            text: '',
            art: AntField(trial: t),
            answer: t.dir == Direction.left ? L.t('a11yLeft') : L.t('a11yRight'),
            ruleKey: 'hint_center_arrow',
          ),
      ];

  void _nextTrial() {
    final g = _game!;
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _cueVisible = false;
      _flash = null;
    });
    _timer.arm(AntStage.fixation, g.preDelayMs());
  }

  void _advanceStage(AntStage stage) {
    final g = _game!;
    final cue = g.trial!.cue;
    switch (stage) {
      case AntStage.fixation:
        if (cue == CueType.none) {
          // A no-cue trial stays blank for the duration a cue would occupy.
          _timer.arm(AntStage.blank, g.blankMs(cue));
        } else {
          setState(() => _cueVisible = true);
          _timer.arm(AntStage.cue, AntGame.cueMs);
        }
      case AntStage.cue:
        setState(() => _cueVisible = false);
        _timer.arm(AntStage.blank, g.blankMs(cue));
      case AntStage.blank:
        _showTarget();
      case AntStage.response:
        _after(g.timeout());
      case AntStage.feedback:
        _nextTrial();
    }
  }

  void _showTarget() {
    if (!mounted || _phase != AntPhase.playing) return;
    final g = _game!;
    setState(g.showTarget);
    // Замер: отметка показа уже поставлена в showTarget(), меряем до кадра.
    measureStimulusFrame('Flutter/ANT');
    _timer.arm(AntStage.response, g.params.windowMs);
  }

  void _answer(Direction d) {
    if (!_timer.accepts(AntStage.response)) return;
    final g = _game!;
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, последняя мишень на экране, и нажатие сдало бы партию
    // второй раз.
    if (!g.targetShown || g.finished) return;
    _after(g.answer(d));
  }

  void _after(AntOutcome outcome) {
    final right = outcome == AntOutcome.hit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _timer.arm(AntStage.feedback, antFeedbackMs);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer.reset();
    final passed = g.accuracy >= antPassAccuracy;
    final seconds = g.elapsedSeconds.round();
    final networks = g.networks;
    final cues = g.records.map((r) => r.cue).toSet();
    final congruences = g.records.map((r) => r.cong).toSet();
    final details = _timer.tracking ? {
      'level': g.level,
      ...g.params.condition,
      'mean_rt': ?g.meanRtMs,
      if (cues.containsAll([CueType.none, CueType.double_]))
        'alerting_ms': networks.alertingMs,
      if (cues.containsAll([CueType.center, CueType.spatial]))
        'orienting_ms': networks.orientingMs,
      if (congruences.containsAll([Congruence.incongruent, Congruence.congruent]))
        'executive_ms': networks.executiveMs,
    } : null;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.gonogo,
          color: const Color(0xFF005C97),
          win: () => _ladder.win(score: g.hits * 10, timeSeconds: seconds, errors: g.errors, details: details));
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail(score: g.hits * 10, timeSeconds: seconds, errors: g.errors, details: details);
    }
    await _timer.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = AntPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == AntPhase.ready);
    return _timer.withDepartureSave(GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('ant'),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        HudItem(label: L.t('reaction'), value: '${g.meanRtMs ?? 0}', icon: Icons.bolt),
      ],
      onLesson: _game == null
          ? null
          : () => openDemoLesson(context, title: L.t('ant'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        cueVisible: _cueVisible,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/ant', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: AntField(
              trial: antDemoTrials().last,
              cueVisible: false,
              preview: true,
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
        ),
      toolbar: _phase == AntPhase.playing ? _Answers(onPick: _answer) : null,
    ));
  }
}

/// 🔴 ПОЛЕ ЦЕЛИКОМ ОТДЕЛЬНЫМ ВИДЖЕТОМ — ЧТОБЫ РАЗБОР ПОКАЗЫВАЛ ТО ЖЕ САМОЕ.
///
/// Две строки — верх и низ: мишень приходит в одну из них, и пространственная
/// подсказка показывает, в какую. От точки фиксации между ними и меряется
/// «ориентир» — одна из трёх сетей, ради которых упражнение существует.
/// Разбор с одной строкой показывал бы задачу без ориентирования.
class AntField extends StatelessWidget {
  const AntField({
    super.key,
    required this.trial,
    this.cueVisible = true,
    this.targetShown = true,
    this.preview = false,
  });

  final AntTrial trial;
  final bool cueVisible;
  final bool targetShown;
  final bool preview;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AntRow(
            slot: preview ? 'setup-top' : 'top',
            active: trial.pos == Position.top,
            trial: trial,
            cueVisible: cueVisible,
            targetShown: targetShown,
          ),
          const SizedBox(height: 24),
          Text('+', key: Key(preview ? 'setup-ant-fixation' : 'ant-fixation'),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
          const SizedBox(height: 24),
          AntRow(
            slot: preview ? 'setup-bottom' : 'bottom',
            active: trial.pos == Position.bottom,
            trial: trial,
            cueVisible: cueVisible,
            targetShown: targetShown,
          ),
        ],
      );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.flash,
    required this.cueVisible,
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

  final AntGame game;
  final AntPhase phase;
  final AntOutcome? flash;
  final bool cueVisible;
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

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case AntPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('hint_center_arrow'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('antLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{p}', '${(antIncongruentProb * 100).round()}')
                  .replaceAll('{w}', (game.params.windowMs / 1000).toStringAsFixed(1)),
              key: const Key('ant-params'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case AntPhase.done:
        final n = game.networks;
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
            titleKey: const Key('ant-verdict'),
            details: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${L.t('hud_correct')}: ${game.hits}/${game.trialsTotal}',
                  ),
                  // Три сети — рядом и подписаны каждая своим именем: общее имя не дало
                  // бы понять, какая из трёх просела.
                  Text(
                    '${L.t('hud_netAlerting')}: ${n.alertingMs} ${L.t('msShort')}',
                    key: const Key('ant-alerting'),
                  ),
                  Text(
                    '${L.t('hud_netOrienting')}: ${n.orientingMs} ${L.t('msShort')}',
                    key: const Key('ant-orienting'),
                  ),
                  Text(
                    '${L.t('hud_netExecutive')}: ${n.executiveMs} ${L.t('msShort')}',
                    key: const Key('ant-executive'),
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case AntPhase.playing:
        final t = game.trial!;
        final shown = game.targetShown;
        final roles = GameColors.of(context);
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AntField(trial: t, cueVisible: cueVisible, targetShown: shown),
              const SizedBox(height: 16),
              SizedBox(
                height: 28,
                child: switch (flash) {
                  AntOutcome.hit => Icon(Icons.check_circle, color: roles.correct, key: const Key('ant-hit')),
                  AntOutcome.wrong => Icon(Icons.cancel, color: roles.wrong, key: const Key('ant-wrong')),
                  AntOutcome.miss => Icon(Icons.timer_off, color: roles.wrong, key: const Key('ant-miss')),
                  null => const SizedBox.shrink(),
                },
              ),
            ],
          ),
        );
    }
  }
}

/// Одна строка поля: подсказка над ней и, если мишень пришла сюда, сами стрелки.
class AntRow extends StatelessWidget {
  const AntRow({
    super.key,
    required this.slot,
    required this.active,
    required this.trial,
    required this.cueVisible,
    required this.targetShown,
  });

  final String slot;
  final bool active;
  final AntTrial trial;
  final bool cueVisible;
  final bool targetShown;

  /// Показывать ли звёздочку подсказки над ЭТОЙ строкой.
  ///
  /// ⚠️ Пространственная подсказка стоит только над той строкой, куда придёт
  /// мишень, — в этом и весь её смысл. Двойная — над обеими: она говорит
  /// «сейчас», но не говорит «где».
  bool get _cueHere {
    if (!cueVisible) return false;
    switch (trial.cue) {
      case CueType.none:
        return false;
      case CueType.center:
        return false;
      case CueType.double_:
        return true;
      case CueType.spatial:
        return active;
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Center(
          child: _cueHere
              ? Text('*', key: Key('ant-cue-$slot'), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900))
              : (active && targetShown
                  ? _Arrows(trial: trial, slot: slot)
                  : const SizedBox.shrink()),
        ),
      );
}

/// Пять стрелок: цель в середине, по две с каждой стороны.
class _Arrows extends StatelessWidget {
  const _Arrows({required this.trial, required this.slot});
  final AntTrial trial;
  final String slot;

  static const _left = '◀';
  static const _right = '▶';
  static const _flat = '—';

  String _glyph(Direction d) => d == Direction.left ? _left : _right;

  @override
  Widget build(BuildContext context) {
    final f = trial.flankers;
    // Нейтральная проба: вместо флангов чёрточки. Флангов НЕТ, а не «они
    // смотрят куда-то» — отсутствие флангов и есть отсутствие конфликта.
    final side = f == null ? [_flat, _flat] : [_glyph(f[0]), _glyph(f[1])];
    final side2 = f == null ? [_flat, _flat] : [_glyph(f[2]), _glyph(f[3])];
    return Row(
      key: Key('ant-target-$slot'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final g in side) _Glyph(g),
        _Glyph(_glyph(trial.dir), key: Key('ant-center-${trial.dir.name}')),
        for (final g in side2) _Glyph(g),
      ],
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          text,
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: GameColors.of(context).onCell),
        ),
      );
}

ButtonStyle _answerStyle(BuildContext context) {
  final aurora = Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
  final roles = GameColors.of(context);
  return FilledButton.styleFrom(
    padding: EdgeInsets.zero,
    backgroundColor: aurora ? roles.cell : null,
    foregroundColor: aurora ? roles.onCell : null,
    side: aurora ? BorderSide(color: roles.boardLine) : null,
  );
}

class _Answers extends StatelessWidget {
  const _Answers({required this.onPick});
  final void Function(Direction) onPick;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(child: _Btn(label: '◀', side: Direction.left, onPick: onPick)),
            const SizedBox(width: 8),
            Expanded(child: _Btn(label: '▶', side: Direction.right, onPick: onPick)),
          ],
        ),
      );
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, required this.side, required this.onPick});
  final String label;
  final Direction side;
  final void Function(Direction) onPick;

  @override
  Widget build(BuildContext context) => TapLatency(
        where: 'Flutter/ANT',
        child: SizedBox(
          height: 56,
          child: FilledButton(
            key: Key('ant-answer-${side.name}'),
            onPressed: () => onPick(side),
            style: _answerStyle(context),
            child: FittedBox(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22))),
          ),
        ),
      );
}

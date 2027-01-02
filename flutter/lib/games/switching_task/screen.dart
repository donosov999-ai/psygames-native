/// «Переключение задач» — девятый экран раздела «Конфликт внимания» на Flutter.
///
/// 🔴 ЧТО ГЛАВНОЕ ПРИ ПЕРЕЕЗДЕ — ЦЕНА ПЕРЕКЛЮЧЕНИЯ. Это РАЗНОСТЬ времён switch- и
/// repeat-проб, и она чувствительна к тому, от какого момента идёт отсчёт. Считаем
/// оттуда же, откуда веб-версия: от показа стимула (`showStimulus`), а не от
/// планирования таймера и не от конца паузы.
///
/// ⚠️ Плашка правила стоит ВНЕ ПОТОКА (`Stack` + `Positioned`) по той же причине,
/// что в веб-версии: участвуя в центрировании, она сдвигала коробку стимула вниз
/// (293 против 237…249).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/phased_trail_flow.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

import '../../shell/tap_latency.dart';
import '../../shell/attention_controls.dart';
import 'model.dart';
import 'trail_replay.dart';

/// Поля партии для «Оценки» — как веб (`switching-task.tsx`, saveSession details). Домен
/// «Гибкость» читает `switch_cost_ms` (норма 150±80); без ключа домен молча «средний».
/// Формула — `switchCostMs`, та же, что в вебе и в итоге партии.
///
/// 🔴 НЕ ОПРЕДЕЛЕНА — НЕ ПИШЕТСЯ. Веб в таком случае пишет число-мусор: пустое плечо он
/// считает нулём, и «Оценка» (`extractMetric`) берёт его как измерение. Нет ключа —
/// домен честно «без данных», а не фантастический z.
Map<String, Object?> switchingSessionDetails(SwitchingGame g) {
  final rt = g.meanRtMs;
  return {
    'level': g.level,
    'mean_rt': ?rt,
    if (g.switchRts.isNotEmpty && g.repeatRts.isNotEmpty) 'switch_cost_ms': g.switchCost,
    'n_trials': g.trialsTotal,
  };
}

enum SwitchPhase { ready, playing, done }

/// Порог прохода уровня — 80 % верных, как в веб-версии (`accuracy >= 0.8`).
const double switchingPassAccuracy = 0.8;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool switchingAutostart = bool.fromEnvironment('AUTOSTART');

/// Режим стимула из адреса — как веб (`str('stimMode', 'mix')`): ссылка или шаг зарядки
/// задают материал партии. До 07.10.2026 натив параметр не читал, и адрес с `num3` молча
/// открывал «цифру+букву» (сторож параметров, задача b02a91c2). Неизвестное имя — режим
/// экрана, а не падение.
StimMode switchingStimMode(StimMode fallback) => StimMode.values.asNameMap()[GamePreset.str('stimMode')] ?? fallback;

/// Подпись режима на выборе — тем же словом, что у веба (`switchMode_<режим>`). Ключи
/// написаны целиком: составленный из кусков ключ сборщик словаря не находит.
String switchModeLabel(StimMode m) => switch (m) {
      StimMode.mix => L.t('switchMode_mix'),
      StimMode.num2 => L.t('switchMode_num2'),
      StimMode.num3 => L.t('switchMode_num3'),
      StimMode.letters => L.t('switchMode_letters'),
    };

/// Что показывает плашка «ОЦЕНИ» и что написано на кнопках.
class TaskMeta {
  const TaskMeta({required this.cue, required this.left, required this.right, required this.icon, required this.color});
  final String cue;
  final String left;
  final String right;
  final IconData icon;
  final Color color;
}

TaskMeta taskMeta(StimMode mode, int idx) {
  switch (mode) {
    case StimMode.mix:
      return idx == 0
          ? TaskMeta(cue: L.t('cueNumber'), left: L.t('ansOdd'), right: L.t('ansEven'), icon: Icons.calculate_outlined, color: const Color(0xFF3B82F6))
          : TaskMeta(cue: L.t('cueLetter'), left: L.t('ansVowel'), right: L.t('ansConsonant'), icon: Icons.text_fields, color: const Color(0xFFF59E0B));
    case StimMode.num2:
    case StimMode.num3:
      final mid = midFor(mode);
      return idx == 0
          ? TaskMeta(cue: L.t('cueParity'), left: L.t('ansOdd'), right: L.t('ansEven'), icon: Icons.calculate_outlined, color: const Color(0xFF3B82F6))
          // Подписи «< 50» и «≥ 500» — числа, а не текст: перевода не требуют и
          // сами называют порог, который у num2 и num3 разный.
          : TaskMeta(cue: L.t('cueSize'), left: '< $mid', right: '≥ $mid', icon: Icons.straighten, color: const Color(0xFF10B981));
    case StimMode.letters:
      return idx == 0
          ? TaskMeta(cue: L.t('cueVowelQ'), left: L.t('ansVowel'), right: L.t('ansConsonant'), icon: Icons.text_fields, color: const Color(0xFFF59E0B))
          : TaskMeta(cue: L.t('cueHalf'), left: 'A–M', right: 'N–Z', icon: Icons.swap_horiz, color: const Color(0xFF8B5CF6));
  }
}

class SwitchingTaskScreen extends StatefulWidget {
  const SwitchingTaskScreen({super.key, required this.state, this.mode = StimMode.mix, this.clock, this.extended = false});

  final SharedState state;
  final bool extended;

  /// Чем показывать стимул, пока его не задал адрес (`stimMode`) или выбор на экране.
  /// Режим — не ось сложности, а другой материал.
  final StimMode mode;
  final int Function()? clock;

  @override
  State<SwitchingTaskScreen> createState() => _SwitchingTaskScreenState();
}

class _SwitchingTaskScreenState extends State<SwitchingTaskScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  SwitchingGame? _game;
  SwitchPhase _phase = SwitchPhase.ready;
  SwitchOutcome? _flash;
  late final PhasedTrailFlow<SwitchTrial> _flow;
  bool _introOpen = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  /// Материал партии: адрес, затем выбор на экране настройки, как у веба.
  late StimMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = switchingStimMode(widget.mode);
    _flow = PhasedTrailFlow(
      TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      now: _now,
      active: () => mounted && _phase == SwitchPhase.playing,
      render: () => setState(() {}),
      onVisibleStimulus: () => measureStimulusFrame('Flutter/SwitchingTask'),
      onTimeout: (elapsed) => _after(_game!.timeout(), elapsedMs: elapsed),
      onFinish: _finish,
      encodeTrial: (trial) => encodeSwitchTrial(trial, _mode),
    );
    _ladder = LevelLadder(gameId: widget.extended ? 'switching_task_extended' : 'switching_task', store: SharedLevelStore(widget.state), maxLevel: widget.extended ? switchingExtraLevels : 999);
    _boot();
  }

  /// Выбор материала — только до начала партии: смена посреди неё смешала бы пробы
  /// двух режимов в одну цену переключения.
  void _pickMode(StimMode m) {
    if (_phase != SwitchPhase.ready || m == _mode) return;
    setState(() {
      _mode = m;
      _reset();
    });
  }

  @override
  void dispose() {
    _flow.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (switchingAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  int _now() => widget.clock?.call() ?? gameNow();

  bool _restoreTrail() {
    final saved = _flow.read();
    if (saved == null) return false;
    final restored = restoreSwitching(saved, _ladder.level, _mode, _now);
    if (restored == null) return false;
    setState(() {
      _game = restored.game;
      _phase = SwitchPhase.playing;
    });
    _flow.reset(restored.game);
    _flow.resume(restored.attempt);
    return true;
  }

  /// Лестница поднялась этой партией — кнопка ведёт на новый уровень и сразу его начинает, как
  /// «Дальше» у Струпа и `nextNow` веба. «Ещё раз» после победы читалось как повтор (отзыв ec36e399).
  void _reset() {
    final seed = _flow.seed;
    final level = _ladder.level;
    final standard = SwitchLevel.of(level, extended: widget.extended).trials;
    final trials = GamePreset.isPreset ? GamePreset.num('trials', standard) : null;
    // Шаг «Оценки» и зарядки задаёт длину партии, как в вебе (`num('trials', p.trials)`).
    _game = SwitchingGame(
        level: level,
        extended: widget.extended,
        mode: _mode,
        nowMs: _now,
        trialsOverride: trials,
        schedule: seed == null ? null : switchingSchedule(level, trials ?? standard, _mode, seed));
    _flow.reset(_game!);
    _phase = SwitchPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  Future<void> _openLesson() async {
    final canPractice = !widget.extended && showPersonalGameHome(_phase == SwitchPhase.ready) &&
        !GamePreset.isWarmup && _ladder.level == 1 && _mode == StimMode.mix;
    if (!canPractice) {
      await openDemoLesson(context, title: L.t('switchingTask'), trials: _demoTrials());
      return;
    }
    if (_introOpen) return;
    _introOpen = true;
    final choice = await askDemoOrPractice(context, 'switching');
    if (!mounted) { _introOpen = false; return; }
    if (choice == 'demo') {
      await openDemoLesson(context, title: L.t('switchingTask'), trials: _demoTrials());
    } else if (choice == 'practice') {
      final completed = await showPracticeDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _SwitchingIntro(mode: _mode));
      if (mounted && completed == true) _start();
    }
    _introOpen = false;
  }

  void _start() {
    _game!.begin();
    setState(() {
      _phase = SwitchPhase.playing;
      _flash = null;
    });
    _flow.advance();
  }

  /// Примеры разбора: один стимул под обеими задачами режима — видно, что
  /// верная кнопка меняется от ЗАДАЧИ, а не от стимула.
  List<DemoTrial> _demoTrials() => [
        for (final t in switchDemoTrials(_mode))
          DemoTrial(
            text: t.full,
            sub: taskMeta(_mode, t.taskIdx).cue,
            answer: t.correctLeft
                ? taskMeta(_mode, t.taskIdx).left
                : taskMeta(_mode, t.taskIdx).right,
            // Правило одно на оба примера: смотри на ПОДСКАЗКУ задачи (ЧИСЛО /
            // БУКВА) и отвечай по ней, а не по прошлой пробе.
            ruleKey: 'switchingTaskDesc',
          ),
      ];

  void _answer(bool left) {
    if (!_flow.acceptsAnswer) return;
    final elapsed = _flow.responseMs;
    _after(_game!.answer(left, elapsedMs: elapsed), choice: left ? 'left' : 'right', elapsedMs: elapsed);
  }

  void _after(SwitchOutcome outcome, {String? choice, required int elapsedMs}) {
    final right = outcome == SwitchOutcome.hit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() => _flash = outcome);
    _flow.completeTrial(
      choice: choice,
      elapsedMs: elapsedMs,
      feedbackMs: 220,
      clearFeedback: () => _flash = null,
    );
  }

  Future<void> _finish() async {
    final g = _game!;
    final passed = g.accuracy >= switchingPassAccuracy;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «впиши пропуск», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.lightning, color: const Color(0xFF7873F5),
          win: () => _ladder.win(details: switchingSessionDetails(g)));
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail(details: switchingSessionDetails(g));
    }
    await _flow.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = SwitchPhase.done;
      _passed = passed;
      _counted = counted;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final meta = g.trial == null ? null : taskMeta(_mode, g.trial!.taskIdx);
    final home = showPersonalGameHome(_phase == SwitchPhase.ready);
    final shell = GameShell(
      attentionPlayfield: _phase == SwitchPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Пока показан итог, на экране ещё сыгранный уровень. Правило нового
      // уровня не должно перекрывать победу, в том числе после боя с боссом.
      levelRule: LevelRuleSpot(gameId: 'switching_task', level: g.level, state: widget.state, calm: _phase == SwitchPhase.ready),
      title: widget.extended ? L.t('switchingExtended') : L.t('switchingTask'),
      // ⚠️ Счётчика ошибок здесь нет намеренно: при подстройке сложности ошибки —
      // норма по построению, и красный счётчик наказывает ровно за то, чего
      // требует обучение (§12.4 карты геймификации). Так же и в веб-версии.
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        HudItem(label: L.t('reaction'), value: '${g.meanRtMs ?? 0}', icon: Icons.bolt),
      ],
      onLesson: _game == null
          ? null
          : _openLesson,
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        mode: _mode,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/switching-task', state: widget.state, ladder: _ladder,
          preview: SwitchingSetupExample(mode: _mode),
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
          if (!LevelRules.cardDue(widget.state, 'switching_task', _ladder.level)) {
            _start();
          }
        },
        onMode: _pickMode,
      ),
        ),
      toolbar: _phase == SwitchPhase.playing && meta != null ? _Answers(meta: meta, onPick: _answer) : null,
    );
    return _flow.withDepartureSave(shell);
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.mode,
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
    required this.onMode,
  });

  final SwitchingGame game;
  final StimMode mode;
  final SwitchPhase phase;
  final SwitchOutcome? flash;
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
  final ValueChanged<StimMode> onMode;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case SwitchPhase.ready:
        final a = taskMeta(mode, 0);
        final b = taskMeta(mode, 1);
        // ⚠️ С выбором материала настройка на 320×568 выше поля на 36–88 px (замер
        // 07.10.2026: ru, de, hi, ar). Поэтому как у «Объёма цифр»: настройки
        // прокручиваются, «Начать» прибита снизу и видна без прокрутки.
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            // Что показывать — выбор материала, как у веба («Стимул»). Правила
            // сразу под ним и меняются вместе с ним: у режима своя пара задач.
            Text(L.t('stimulusLabel'), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in StimMode.values)
                  ChoiceChip(
                    key: Key('switching-mode-${m.name}'),
                    label: Text(switchModeLabel(m)),
                    selected: m == mode,
                    onSelected: (_) => onMode(m),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Оба правила режима — до начала: человек не должен узнавать второе
            // правило в первой же пробе, где оно стоит денег.
            Text(
              '${a.cue} → ${a.left}/${a.right}\n${b.cue} → ${b.left}/${b.right}',
              key: const Key('switching-rules'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(L.t('switchTopBadgeHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('switchLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{p}', '${(switchProb * 100).round()}')
                  .replaceAll('{w}', (game.params.windowMs / 1000).toStringAsFixed(1)),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case SwitchPhase.done:
        final cost = game.switchCost;
        final both = game.switchRts.isNotEmpty && game.repeatRts.isNotEmpty;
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
                    '${L.t('hud_correct')}: ${game.hits}/${game.trialsTotal}',
                  ),
                  Text(
                    game.meanRtMs == null
                        ? '${L.t('meanReaction')}: —'
                        : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
                  ),
                  // Цена переключения подписана тем же знаком ↻, которым в партии помечена
                  // проба со сменой задачи. Прочерк честнее нуля: пустое плечо означает
                  // «меры нет», а не «разницы нет».
                  Text(
                    both ? '↻ $cost ${L.t('msShort')}' : '↻ —',
                    key: const Key('switching-cost'),
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case SwitchPhase.playing:
        final t = game.trial!;
        final meta = taskMeta(mode, t.taskIdx);
        final shown = game.stimulusShown;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(child: _CueBadge(meta: meta, isSwitch: t.isSwitch && shown)),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _DecoyRow(glyphs: t.decoys.take(2).toList()),
                    const SizedBox(height: 12),
                    _SwitchStimulus(
                      stimulusKey: const Key('switching-stimulus'),
                      text: shown ? t.full : '',
                      border: switch (flash) {
                            SwitchOutcome.hit => const Color(0xFF22C55E),
                            SwitchOutcome.wrong || SwitchOutcome.miss => const Color(0xFFF43F5E),
                            null => Theme.of(context).dividerColor,
                      },
                    ),
                    const SizedBox(height: 12),
                    _DecoyRow(glyphs: t.decoys.skip(2).toList()),
                  ],
                ),
              ),
            ],
          ),
        );
    }
  }
}

class SwitchingSetupExample extends StatelessWidget {
  const SwitchingSetupExample({super.key, this.mode = StimMode.mix});

  final StimMode mode;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CueBadge(meta: taskMeta(mode, 0), isSwitch: false, preview: true),
        const SizedBox(height: 8),
        _SwitchStimulus(
          stimulusKey: const Key('switching-setup-stimulus'),
          text: genStim(mode, () => .31).full,
          border: Theme.of(context).dividerColor,
        ),
      ],
    ),
  );
}

class _SwitchStimulus extends StatelessWidget {
  const _SwitchStimulus({required this.text, required this.border, this.stimulusKey});

  final Key? stimulusKey;
  final String text;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    width: 200,
    height: 132,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(width: 2, color: border),
    ),
    child: Text(
      text,
      key: stimulusKey,
      style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800),
    ),
  );
}

class _CueBadge extends StatelessWidget {
  const _CueBadge({required this.meta, required this.isSwitch, this.preview = false});
  final TaskMeta meta;
  final bool isSwitch;
  final bool preview;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: meta.color, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(meta.icon, size: 20, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              '${L.t('judgeCue')}: ${meta.cue}',
              key: Key(preview ? 'switching-setup-cue' : 'switching-cue'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
            // ↻ появляется только когда задача сменилась — это и есть тот сигнал,
            // за который человек платит временем.
            if (isSwitch)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('↻', key: Key('switching-switch-mark'), style: TextStyle(color: Colors.white, fontSize: 18)),
              ),
          ],
        ),
      );
}

class _DecoyRow extends StatelessWidget {
  const _DecoyRow({required this.glyphs});
  final List<String> glyphs;

  /// Помехи — фигуры того же набора, что у Струпа: рисунок помех общий у раздела.
  static const _icons = {
    'ellipse-outline': Icons.circle_outlined,
    'square-outline': Icons.square_outlined,
    'triangle-outline': Icons.change_history,
    'diamond-outline': Icons.diamond_outlined,
    'cube-outline': Icons.view_in_ar_outlined,
    'prism-outline': Icons.hexagon_outlined,
  };

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 24,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final g in glyphs)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Icon(_icons[g] ?? Icons.circle_outlined, size: 20, color: Theme.of(context).disabledColor),
              ),
          ],
        ),
      );
}

class _Answers extends StatelessWidget {
  const _Answers({required this.meta, required this.onPick});
  final TaskMeta meta;
  final void Function(bool) onPick;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            Expanded(child: _Btn(label: '← ${meta.left}', slot: 'left', onTap: () => onPick(true))),
            const SizedBox(width: 8),
            Expanded(child: _Btn(label: '${meta.right} →', slot: 'right', onTap: () => onPick(false))),
          ],
        ),
      );
}

class _Btn extends StatelessWidget {
  const _Btn({required this.label, required this.slot, required this.onTap});
  final String label;
  final String slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapLatency(
        where: 'Flutter/SwitchingTask',
        child: SizedBox(
          height: attentionActionHeightOf(context),
          child: FilledButton(
            key: Key('switching-answer-$slot'),
            onPressed: onTap,
            style: attentionControlStyle(context),
            child: FittedBox(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
          ),
        ),
      );
}

/// Три блока: число, буква, затем чередование. Учебные ответы не записываются.
class _SwitchingIntro extends StatefulWidget {
  const _SwitchingIntro({required this.mode});
  final StimMode mode;
  @override
  State<_SwitchingIntro> createState() => _SwitchingIntroState();
}

class _SwitchingIntroState extends State<_SwitchingIntro> {
  static const tasks = [0, 0, 1, 1, 0, 1, 0, 1];
  static const nums = [3, 4, 3, 4, 3, 4, 4, 3];
  static const letters = ['A', 'B', 'A', 'B', 'B', 'A', 'B', 'A'];
  int step = 0;
  bool wrong = false;
  @override
  Widget build(BuildContext context) {
    if (step == 8) {
      return AlertDialog(
        title: Text('${L.t('level')} 1'),
        content: Text(L.t('switchLvlParams').replaceFirst('{n}', '12').replaceFirst('{w}', '3.4').replaceFirst('{p}', '50')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(L.t('close'))),
          TextButton(key: const Key('switching-intro-repeat'), onPressed: () => setState(() { step = 0; wrong = false; }), child: Text(L.t('retry'))),
          FilledButton(key: const Key('switching-intro-begin'), onPressed: () => Navigator.of(context).pop(true), child: Text(L.t('start'))),
        ],
      );
    }
    final idx = tasks[step];
    final meta = taskMeta(widget.mode, idx);
    final left = judgeLeft(widget.mode, idx, nums[step], letters[step]);
    return AlertDialog(
      title: Text(L.t('abName_practice_run')),
      content: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: _CueBadge(meta: meta, isSwitch: step >= 4 && tasks[step - 1] != idx)),
          const SizedBox(height: 16),
          Text(
            '${nums[step]}${letters[step]}',
            key: const Key('switching-intro-stimulus'),
            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800),
          ),
          Text('${step + 1}/8', key: const Key('switching-intro-step')),
          if (wrong)
            Text(L.t('incorrect'), key: const Key('switching-intro-error')),
          Row(
            children: [
              for (final pick in [true, false])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: FilledButton(
                      key: Key('switching-intro-${pick ? 'left' : 'right'}'),
                      onPressed: () {
                        if (pick != left) {
                          setState(() => wrong = true);
                          return;
                        }
                        setState(() {
                          step++;
                          wrong = false;
                        });
                      },
                      child: FittedBox(
                        child: Text(pick ? meta.left : meta.right),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(L.t('close')),
        ),
      ],
    );
  }
}

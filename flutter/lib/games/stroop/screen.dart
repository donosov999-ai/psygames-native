import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/boss_round.dart';
import '../../shell/game_preset.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';

import '../../shell/tap_latency.dart';
import 'model.dart';

/// «Струп: цвет и слово» — первая проба раздела «Конфликт внимания» на Flutter.
///
/// Экран держит ТЕМП: у каждой пробы своё окно ответа (`windowMs`), просрочка —
/// ошибка. Поэтому здесь, в отличие от первых перенесённых игр, есть таймер, и он
/// умирает вместе с экраном.
///
/// 🔴 ЧТО ЗДЕСЬ ГЛАВНОЕ ПРИ ПЕРЕЕЗДЕ — ВРЕМЯ РЕАКЦИИ. Мера прохода Струпа это
/// РАЗНОСТЬ времён (неконгруэнтные − конгруэнтные), и она чувствительна к тому,
/// от какого момента считать. Отсчёт начинается там же, где в веб-версии: в момент
/// показа стимула (`nextTrial`), а не в момент планирования таймера.
enum StroopPhase { ready, playing, done }

/// Порог прохода уровня — 85 % верных, как в веб-версии (`accuracy >= 0.85`).
const double stroopPassAccuracy = 0.85;

/// Партия начинается сама, без нажатия «Начать».
///
/// Так устроена зарядка в нынешней версии (`?autostart=1` у пресета), и это же нужно
/// замеру: касания в нативный слой панель симулятора не доставляет, а стимулы должны
/// смениться сами. Включается флагом сборки:
///   flutter run --dart-define=AUTOSTART=true
const bool stroopAutostart = bool.fromEnvironment('AUTOSTART');

/// Пауза на общий отклик между пробами.
const int stroopFeedbackMs = 600;

/// Базовое правило партии из адреса — как веб (`str('mode', 'ink') === 'word' ? 'word' : 'ink'`):
/// любое иное имя (шаг зарядки шлёт и `classic`) — цвет чернил. Без параметра — правило экрана.
String stroopModeFor(String fallback) {
  final m = GamePreset.str('mode');
  if (m.isEmpty) return fallback;
  return m == 'word' ? 'word' : 'ink';
}

class StroopScreen extends StatefulWidget {
  const StroopScreen({
    super.key,
    required this.state,
    this.mode = 'ink',
    this.clock,
  });

  final SharedState state;

  /// Базовое правило партии: 'ink' — назови цвет чернил, 'word' — назови слово.
  final String mode;

  /// Часы для замеров и проб. Не заданы — настоящие.
  final int Function()? clock;

  @override
  State<StroopScreen> createState() => _StroopScreenState();
}

class _StroopScreenState extends State<StroopScreen> {
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  StroopGame? _game;
  StroopPhase _phase = StroopPhase.ready;
  StroopOutcome? _flash;
  Timer? _window;
  bool _introOpen = false;
  bool _passed = false;
  bool _counted = false;
  bool? _boss; // итог боя на вехе; null — боя не было

  /// Правило партии: из адреса, затем выбор на настройке, как у веба.
  late String _mode;

  @override
  void initState() {
    super.initState();
    _mode = stroopModeFor(widget.mode);
    _ladder = LevelLadder(
      gameId: 'stroop',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    _window?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (stroopAutostart || GamePreset.autostart) _start();
  }

  void _reset() {
    _window?.cancel();
    _feedback.clear();
    _game = StroopGame(
      level: _ladder.level,
      mode: _mode,
      nowMs: widget.clock,
      trialsOverride: GamePreset.isPreset
          ? GamePreset.num('trials', StroopLevel.of(_ladder.level).trials)
          : null,
    );
    _phase = StroopPhase.ready;
    _flash = null;
    _passed = false;
    _counted = false;
  }

  /// Выбор правила — только до начала партии.
  void _pickMode(String m) {
    if (_phase != StroopPhase.ready || m == _mode) return;
    setState(() {
      _mode = m;
      _reset();
    });
  }

  Future<void> _openLesson() async {
    final canPractice = showPersonalGameHome(_phase == StroopPhase.ready) &&
        !GamePreset.isWarmup && _ladder.level == 1 && _mode == 'ink';
    if (!canPractice) {
      await openDemoLesson(context, title: L.t('stroop'), trials: _demoTrials());
      return;
    }
    if (_introOpen) return;
    _introOpen = true;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(L.t('teachButton')),
        content: Text(L.t('abilityPracticeNote')),
        actions: [
          TextButton(key: const Key('stroop-demo-option'), onPressed: () => Navigator.pop(context, 'demo'), child: Text(L.t('teachTitle'))),
          FilledButton(key: const Key('stroop-practice-option'), onPressed: () => Navigator.pop(context, 'practice'), child: Text(L.t('abName_practice_run'))),
        ],
      ),
    );
    if (!mounted) { _introOpen = false; return; }
    if (choice == 'demo') {
      await openDemoLesson(context, title: L.t('stroop'), trials: _demoTrials());
    } else if (choice == 'practice') {
      final completed = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _StroopIntro(palette: _game!.palette));
      if (mounted && completed == true) _start();
    }
    _introOpen = false;
  }

  void _start() {
    setState(() {
      _phase = StroopPhase.playing;
      _flash = null;
    });
    _nextTrial();
  }

  /// Примеры разбора: данные берутся у модели, экран только красит.
  ///
  /// ⚠️ «Что здесь верно» считает `stroopCorrect` — та же функция, которой партия
  /// засчитывает ответ. Второй такой функции быть не должно: разойдясь, они
  /// научили бы человека не той игре.
  List<DemoTrial> _demoTrials() {
    final palette = _game!.palette;
    StroopColor byName(String n) => palette.firstWhere((c) => c.name == n);
    return [
      for (final d in stroopDemoTrials(palette))
        DemoTrial(
          text: stroopWord(d.trial.word),
          color: _hex(d.trial.ink.hex),
          answer: stroopWord(byName(stroopCorrect(d.trial, d.rule))),
          ruleKey: d.rule == 'ink' ? 'stroopByInk' : 'stroopByWord',
        ),
    ];
  }

  void _nextTrial() {
    final g = _game!;
    _window?.cancel();
    if (!g.nextTrial()) {
      _finish();
      return;
    }
    setState(() {});
    // Замер: отметка показа уже поставлена в nextTrial(), меряем до кадра.
    measureStimulusFrame('Flutter/Stroop');
    _window = Timer(Duration(milliseconds: g.params.windowMs), () {
      if (!mounted || _phase != StroopPhase.playing) return;
      _after(g.timeout());
    });
  }

  void _answer(StroopColor c) {
    // `finished` — партия уже сдана в `_finish`, а фаза ещё «игра»: пока лестница пишет
    // победу и открывается бой, нажатие прошло бы в пустую пробу, и её «мимо» сдало бы
    // партию второй раз — второй подъём уровня.
    if (_phase != StroopPhase.playing || _game!.finished || _feedback.busy) {
      return;
    }
    _after(_game!.answer(c), c);
  }

  /// Общий хвост ответа и просрочки: отклик, пауза на него и следующая проба.
  Future<void> _after(StroopOutcome outcome, [StroopColor? picked]) async {
    final game = _game!;
    final correct = game.palette.firstWhere((c) => c.name == game.correctName);
    _window?.cancel();
    setState(() => _flash = outcome);
    await _feedback.show(picked, correct, right: outcome == StroopOutcome.hit);
    if (!mounted || !identical(game, _game)) return;
    setState(() => _flash = null);
    _nextTrial();
  }

  Future<void> _finish() async {
    final g = _game!;
    _window?.cancel();
    final passed = g.accuracy >= stroopPassAccuracy;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «жми / не жми», потом итог.
    bool? boss;
    var counted = false;
    if (passed) {
      final outcome = await BossRound.countedWinThenBoss(
        context,
        _ladder,
        type: BossType.gonogo,
        color: const Color(0xFFFC466B),
      );
      boss = outcome.boss;
      counted = outcome.counted;
    } else {
      await _ladder.fail();
    }
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _phase = StroopPhase.done;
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
    final home = showPersonalGameHome(_phase == StroopPhase.ready);
    return GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(
        gameId: 'stroop',
        level: g.level,
        state: widget.state,
        calm: _phase != StroopPhase.playing,
      ),
      // Тексты — из общего словаря теми же ключами, что зовёт веб-версия игры.
      title: L.t('stroop'),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${g.level}',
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
          label: L.t('hud_errors'),
          value: '${g.errors}',
          icon: Icons.close,
        ),
      ],
      onLesson: _game == null
          ? null
          : _openLesson,
      field: (context, h) => _Field(
        game: g,
        phase: _phase,
        flash: _flash,
        passed: _passed,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/stroop', state: widget.state, ladder: _ladder,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: _StroopWord(trial: stroopDemoTrials(g.palette)[1].trial),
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
        onMode: _pickMode,
        onContinue: () {
          setState(_reset);
          _start();
        },
      ),
      toolbar: _phase == StroopPhase.playing
          ? _Answers(game: g, feedback: _feedback, onPick: _answer)
          : null,
    );
  }
}

/// Слово цвета на языке интерфейса — из общего словаря, заглавными, как в вебе.
///
/// 🔴 СЛОВО — ПОЛОВИНА ПРОБЫ. Струп мерит, как прочитанное слово мешает назвать цвет
/// чернил; слово, которого человек не читает бегло, не мешает, и разность времён уже
/// не интерференция. Веб брал слово по языку (`language === 'ru' ? word.ru : word.en`),
/// перенос взял `.ru` везде — в английской локали стимул был «КРАСНЫЙ». Ключи
/// `color_*` переведены на все двенадцать языков: немец читает ROT, японец 赤.
/// Каждый ключ — своим `L.t('…')`: сборщик словаря видит только литерал.
String stroopWord(StroopColor c) {
  final word = switch (c.name) {
    'red' => L.t('color_red'),
    'blue' => L.t('color_blue'),
    'green' => L.t('color_green'),
    'yellow' => L.t('color_yellow'),
    _ => throw ArgumentError.value(
      c.name,
      'name',
      'no dictionary word for this colour',
    ),
  };
  return word.toUpperCase();
}

Color _hex(String hex) =>
    Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

class _StroopWord extends StatelessWidget {
  const _StroopWord({required this.trial, this.wordKey});

  final StroopTrial trial;
  final Key? wordKey;

  @override
  Widget build(BuildContext context) => Text(
    stroopWord(trial.word),
    key: wordKey,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: _hex(trial.ink.hex)),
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
    required this.onMode,
    required this.onContinue,
  });

  final StroopGame game;
  final StroopPhase phase;
  final StroopOutcome? flash;
  final bool passed, counted;
  final LevelLadder ladder;
  final Widget? setupLead;
  final bool? boss;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;
  final ValueChanged<String> onMode;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case StroopPhase.ready:
        // Выбор правила — как у веба («По цвету чернил / По смыслу слова»); с ним настройка
        // выше поля на малых экранах — прокрутка, «Начать» прибита.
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
            SetupChoice<String>(
              label: L.t('stroopModeLabel'),
              options: [
                ('ink', L.t('stroopByInk'), 'stroop-mode-ink'),
                ('word', L.t('stroopByWord'), 'stroop-mode-word'),
              ],
              value: game.mode,
              onPick: onMode,
            ),
            const SizedBox(height: 8),
            Text(
              game.mode == 'ink' ? L.t('stroopHintInk') : L.t('stroopHintWord'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              L
                  .t('stroopLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll(
                    '{w}',
                    (game.params.windowMs / 1000).toStringAsFixed(1),
                  )
                  .replaceAll('{p}', '${(incongruentRatio * 100).round()}'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            // С L5 часть проб идёт по ДРУГОМУ правилу (до 40 % на L15): без этой строки человек
            // узнавал бы о смене только ошибкой посреди партии.
            if (game.params.switchRate > 0) ...[
              const SizedBox(height: 4),
              Text(
                L
                    .t('stroopLvlSwitch')
                    .replaceAll(
                      '{s}',
                      '${(game.params.switchRate * 100).round()}',
                    ),
                key: const Key('stroop-switch-line'),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        );
      case StroopPhase.done:
        final interference = game.interferenceMs;
        return SizedBox(
          height: height,
          child: attentionRoundResult(
            ladder: ladder,
            played: game.level,
            passed: passed,
            counted: counted,
            nextLevelKey: const Key('stroop-next-level'),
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
                    // Прочерк честнее нуля: ноль означал бы «интерференции нет».
                    interference == null
                        ? '${L.t('hud_interference')}: —'
                        : '${L.t('hud_interference')}: $interference ${L.t('msShort')}',
                  ),
                  BossOutcomeLine(boss),
                ],
              ),
          ),
        );
      case StroopPhase.playing:
        final t = game.trial!;
        final decoys = t.decoys;
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _DecoyRow(glyphs: decoys.take(2).toList()),
              const SizedBox(height: 12),
              _StroopWord(
                trial: t,
                wordKey: const Key('stroop-stimulus'),
              ),
              const SizedBox(height: 12),
              // Правило пробы — под стимулом: часть проб идёт по другому правилу,
              // и человек узнаёт об этом только отсюда.
              Text(
                game.trialRule == 'ink'
                    ? L.t('stroopByInk')
                    : L.t('stroopByWord'),
                key: const Key('stroop-rule'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 12),
              _DecoyRow(glyphs: decoys.skip(2).toList()),
              const SizedBox(height: 12),
              SizedBox(
                height: 28,
                child: switch (flash) {
                  StroopOutcome.hit => const Icon(
                    Icons.check_circle,
                    color: Color(0xFF22C55E),
                    key: Key('stroop-hit'),
                  ),
                  StroopOutcome.wrong => const Icon(
                    Icons.cancel,
                    color: Color(0xFFEF4444),
                    key: Key('stroop-wrong'),
                  ),
                  StroopOutcome.miss => const Icon(
                    Icons.timer_off,
                    color: Color(0xFFEF4444),
                    key: Key('stroop-miss'),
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

class _DecoyRow extends StatelessWidget {
  const _DecoyRow({required this.glyphs});
  final List<String> glyphs;

  /// Помехи — геометрические фигуры: буква рядом со словом читалась бы вместе с ним.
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
            child: Icon(
              _icons[g] ?? Icons.circle_outlined,
              size: 20,
              color: Theme.of(context).disabledColor,
            ),
          ),
      ],
    ),
  );
}

class _Answers extends StatelessWidget {
  const _Answers({
    required this.game,
    required this.feedback,
    required this.onPick,
  });
  final StroopGame game;
  final AnswerFeedback feedback;
  final void Function(StroopColor) onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Row(
      children: [
        for (final c in game.palette)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AnswerMark(
                feedback: feedback,
                value: c,
                child: TapLatency(
                  where: 'Flutter/Stroop',
                  child: SizedBox(
                    height: 56,
                    child: FilledButton(
                      key: Key('stroop-answer-${c.name}'),
                      onPressed: () => onPick(c),
                      style: FilledButton.styleFrom(
                        backgroundColor: _hex(c.hex),
                        // Подпись — по светлоте фона: белым по жёлтой кнопке контраст был 1,9 при норме 4,5.
                        foregroundColor: _hex(stroopLabelColor(c.hex)),
                        padding: EdgeInsets.zero,
                      ),
                      child: FittedBox(
                        child: Text(
                          stroopWord(c),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Учебные ответы не вызывают модель партии, лестницу или сохранение.
class _StroopIntro extends StatefulWidget {
  const _StroopIntro({required this.palette});
  final List<StroopColor> palette;
  @override
  State<_StroopIntro> createState() => _StroopIntroState();
}

class _StroopIntroState extends State<_StroopIntro> {
  int step = 0;
  bool wrong = false;
  @override
  Widget build(BuildContext context) {
    if (step == 6) {
      return AlertDialog(
        title: Text('${L.t('level')} 1'),
        content: Text(L.t('stroopLvlParams').replaceFirst('{n}', '20').replaceFirst('{w}', '3.5').replaceFirst('{p}', '50')),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(L.t('close'))),
          TextButton(key: const Key('stroop-intro-repeat'), onPressed: () => setState(() { step = 0; wrong = false; }), child: Text(L.t('retry'))),
          FilledButton(key: const Key('stroop-intro-begin'), onPressed: () => Navigator.of(context).pop(true), child: Text(L.t('start'))),
        ],
      );
    }
    final palette = widget.palette;
    final ink = palette[step % palette.length];
    final word = palette[(step + 1) % palette.length];
    final conflict = step >= 3;
    return AlertDialog(
      title: Text(L.t('teachTitle')),
      content: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L.t('stroopHintInk')),
          const SizedBox(height: 16),
          if (conflict)
            _StroopWord(
              trial: StroopTrial(
                word: word,
                ink: ink,
                congruent: false,
                decoys: const [],
              ),
              wordKey: const Key('stroop-intro-stimulus'),
            )
          else
            Container(
              key: const Key('stroop-intro-color'),
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: _hex(ink.hex),
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(height: 12),
          Text('${step + 1}/6', key: const Key('stroop-intro-step')),
          if (wrong)
            Text(L.t('incorrect'), key: const Key('stroop-intro-error')),
          Wrap(
            spacing: 8,
            children: [
              for (final c in palette)
                FilledButton(
                  key: Key('stroop-intro-${c.name}'),
                  onPressed: () {
                    if (c.name != ink.name) {
                      setState(() => wrong = true);
                      return;
                    }
                    setState(() {
                      step++;
                      wrong = false;
                    });
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: _hex(c.hex),
                    foregroundColor: _hex(stroopLabelColor(c.hex)),
                  ),
                  child: Text(stroopWord(c)),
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

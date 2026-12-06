import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aurora_glass.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/answer_controls.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../counting_common/generator_shadow.dart';
import '../counting_common/mode_setup.dart';
import 'model.dart';
import 'preferences.dart';

/// «Спринт» на общем каркасе: минута на счёт, ответ набирается цифрами.
///
/// Верный или неверный ответ проверяется по последней ожидаемой цифре.
/// Минус не занимает место цифры; неполное число игрок может исправить.
///
/// Клавиатура каркаса использует те же боковые отступы, что и поле ответа.
class MathSprintScreen extends StatefulWidget {
  const MathSprintScreen({super.key, required this.state, this.rnd, this.seconds = sprintSeconds});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;
  final int seconds;

  @override
  State<MathSprintScreen> createState() => _MathSprintScreenState();
}
enum _Phase { ready, playing, result }

class _MathSprintScreenState extends State<MathSprintScreen> {
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  late Rng _rng;

  SprintProblem? _problem;
  String _typed = '';
  int _correct = 0;
  int _errors = 0;
  int _score = 0;
  int _streak = 0;
  int _bestStreak = 0;
  double _left = 0;
  bool _won = false;
  bool _countedWin = false;

  /// Уровень партии — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  _Phase _phase = _Phase.ready;
  GameTimer? _tick;
  int _startedMs = 0;
  int _elapsedMs = 0;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача на старте, исход до лестницы.
  late final LadderShadow _shadow =
      LadderShadow(widget.state, gameId: 'math_sprint', stepKeys: sprintStepKeys);

  // An explicit step duration wins over personal preferences. A bare workout
  // or transit keeps its original default without changing the saved choice.
  late int _seconds;
  bool _durationEdited = false;

  @override
  void initState() {
    super.initState();
    _rng = widget.rnd ?? math.Random().nextDouble;
    final fallback = GamePreset.isWarmup || GamePreset.isTransit
        ? widget.seconds
        : savedSprintDuration(widget.state, fallback: widget.seconds);
    final requested = GamePreset.num('duration', fallback);
    _seconds = requested > 0 ? requested : fallback;
    _ladder = LevelLadder(gameId: 'math_sprint', store: SharedLevelStore(widget.state), maxLevel: 999);
    _boot();
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _reset();
      _ready = true;
    });
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (!showPersonalGameHome(true)) _start();
  }

  void _reset() {
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _tick?.cancel();
    _feedback.clear();
    _phase = _Phase.ready;
    _typed = '';
    _correct = 0;
    _errors = 0;
    _score = 0;
    _streak = 0;
    _bestStreak = 0;
    _won = false;
    _countedWin = false;
    _left = _seconds.toDouble();
    _problem = null;
  }

  void _start() {
    if (_phase != _Phase.ready) return;
    _levelPlayed = _ladder.level;
    _shadow.deal(_ladder.level);
    setState(() {
      _problem = generateSprintProblem(_levelPlayed, _rng);
      _left = _seconds.toDouble();
      _phase = _Phase.playing;
    });
    if (_durationEdited && showPersonalGameHome(true)) {
      _durationEdited = false;
      unawaited(_saveDuration());
    }
    _elapsedMs = 0;
    _startedMs = gameNow();
    // Both the HUD and the strip read the same active time. The shell's Pause,
    // lesson and application lifecycle hold these clocks together.
    _tick = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted || _phase != _Phase.playing) return;
      _elapsedMs = (gameNow() - _startedMs).clamp(0, _seconds * 1000);
      setState(() => _left = math.max(0, _seconds - _elapsedMs / 1000));
      if (_left <= 0) _finish();
    });
  }

  Future<void> _saveDuration() async {
    try {
      await widget.state.set(sprintDurationKey(widget.state), '$_seconds');
    } catch (error) {
      debugPrint('[MathSprint] Duration not saved: ${error.runtimeType}');
    }
  }

  void _press(String key) {
    if (_phase != _Phase.playing || _left <= 0 || _feedback.busy) return;
    setState(() {
      if (key == '⌫') {
        _typed = _typed.isEmpty ? _typed : _typed.substring(0, _typed.length - 1);
      } else if (key == '−') {
        _typed = _typed.startsWith('-') ? _typed.substring(1) : '-$_typed';
      } else if (_typed.replaceAll('-', '').length < sprintMaxDigits) {
        _typed = '$_typed$key';
      }
    });
    // Сам засчитывается только ВЕРНЫЙ ответ (решение Дениса 06.12.2026). Неверный
    // остаётся в поле: опечатку можно стереть, а свой ответ отправить «Проверить».
    if (int.tryParse(_typed) == _problem!.answer) unawaited(_submit());
  }

  Future<void> _submit() async {
    if (_phase != _Phase.playing || _typed.isEmpty || _feedback.busy) return;
    final problem = _problem!;
    final right = int.tryParse(_typed) == problem.answer;
    setState(() {
      if (right) {
        _streak += 1;
        _bestStreak = math.max(_bestStreak, _streak);
        _correct += 1;
        _score += pointsForStreak(_streak);
      } else {
        _errors += 1;
        _streak = 0;
        _score = math.max(0, _score - sprintPenalty);
      }
    });
    await _feedback.show('answer', right ? 'answer' : null, right: right);
    if (!mounted || _phase != _Phase.playing || !identical(problem, _problem)) return;
    setState(() {
      _typed = '';
      _problem = generateSprintProblem(_ladder.level, _rng);
    });
  }

  Future<void> _finish() async {
    _tick?.cancel();
    final passed = _correct >= sprintCorrectToPass;
    _shadow.outcome(passed: passed, errors: _errors, seconds: (_elapsedMs / 1000).round());
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «дополни ряд до 1–9».
    bool? boss;
    var counted = false;
    if (passed) {
      final win = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.completeline, color: const Color(0xFFFC4A1A),
          win: () => _ladder.win(
            score: _score,
            errors: _errors,
            timeSeconds: (_elapsedMs / 1000).round(),
          ));
      counted = win.counted;
      boss = win.boss;
    } else {
      await _ladder.fail(
        score: _score,
        errors: _errors,
        timeSeconds: (_elapsedMs / 1000).round(),
      );
    }
    if (!mounted) return;
    setState(() {
      _won = passed;
      _countedWin = counted;
      _boss = boss;
      _phase = _Phase.result;
    });
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('mathSprint');

  void _again() {
    if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
      _ladder.selectForSetup(_levelPlayed);
    }
    setState(_reset);
    _start();
  }

  void _restart() {
    if (showPersonalGameHome(true)) {
      setState(_reset);
    } else {
      _again();
    }
  }

  Widget _outcome() {
    final score = _won
        ? L.f('sprintResultWin', {'correct': '$_correct', 'score': '$_score', 'streak': '$_bestStreak'})
        : L.f('sprintResultFail', {'correct': '$_correct', 'need': '$sprintCorrectToPass'});
    return LevelResult.rankedRound(
      passed: _won,
      countedWin: _countedWin,
      playedLevel: _levelPlayed,
      ladder: _ladder,
      score: GamePreset.isWarmup || GamePreset.isTransit || (_won && !_countedWin)
          ? '${L.t('hud_correct')}: $_correct/$sprintCorrectToPass · ${L.t('score')}: $_score'
          : score,
      details: BossOutcomeLine(_boss),
      next: _again,
      settings: () => setState(_reset),
    );
  }

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachMathRound')),
      ];

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.ready) {
      final frame = GameShell.auroraFrameOf(context);
      final chrome = frame == null
          ? null
          : AuroraGlass.palette(frame.brightness == Brightness.dark);
      return CountingModeSetup(
        title: _title,
        slug: 'math-sprint',
        icon: Icons.calculate_outlined,
        preview: Center(
          key: ValueKey('sprint-preview-${_ladder.level}'),
          child: _Field(
            problem: generateSprintProblem(_ladder.level, createRng('setup|${_ladder.level}')),
            typed: '',
            height: 146,
          ),
        ),
        ladder: _ladder,
        rules: L.t('mathSprintIntroDesc'),
        summary: L.f('sprintReadyHint', {'n': '$_seconds'}),
        settings: [
          Text(L.t('duration'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final value in sprintDurations)
                ChoiceChip(
                  key: ValueKey('hub-mode-duration-$value'),
                  label: Text('$value ${L.t('seconds')}'),
                  selected: _seconds == value,
                  selectedColor: chrome?.primaryBottom,
                  checkmarkColor: chrome?.onPrimary,
                  labelStyle: _seconds == value && chrome != null
                      ? TextStyle(color: chrome.onPrimary)
                      : null,
                  onSelected: (_) => setState(() {
                    _seconds = value;
                    _durationEdited = true;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        levelRule: LevelRuleSpot(gameId: 'math_sprint', level: _ladder.level, state: widget.state, calm: true),
        onPick: (level) => setState(() => _ladder.selectForSetup(level)),
        onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials(), markRound: false),
        startKey: const Key('начать'),
        onStart: _start,
      );
    }
    return GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(gameId: 'math_sprint', level: _ladder.level, state: widget.state, calm: _phase != _Phase.playing),
      title: _title,
      timeProgress: _phase == _Phase.playing
          ? GameTimeProgress(elapsedMs: _elapsedMs, totalMs: _seconds * 1000)
          : null,
      onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials()),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('timeLeftLabel'), value: '${_left.ceil()} ${L.t('secShort')}', icon: Icons.timer_outlined),
        HudItem(
          label: L.t('hud_correct'),
          value: '$_correct/$sprintCorrectToPass',
          widthSample: '$sprintCorrectToPass/$sprintCorrectToPass',
          icon: Icons.check_circle_outline,
        ),
        HudItem(label: L.t('score'), value: '$_score', icon: Icons.star_outline),
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.error_outline),
        if (_streak >= 3) HudItem(label: L.t('hud_streak'), value: '$_streak', icon: Icons.local_fire_department_outlined),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): «дальше» сразу начинает новую партию
      // (раньше кнопка уводила на экран «Начать»); итог вехи — в подробностях.
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: _outcome(),
            )
          : AnswerMark(
              feedback: _feedback,
              value: 'answer',
              child: _Field(
                problem: _problem!,
                typed: _typed,
                height: h,
                onCheck: _phase == _Phase.playing && _typed.replaceFirst('-', '').isNotEmpty
                    ? () => unawaited(_submit())
                    : null,
              ),
            ),
      auxRow: AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      toolbar: _phase == _Phase.result ? null : _toolbar(context),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '−', '0', '⌫'];
    return AnswerInputWidth(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: StandardNumericKeypad(
          key: const Key('клавиатура'),
          keys: keys,
          keyFor: (k) => Key('клавиша$k'),
          onPress: _press,
        ),
      ),
    );
  }
}

/// Поле: задача и то, что игрок уже набрал.
class _Field extends StatelessWidget {
  const _Field({required this.problem, required this.typed, required this.height, this.onCheck});

  final SprintProblem problem;
  final String typed;
  final double height;

  /// «Проверить» набранный ответ. Сам засчитывается только верный, поэтому неверный
  /// отправляет игрок — этой кнопкой справа от поля (решение Дениса 06.12.2026).
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnswerInputWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            child: Text(
              problem.display,
              key: const Key('задача'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(height: math.min(20.0, height * 0.06)),
          Row(
            key: const Key('строка-ответа'),
            children: [
              Expanded(
                child: Container(
                  key: const Key('набрано'),
                  width: double.infinity,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    border: Border.all(color: scheme.outlineVariant),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    typed.isEmpty ? '—' : typed.replaceAll('-', '−'),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: typed.isEmpty ? scheme.outline : scheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox.square(
                dimension: 56,
                child: IconButton.filled(
                  key: const Key('check'),
                  tooltip: L.t('check'),
                  onPressed: onCheck,
                  icon: const Icon(Icons.check, size: 28),
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

// ⚠️ У каркаса Flutter свой `Axis` (горизонталь/вертикаль), у геометрии — свой (X, Y, Z).
// Чужой прячется и берётся по имени: молчаливое совпадение имён здесь стоило бы часа.
import 'package:flutter/material.dart' hide Axis;
import 'package:flutter/material.dart' as ui show Axis;

import '../../shell/answer_feedback.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_mode_picker.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../spatial_hub/trail.dart';
import '../spatial_hub/trail_checkpoint.dart';
import 'fixed_task.dart';
import 'formation.dart';
import 'geometry.dart';
import 'memory.dart';
import 'net.dart';
import 'oblique.dart';
import 'painters.dart';
import 'pieces.dart';
import 'prism_net.dart';
import 'prism_painters.dart';
import 'projection.dart';
import 'replay.dart';
import 'rng.dart';
import 'rotation.dart';
import 'same.dart';
import 'section.dart';
import 'session.dart';
import 'surface.dart';
import 'task.dart';
import 'viewpoint.dart';
import 'words.dart';

/// «МЫСЛЕННОЕ ВРАЩЕНИЕ» — экран на общем каркасе.
///
/// Одиннадцать видов заданий на одном поле: у каждого свой рисунок эталона и свои варианты, но
/// порядок экрана один — вопрос, эталон, ряд вариантов внизу, служебные значки под полем.
///
/// 🔴 ПОЛЕ БЕРЁТ ВЫСОТУ У КАРКАСА ЧИСЛОМ. Размер эталона и вариантов считается от неё, а не от
/// окна: окно не знает про шапку, счётчики, ряд значков и липкий низ. В веб-версии на этом
/// обожглись дважды — рисунок вылезал за экран, а ряд вариантов уходил под кнопки.
///
/// 🔴 РАЗБОР ПОСЛЕ ПРОМАХА — ЧАСТЬ УПРАЖНЕНИЯ, А НЕ УКРАШЕНИЕ. Эталон поворачивается шаг за шагом
/// к правильному ответу: человек, ошибившийся с поворотом, иначе уходит, не узнав ПОЧЕМУ.
enum Phase { config, playing, result }

/// Случайность живой игры. Проба подставляет свою, семенную: иначе верный ответ ей неизвестен,
/// и она может проверить только то, что экран сам про себя говорит.
final math.Random _systemRandom = math.Random();
double systemRng() => _systemRandom.nextDouble();

class MentalRotationScreen extends StatefulWidget {
  const MentalRotationScreen({
    super.key,
    required this.state,
    this.rng = systemRng,
    this.fixedTask,
  });

  final SharedState state;

  /// Источник случайности: партия строится ИМ и только им, в порядке «план партии → задание
  /// каждого раунда». Проба повторяет тот же порядок и знает верный ответ заранее.
  final Rng rng;
  final FixedRotationTask? fixedTask;

  @override
  State<MentalRotationScreen> createState() => _MentalRotationScreenState();
}

class _MentalRotationScreenState extends State<MentalRotationScreen>
    with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(widget.state);
  SpatialTrailCheckpoint? _trailCheckpoint;
  bool _trailLeft = false;
  late LevelLadder _ladder;
  bool _ready = false;

  Phase _phase = Phase.config;

  /// Длина партии. Шаг зарядки и «Оценка» шлют её адресом (`trials=5`, `stepToParams` в
  /// `warmup.ts`), веб читает `num('trials', 10)`. Натив до 08.10.2026 его не читал и в шаге на
  /// полторы минуты играл десять проб вместо пяти (сторож `web_params_reach_native_test.dart`).
  late int _trials = widget.fixedTask == null
      ? math.max(1, GamePreset.num('trials', 10))
      : 1;

  /// Отработка одного вида; `null` — вперемешку, как в обычной партии.
  TaskKind? _chosenKind;
  TaskKind? _practice;

  List<TaskKind> _plan = const [];
  int _level = 1;
  int _round = 0;
  MentalRotationTask? _task;
  final List<TrialRecord> _records = [];
  ({int idx, bool ok})? _feedback;
  int _reviewStep = 0;
  bool _memoryHidden = false;
  bool _passed = false;
  bool _settled = false;
  bool _countedWin = false;
  int _attempt = 0;
  int _attemptLevel = 1;

  GameTimer? _tick;
  GameTimer? _expose;
  GameTimer? _advance;
  GameTimer? _replay;
  int _runStartMs = 0;
  int _trialStartMs = 0;
  int? _exposeAt;
  int? _advanceAt;
  int? _reviewAt;
  double _elapsed = 0;

  @override
  void initState() {
    super.initState();
    if (widget.fixedTask != null &&
        GamePreset.str('spatialTask') == widget.fixedTask!.id) {
      _trailCheckpoint = SpatialTrailCheckpoint.capture(widget.state);
      if (_trailCheckpoint != null) WidgetsBinding.instance.addObserver(this);
    }
    _ladder = LevelLadder(
      gameId: 'mental_rotation',
      store: SharedLevelStore(widget.state),
      maxLevel: 50,
    );
    _boot();
  }

  @override
  void dispose() {
    _saveTrail();
    if (_trailCheckpoint != null) WidgetsBinding.instance.removeObserver(this);
    // ⚠️ Четыре таймера обязаны умереть вместе с экраном: показ «Памяти», секундомер, переход к
    // следующей пробе и прокрутка разбора. Любой из них, оставшись, дёргает setState на трупе.
    _cancelClocks();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  Future<void> _boot() async {
    await _ladder.load();
    // Слова партии — из словаря модуля веба на языке приложения (`words.dart`).
    await loadMentalRotationWords();
    if (!mounted) return;
    setState(() => _ready = true);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (widget.fixedTask != null || !showPersonalGameHome(true)) {
      _startRun(restore: true);
    }
  }

  // ─── партия ─────────────────────────────────────────────────────────────

  bool get _studying =>
      _phase == Phase.playing &&
      _task is MemoryTask &&
      !_memoryHidden &&
      _feedback == null;

  /// Разбор показывается ПОСЛЕ ПРОМАХА: верный ответ объяснять нечего, а лишняя задержка ломает
  /// темп партии и портит замер времени.
  bool get _reviewing => _feedback != null && !_feedback!.ok;

  RotationTask? get _rotationOf {
    final t = _task;
    if (t is RotationTask) return t;
    if (t is MemoryTask) return t.rotation;
    return null;
  }

  List<ReplayFrame> get _frames {
    final r = _rotationOf;
    return r == null ? const [] : rotationReplay(r);
  }

  void _startRun({bool restore = false}) {
    _cancelClocks();
    _attempt += 1;
    _attemptLevel = widget.fixedTask?.level ?? _ladder.level;
    if (widget.fixedTask == null) _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    LessonUsed.reset();
    final fixed = widget.fixedTask;
    final practice = fixed?.kind ?? _chosenKind;
    final level =
        fixed?.level ??
        (practice != null
            ? practiceLevel(practice, _ladder.level)
            : _ladder.level);
    setState(() {
      _practice = practice;
      _level = level;
      _plan = practice != null
          ? planPractice(practice, _trials)
          : planTaskKinds(level, _trials, widget.rng);
      _records.clear();
      _round = 0;
      _phase = Phase.playing;
      _elapsed = 0;
      _settled = false;
      _countedWin = false;
      _passed = false;
    });
    _runStartMs = gameNow();
    _tick = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      setState(() => _elapsed = (gameNow() - _runStartMs) / 1000);
    });
    _nextTrial();
    if (!restore || !_restoreTrail()) _trailCheckpoint?.clear();
  }

  void _cancelClocks() {
    _tick?.cancel();
    _expose?.cancel();
    _advance?.cancel();
    _replay?.cancel();
    _exposeAt = null;
    _advanceAt = null;
    _reviewAt = null;
  }

  void _openSetup() {
    _cancelClocks();
    _attempt += 1;
    LessonUsed.reset();
    _answerFeedback.clear();
    setState(() {
      _phase = Phase.config;
      _task = null;
    });
  }

  void _retry() {
    if (widget.fixedTask == null &&
        (!_countedWin || _ladder.lastUnlock?.from != _attemptLevel)) {
      _ladder.selectForSetup(_attemptLevel);
    }
    _startRun();
  }

  void _nextTrial() {
    _advance?.cancel();
    _replay?.cancel();
    _advanceAt = null;
    _reviewAt = null;
    if (_records.length >= _trials) {
      _finish();
      return;
    }
    final kind = _plan.length > _records.length
        ? _plan[_records.length]
        : TaskKind.rotation;
    final task =
        widget.fixedTask?.build() ?? buildTask(kind, _level, widget.rng);
    setState(() {
      _task = task;
      _round = _records.length + 1;
      _feedback = null;
      _reviewStep = 0;
      _memoryHidden = task is! MemoryTask;
    });
    _trialStartMs = gameNow();
    if (task is MemoryTask) {
      _startExposure(task.exposureMs);
    }
  }

  void _startExposure(int delay) {
    _expose?.cancel();
    _exposeAt = gameNow() + delay;
    _expose = gameTimeout(Duration(milliseconds: delay), () {
      if (!mounted) return;
      _exposeAt = null;
      setState(() => _memoryHidden = true);
      // Реакция считается с появления вариантов, не с показа фигуры.
      _trialStartMs = gameNow();
      _saveTrail();
    });
  }

  void _startAccepted(int delay) {
    _advanceAt = gameNow() + delay;
    _advance = gameTimeout(Duration(milliseconds: delay), () {
      if (mounted) _nextTrial();
    });
  }

  void _startReview(int delay) {
    if (_reviewStep + 1 >= _frames.length) return;
    _reviewAt = gameNow() + delay;
    _replay = gameTimeout(Duration(milliseconds: delay), () {
      if (!mounted) return;
      _reviewAt = null;
      setState(() => _reviewStep += 1);
      _startReview(850);
      _saveTrail();
    });
  }

  void _saveTrail() {
    if (_trailCheckpoint == null ||
        _trailLeft ||
        _phase != Phase.playing ||
        _task == null) {
      return;
    }
    final now = gameNow();
    int? remaining(int? moment) =>
        moment == null ? null : math.max(0, moment - now);
    _trailCheckpoint!.write({
      'task': widget.fixedTask!.id,
      'run': math.max(0, now - _runStartMs),
      'trial': math.max(0, now - _trialStartMs),
      'hidden': _memoryHidden,
      'exposure': remaining(_exposeAt),
      'answer': _feedback?.idx,
      'reaction': _records.lastOrNull?.rt,
      'advance': remaining(_advanceAt),
      'review': _reviewStep,
      'replay': remaining(_reviewAt),
    });
  }

  bool _restoreTrail() {
    final saved = _trailCheckpoint?.read();
    final task = _task;
    if (saved == null ||
        task == null ||
        saved['task'] != widget.fixedTask?.id) {
      return false;
    }
    final run = saved['run'];
    final trial = saved['trial'];
    final hidden = saved['hidden'];
    final expose = saved['exposure'];
    final answer = saved['answer'];
    final rt = saved['reaction'];
    final advance = saved['advance'];
    final review = saved['review'];
    final replay = saved['replay'];
    int? delay(Object? raw, int limit) =>
        raw is int && raw >= 0 && raw <= limit ? raw : null;
    if (run is! int ||
        trial is! int ||
        trial < 0 ||
        run < trial ||
        hidden is! bool ||
        (!hidden && task is! MemoryTask) ||
        review is! int ||
        review < 0 ||
        review > math.max(0, _frames.length - 1) ||
        (answer != null &&
            (answer is! int ||
                answer < 0 ||
                answer >= _optionsOf(task).length ||
                rt is! int ||
                rt < 0 ||
                !hidden))) {
      return false;
    }
    final studying = !hidden && task is MemoryTask;
    final exposure = studying ? delay(expose, task.exposureMs) : null;
    if (studying && exposure == null) return false;
    final correct = answer is int && _optionIsMatch(task, answer);
    final remaining = correct ? delay(advance, 650) : null;
    if (correct && remaining == null) return false;
    _expose?.cancel();
    _exposeAt = null;
    final now = gameNow();
    _runStartMs = now - run;
    _trialStartMs = now - trial;
    if (saved['lesson'] == true) LessonUsed.mark();
    setState(() {
      _elapsed = run / 1000;
      _memoryHidden = hidden;
      _reviewStep = review;
      if (answer is int && rt is int) {
        _feedback = (idx: answer, ok: correct);
        _records.add(
          TrialRecord(
            kind: task.kind,
            angle: _angleOf(task),
            rt: rt,
            correct: correct,
          ),
        );
      }
    });
    if (exposure != null) _startExposure(exposure);
    if (remaining != null) _startAccepted(remaining);
    final replayDelay = delay(replay, 850);
    if (answer != null && !correct && replayDelay != null) {
      _startReview(replayDelay);
    }
    return true;
  }

  /// Угол пробы. У проекции, развёртки и прочих его нет — 0, и в регрессию они не попадают.
  int _angleOf(MentalRotationTask task) => switch (task) {
    RotationTask t => t.angleSum,
    MemoryTask t => t.rotation.angleSum,
    _ => 0,
  };

  void _pick(int idx) {
    final task = _task;
    if (_phase != Phase.playing ||
        task == null ||
        _feedback != null ||
        _studying ||
        isGameHeld()) {
      return;
    }
    final ok = _optionIsMatch(task, idx);
    _records.add(
      TrialRecord(
        kind: task.kind,
        angle: _angleOf(task),
        rt: gameNow() - _trialStartMs,
        correct: ok,
      ),
    );
    setState(() => _feedback = (idx: idx, ok: ok));
    unawaited(_answerFeedback.show('answer', ok ? 'answer' : null, right: ok));
    if (ok) {
      _startAccepted(650);
      _saveTrail();
      return;
    }
    // Промах: разбор крутится сам, шаг крупный — поворот надо успеть увидеть, а не проводить
    // глазами смазанное движение.
    _startReview(850);
    _saveTrail();
  }

  Future<void> _finish() async {
    if (_phase != Phase.playing) return;
    _trailCheckpoint?.clear();
    _cancelClocks();
    final attempt = _attempt;
    final hits = _records.where((r) => r.correct).length;
    final passed = hits / _trials >= 0.7;
    setState(() {
      _phase = Phase.result;
      _passed = passed;
      _elapsed = (gameNow() - _runStartMs) / 1000;
    });
    // ⚠️ Отработка одного вида уровень НЕ двигает: доля поворотных проб — правило смеси, у
    // отработки её нет, и «Проекция» ×10 не сравнивается со смесью того же уровня.
    var counted = false;
    if (_practice == null || widget.fixedTask != null) {
      final errors = _trials - hits;
      final time = _elapsed.round();
      final details = <String, Object?>{
        'correct': hits,
        'trials': _trials,
        if (widget.fixedTask case final task?) 'trail_task': task.id,
      };
      if (passed) {
        counted = await _ladder.win(
          errors: errors,
          timeSeconds: time,
          details: details,
        );
      } else {
        await _ladder.fail(errors: errors, timeSeconds: time, details: details);
      }
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _countedWin = counted;
      _settled = true;
    });
  }

  bool _optionIsMatch(MentalRotationTask task, int i) => switch (task) {
    RotationTask t => t.options[i].isMatch,
    MemoryTask t => t.rotation.options[i].isMatch,
    ProjectionTask t => t.options[i].isMatch,
    NetTask t => t.options[i].isMatch,
    PrismNetTask t => t.options[i].isMatch,
    ViewpointTask t => t.options[i].isMatch,
    SameTask t => t.options[i].isMatch,
    MissingTask t => t.options[i].isMatch,
    AssemblyTask t => t.options[i].isMatch,
    FormationTask t => t.options[i].isMatch,
    SectionTask t => t.options[i].isMatch,
    ObliqueTask t => t.options[i].isMatch,
    _ => false,
  };

  List<Object> _optionsOf(MentalRotationTask task) => switch (task) {
    RotationTask t => t.options,
    MemoryTask t => t.rotation.options,
    ProjectionTask t => t.options,
    NetTask t => t.options,
    PrismNetTask t => t.options,
    ViewpointTask t => t.options,
    SameTask t => t.options,
    MissingTask t => t.options,
    AssemblyTask t => t.options,
    FormationTask t => t.options,
    SectionTask t => t.options,
    ObliqueTask t => t.options,
    _ => const [],
  };

  // ─── экран ──────────────────────────────────────────────────────────────

  /// Заголовок один на экран и на разбор — имя игры из общего с вебом словаря. Подписи каркаса
  /// берутся оттуда же (`L.t`), текст партии — из словаря модуля (`words.dart`): зашитый текст
  /// знал бы один язык из двенадцати (храповик `test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('mentalRotation');

  /// Секунды партии с единицей языка: «12.3 с», «12.3 s», «12.3 秒».
  String _secondsText(double s) => '${s.toStringAsFixed(1)} ${L.t('secShort')}';

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() {
    final kind = _task?.kind ?? _chosenKind ?? TaskKind.rotation;
    final rng = createRng('rotation-lesson');
    final active = _task;
    final task = active is PrismNetTask
        ? buildPrismNetTask(active.band.length, 1, rng)
        : buildTask(kind, practiceLevel(kind, _ladder.level), rng);
    final Widget art;
    if (task is RotationTask) {
      final frames = rotationReplay(task);
      art = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 100,
            child: CustomPaint(painter: ShapePainter(task.base)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(Icons.rotate_right),
          ),
          SizedBox.square(
            dimension: 100,
            child: CustomPaint(painter: ShapePainter(frames.last.shape)),
          ),
        ],
      );
    } else {
      art = SizedBox.square(
        dimension: 240,
        child: _TaskField(
          task: task,
          height: 240,
          studying: task is MemoryTask,
          reviewing: false,
          reviewStep: 0,
          frames: const [],
        ),
      );
    }
    return [
      DemoTrial(
        text: '',
        rule: task is PrismNetTask
            ? prismReview()
            : kind == TaskKind.rotation
            ? L.t('teachRotationAnchor')
            : reviewHint(kind),
        art: art,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final hits = _records.where((r) => r.correct).length;
    final task = _task;
    final personalSetup =
        _phase == Phase.config &&
        !GamePreset.autostart &&
        !GamePreset.isTransit;

    final shell = GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: widget.fixedTask == null
          ? LevelRuleSpot(
              gameId: 'mental_rotation',
              level: _ladder.level,
              state: widget.state,
              calm: _phase != Phase.playing,
            )
          : null,
      title: _title,
      allowPause: _phase == Phase.playing || GamePreset.isWarmup,
      startAction: personalSetup
          ? GameStartAction(key: const Key('начать'), onTap: _startRun)
          : null,
      levelMap: widget.fixedTask == null && _chosenKind == null,
      onLesson: _phase == Phase.result
          ? null
          : () async {
              final lesson = openDemoLesson(
                context,
                title: _title,
                trials: _demoTrials(),
                markRound: _phase == Phase.playing,
              );
              _saveTrail();
              await lesson;
            },
      playLevel: widget.fixedTask != null || _chosenKind != null
          ? null
          : (level) async {
              _ladder.selectForSetup(level);
              _openSetup();
            },
      onRules: () => _showRules(context),
      hud: _phase == Phase.playing
          ? [
              HudItem(
                label: L.t('round'),
                value: '$_round/$_trials',
                icon: Icons.tag,
              ),
              HudItem(
                label: L.t('hud_correct'),
                value: '$hits',
                icon: Icons.check,
              ),
              HudItem(
                label: L.t('errors'),
                value: '${_records.length - hits}',
                icon: Icons.close,
              ),
              HudItem(
                label: L.t('time'),
                value: _secondsText(_elapsed),
                icon: Icons.timer_outlined,
              ),
            ]
          : personalSetup
          ? const []
          : [
              HudItem(
                label: L.t('level'),
                value: '${_ladder.level}',
                icon: Icons.flag_outlined,
              ),
              HudItem(
                label: L.t('personalBest'),
                value: '${_ladder.best}',
                icon: Icons.emoji_events_outlined,
              ),
            ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: switch (_phase) {
          Phase.config => _config(context, h, personalSetup),
          Phase.playing =>
            task == null
                ? const SizedBox.shrink()
                : _TaskField(
                    task: task,
                    height: h,
                    studying: _studying,
                    reviewing: _reviewing,
                    reviewStep: _reviewStep,
                    frames: _frames,
                  ),
          Phase.result => _result(context, h),
        },
      ),
      auxRow: _phase == Phase.playing
          ? AuxBar(
              children: [
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _startRun,
                ),
                // 🔴 «Следующий раунд» — в тулбаре, а не кнопкой под вариантами: она растила
                // нижнюю панель, и поле с эталоном прыгало вверх-вниз (жалоба e30392f6, 11.10).
                // Управление — в тулбар (CHATS_RULES.md §1в). Высота ряда от неё не меняется.
                if (_reviewing)
                  AuxAction(
                    key: const Key('следующий-раунд'),
                    icon: Icons.arrow_forward,
                    label: _records.length < _trials
                        ? mrWord('reviewNextRound')
                        : mrWord('reviewFinishLevel'),
                    onPressed: _nextTrial,
                  ),
                AuxAction(
                  icon: Icons.rotate_right,
                  label: mrWord('rotateManually'),
                  onPressed:
                      _reviewing &&
                          _frames.length > 1 &&
                          _reviewStep + 1 < _frames.length
                      ? () {
                          _replay?.cancel();
                          _reviewAt = null;
                          setState(() => _reviewStep += 1);
                          _saveTrail();
                        }
                      : null,
                ),
              ],
            )
          : null,
      toolbar: switch (_phase) {
        Phase.config =>
          personalSetup
              ? null
              : Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton.icon(
                    key: const Key('начать'),
                    onPressed: _startRun,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(L.t('start')),
                  ),
                ),
        Phase.playing => task == null ? null : _options(context, task),
        Phase.result => null,
      },
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: _startRun,
        ),
        if (widget.fixedTask == null)
          PauseAction(
            label: L.t('settings'),
            icon: Icons.tune,
            onPressed: _openSetup,
          ),
      ],
    );
    if (_trailCheckpoint == null) return shell;
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || _trailLeft) return;
        // The guest route is still animating after the host preset is restored.
        // No answer timer may report a result after the player left.
        _saveTrail();
        _trailLeft = true;
        _cancelClocks();
      },
      child: shell,
    );
  }

  void _showRules(BuildContext context) {
    final kind = _task?.kind ?? _chosenKind ?? TaskKind.rotation;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${mrWord('taskLabel')}: ${kindWord(kind)}'),
        content: Text(_task is PrismNetTask ? prismReview() : reviewHint(kind)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(L.t('btn_got_it')),
          ),
        ],
      ),
    );
  }

  // ─── настройка ──────────────────────────────────────────────────────────

  void _openModeSettings(BuildContext context, HubModeOption mode) {
    final kind = mode.route == 'mixed'
        ? null
        : TaskKind.values.byName(mode.route);
    final selectedLevel = _ladder.level.clamp(1, _ladder.maxLevel);
    final level = kind == null
        ? selectedLevel
        : practiceLevel(kind, selectedLevel);
    final example = buildTask(
      kind ?? TaskKind.rotation,
      level,
      createRng('mode-settings|${mode.route}|$level'),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: StatefulBuilder(
          builder: (context, update) => SingleChildScrollView(
            key: Key('mental-rotation-settings-${mode.route}'),
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(mode.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                SizedBox(
                  height: 160,
                  child: RotationSetupPreview(task: example),
                ),
                Text('${L.t('level')} $level', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Text(L.t('trialsLabel')),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final n in const [5, 10, 15])
                      ChoiceChip(
                        key: Key('заданий$n'),
                        label: Text('$n'),
                        selected: _trials == n,
                        onSelected: (_) {
                          setState(() => _trials = n);
                          update(() {});
                        },
                      ),
                  ],
                ),
                TextButton.icon(
                  key: const Key('mental-rotation-settings-levels'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SpatialRotationTrail(
                        state: widget.state,
                        initialKind: kind ?? TaskKind.rotation,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.route_outlined),
                  label: Text(L.t('levelMap')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _config(BuildContext context, double height, bool personalSetup) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = _chosenKind;
    final selectedLevel = _ladder.level.clamp(1, _ladder.maxLevel);
    final level = chosen == null
        ? selectedLevel
        : practiceLevel(chosen, selectedLevel);
    final rng = createRng('setup|$level|${chosen?.name ?? 'mixed'}');
    final kind = chosen ?? planTaskKinds(level, _trials, rng).first;
    final example = buildTask(kind, level, rng);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (personalSetup)
            GameSetupLead(
              slug: 'mental-rotation',
              icon: Icons.view_in_ar_outlined,
              preview: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  key: ValueKey('rotation-preview-$level-${kind.name}'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kindWord(kind),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    _TaskField(
                      task: example,
                      height: 146,
                      studying: example is MemoryTask,
                      reviewing: false,
                      reviewStep: 0,
                      frames: const [],
                    )._reference(context, 80),
                  ],
                ),
              ),
              trail: _chosenKind != null
                  ? null
                  : LadderSetupTrail(
                      ladder: _ladder,
                      current: _ladder.level,
                      onPick: (level) =>
                          setState(() => _ladder.selectForSetup(level)),
                    ),
            ),
          GameModeList(
            key: const Key('список-видов'),
            options: [
              (
                route: 'mixed',
                name: mrWord('practiceMixed'),
                description: levelSummary(selectedLevel),
                art: null,
                icon: Icons.shuffle_outlined,
                level: selectedLevel,
                levelKey: 'mental_rotation',
              ),
              for (final k in kindUnlock.keys)
                (
                  route: k.name,
                  name: kindWord(k),
                  description: reviewHint(k),
                  art: null,
                  icon: switch (k) {
                    TaskKind.rotation => Icons.rotate_right,
                    TaskKind.projection => Icons.grid_on,
                    TaskKind.net => Icons.view_in_ar_outlined,
                    TaskKind.viewpoint => Icons.visibility_outlined,
                    TaskKind.same => Icons.compare_outlined,
                    TaskKind.assembly => Icons.extension_outlined,
                    TaskKind.memory => Icons.memory_outlined,
                    TaskKind.formation => Icons.widgets_outlined,
                    TaskKind.section => Icons.content_cut_outlined,
                    TaskKind.missing => Icons.broken_image_outlined,
                    TaskKind.oblique => Icons.rotate_90_degrees_ccw,
                  },
                  level: practiceLevel(k, selectedLevel),
                  levelKey: null,
                ),
            ],
            selectedRoute: chosen?.name ?? 'mixed',
            onSelect: (mode) => setState(() {
              _chosenKind = mode.route == 'mixed'
                  ? null
                  : TaskKind.values.byName(mode.route);
            }),
            settingsFor: (mode) =>
                () => _openModeSettings(context, mode),
          ),
          const SizedBox(height: 12),
          Text(
            L.t('btn_rules'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            chosen == null ? levelSummary(selectedLevel) : reviewHint(chosen),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          TextButton.icon(
            key: const Key('mental-rotation-fixed-levels'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SpatialRotationTrail(
                  state: widget.state,
                  initialKind: _chosenKind ?? TaskKind.rotation,
                ),
              ),
            ),
            icon: const Icon(Icons.route_outlined),
            label: Text(L.t('levelMap')),
          ),
          if (_chosenKind != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                mrFill('practiceNote', {
                  'level': practiceLevel(_chosenKind!, _ladder.level),
                }),
                key: const Key('про-отработку'),
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
            ),

          const SizedBox(height: 16),
          Text(
            L.t('trialsLabel'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final n in const [5, 10, 15])
                ChoiceChip(
                  key: Key('заданий$n'),
                  label: Text('$n'),
                  selected: _trials == n,
                  onSelected: (_) => setState(() => _trials = n),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── итог ───────────────────────────────────────────────────────────────

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень, свои
  /// показатели партии (время, наклон, виды заданий) — в подробностях. Отработка одного вида лестницы
  /// не двигает: итог — «Готово!» без номера уровня, «ещё раз» повторяет ту же отработку.
  Widget _result(BuildContext context, double height) {
    final hits = _records.where((r) => r.correct).length;
    final slope = angleResponseSlope(_records);
    final samples = slopeSamples(_records).length;
    final counts = taskKindCounts(_records);
    return SizedBox(
      height: height,
      child: LevelResult.rankedRound(
        passed: _passed || (widget.fixedTask == null && _practice != null),
        countedWin: _countedWin,
        settled: _settled,
        playedLevel: _attemptLevel,
        ladder: _ladder,
        personal: _practice == null || widget.fixedTask != null,
        nextLabel: _practice != null ? L.t('retry') : null,
        score: '${L.t('hud_correct')}: $hits/$_trials',
        details: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_practice != null)
              Text(
                widget.fixedTask == null
                    ? '${mrWord('practiceTitle')}: ${kindWord(_practice!)}'
                    : kindWord(_practice!),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            _line(L.t('time'), _secondsText(_elapsed)),
            // 🔴 НАКЛОН СЧИТАЕТСЯ ТОЛЬКО ПО ПОВОРОТНЫМ ПРОБАМ. Рядом с ним — на скольких пробах он
            // посчитан: иначе «наклон 0, потому что человек ровный» не отличить от «точек было мало».
            _line(
              L.t('mrSlopeLabel'),
              samples >= 2
                  ? L.f('mrSlopeValue', {
                      'v': slope.toStringAsFixed(2),
                      'n': '$samples',
                    })
                  : L.t('mrSlopeTooFew'),
            ),
            _line(
              L.t('mrMeanRotationRt'),
              samples > 0 ? '${meanSlopeRt(_records)} ${L.t('msShort')}' : '—',
            ),
            const SizedBox(height: 12),
            Text(
              L.t('mrRunTasks'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final e in counts.entries)
              if (e.value > 0) _line(kindWord(e.key), '${e.value}'),
          ],
        ),
        next: _retry,
        settings: widget.fixedTask == null ? _openSetup : null,
      ),
    );
  }

  /// Строка итога. Подпись занимает остаток ширины: «Среднее время поворотных» на 360 px
  /// распирало ряд на 13 px — проба это и поймала.
  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * .55),
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );

  // ─── ряд вариантов (липкий низ) ─────────────────────────────────────────

  Widget _options(BuildContext context, MentalRotationTask task) {
    final scheme = Theme.of(context).colorScheme;
    final options = _optionsOf(task);
    final correct = task.correctIdx;
    final feedback = _feedback;
    // 🔴 ШИРИНА КАРТОЧКИ — ОТ КАРКАСА, А НЕ ОТ ОКНА, и с вычтенными полями самой карточки
    // (отступ 4×2 и рамка, которая в разборе толще). Первый вариант считал от ширины окна и
    // забыл про эти 14 px: на 360×640 ряд из четырёх вариантов вылезал на 30 px вправо.
    return LayoutBuilder(
      builder: (context, c) {
        const chrome = 4 * 2 + 3 * 2;
        final side =
            ((c.maxWidth - 24 - (options.length - 1) * 8) / options.length -
                    chrome)
                .clamp(44.0, 132.0)
                .toDouble();
        // Неподвижные варианты рисуются ОДНИМ масштабом на всё задание: свой масштаб у каждого выдавал
        // бы пару «фигура + зеркало» одинаковым габаритом.
        final unit = _stillUnitFor(task, side);

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < options.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      _OptionCard(
                        index: i,
                        side: side,
                        border: feedback == null
                            ? scheme.outlineVariant
                            : i == correct
                            ? const Color(0xFF2E7D32)
                            : feedback.idx == i
                            ? scheme.error
                            : scheme.outlineVariant,
                        width: feedback == null ? 1 : 3,
                        note: feedback == null
                            ? null
                            : flawNote(
                                options[i],
                                oblique: task is ObliqueTask,
                              ),
                        onTap: () => _pick(i),
                        child: _optionArt(task, options[i], side, unit),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  double? _stillUnitFor(MentalRotationTask task, double side) {
    final shapes = switch (task) {
      RotationTask t => [for (final o in t.options) o.shape],
      MemoryTask t => [for (final o in t.rotation.options) o.shape],
      MissingTask t => [for (final o in t.options) o.shape],
      AssemblyTask t => [for (final o in t.options) o.shape],
      FormationTask t => [for (final o in t.options) o.shape],
      _ => const <Shape>[],
    };
    return shapes.isEmpty ? null : stillUnit(shapes, side);
  }

  Widget _optionArt(
    MentalRotationTask task,
    Object option,
    double side,
    double? unit,
  ) {
    // «Память»: пока эталон виден, в карточке пустое место РАЗМЕРОМ С РИСУНОК. Без него карточка
    // схлопывалась бы в полоску и ряд прыгал ровно тогда, когда человек переводит на него взгляд.
    if (_studying) {
      return SizedBox(
        width: side,
        height: side,
        key: const Key('пусто-память'),
      );
    }
    if (option is SameOption) {
      return SizedBox(
        width: side,
        height: side,
        child: Center(
          child: Text(
            option.answer ? mrWord('answerYes') : mrWord('answerNo'),
            style: TextStyle(
              fontSize: math.max(16, math.min(26, side / 3)),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
    final painter = switch (option) {
      RotationOption o => ShapePainter(o.shape, unit: unit),
      PieceOption o => ShapePainter(o.shape, unit: unit),
      ProjectionOption o => GridPainter(
        o.cells,
        fill: const Color(0xFFB39DDB),
        edge: const Color(0xFF6D5587),
      ),
      SectionOption o => GridPainter(
        o.cells,
        fill: const Color(0xFFB39DDB),
        edge: const Color(0xFF6D5587),
      ),
      NetOption o => MarkedCubePainter(o.faces),
      PrismOption o => MarkedPrismPainter(o, prismPalette(context)),
      ObliqueOption o => PolygonPainter(
        o.points,
        fill: const Color(0xFFCDBBE9),
        edge: const Color(0xFF4C1D95),
      ),
      ViewpointOption o when task is ViewpointTask => ShapePainter(
        task.shape,
        axis: task.axis,
        degrees: o.degrees,
      ),
      _ => null,
    };
    return SizedBox(
      width: side,
      height: side,
      child: painter == null ? null : CustomPaint(painter: painter),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.index,
    required this.side,
    required this.border,
    required this.width,
    required this.note,
    required this.onTap,
    required this.child,
  });

  final int index;
  final double side;
  final Color border;
  final double width;
  final String? note;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: mrFill('a11yOption', {'n': index + 1}),
    child: InkWell(
      key: Key('вариант$index'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      // 🔴 ГАБАРИТ КАРТОЧКИ НЕ МЕНЯЕТСЯ ОТ ОТВЕТА (жалоба e30392f6 «поле ездит вверх-вниз»): место
      // под подпись из двух строк есть всегда, а толстая рамка ответа съедает поле, а не растит
      // карточку. Иначе нижняя панель росла после каждого ответа и поле с эталоном прыгало.
      child: Container(
        padding: EdgeInsets.all(4 + (3 - width)),
        decoration: BoxDecoration(
          border: Border.all(color: border, width: width),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            child,
            SizedBox(
              width: side,
              height: MediaQuery.textScalerOf(context).scale(11) * 1.3 * 2,
              child: note == null
                  ? null
                  : Text(
                      note!,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.2,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Поле: вид задания, вопрос, эталон и — после промаха — разбор. Всё внутри высоты от каркаса.
/// Show only the reference shape, without answer choices or round state.
class RotationSetupPreview extends StatelessWidget {
  const RotationSetupPreview({super.key, required this.task});

  final MentalRotationTask task;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: _TaskField(
      task: task,
      height: 146,
      studying: task is MemoryTask,
      reviewing: false,
      reviewStep: 0,
      frames: const [],
    )._reference(context, 110),
  );
}

class _TaskField extends StatelessWidget {
  const _TaskField({
    required this.task,
    required this.height,
    required this.studying,
    required this.reviewing,
    required this.reviewStep,
    required this.frames,
  });

  final MentalRotationTask task;
  final double height;
  final bool studying;
  final bool reviewing;
  final int reviewStep;
  final List<ReplayFrame> frames;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 🔴 Эталон ОДНОГО размера в игре и в разборе (жалоба e30392f6): раньше в разборе он сжимался
    // с 0.62 до 0.42 высоты поля — вместе с ростом нижней панели это и было «ездит вверх-вниз».
    // Долю взяли такую, чтобы разбор (подсказка, кадры, шаг) помещался под эталоном без прокрутки.
    final base = (height * (height < 400 ? 0.40 : 0.44))
        .clamp(108.0, 320.0)
        .toDouble();
    return CenteredGameField.list(
      // Своя прокрутка на каждое задание: прошлое положение не переносится в новый раунд.
      key: ObjectKey(task),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Вид задания подписан в поле, а не в шапке: шапка — про счётчики, а смена задания
        // посреди партии должна быть видна рядом с вопросом.
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${mrWord('taskLabel')}: ${kindWord(task.kind)}',
              key: const Key('вид-задания'),
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          task is PrismNetTask
              ? prismPrompt()
              : promptOf(
                  task.kind,
                  view: switch (task) {
                    ProjectionTask t => t.view,
                    SectionTask t => t.view,
                    _ => null,
                  },
                  studying: studying,
                  exposureMs: task is MemoryTask
                      ? (task as MemoryTask).exposureMs
                      : 0,
                ),
          key: const Key('вопрос'),
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Center(child: _reference(context, base)),
        if (reviewing) ...[
          const SizedBox(height: 10),
          Text(
            mrWord('reviewTitle'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            task is PrismNetTask ? prismReview() : reviewHint(task.kind),
            key: const Key('разбор'),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
          ),
          if (frames.length > 1)
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: ui.Axis.horizontal,
                children: [
                  for (var i = 0; i < frames.length; i++)
                    Opacity(
                      opacity: i <= reviewStep ? 1 : 0.3,
                      child: Container(
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: i == reviewStep
                                ? const Color(0xFF2E7D32)
                                : scheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: CustomPaint(
                            painter: ShapePainter(frames[i].shape),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (frames.length > 1 &&
              reviewStep > 0 &&
              frames[reviewStep].axis != null)
            Text(
              mrFill('reviewStep', {
                'n': reviewStep,
                'axis': axisWord(frames[reviewStep].axis!),
              }),
              key: const Key('шаг-разбора'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
        ],
      ],
    );
  }

  /// Эталон задания. У каждого вида он свой — и это единственное место, где виды расходятся.
  Widget _reference(BuildContext context, double size) {
    final scheme = Theme.of(context).colorScheme;
    final t = task;

    Widget card(Widget child, {String? label, Key? key}) => Container(
      key: key,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF6D5587)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          if (label != null)
            Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );

    Widget art(CustomPainter painter, [double? s]) => SizedBox(
      width: s ?? size,
      height: s ?? size,
      child: CustomPaint(painter: painter),
    );

    // В разборе поворотного задания эталон сам доворачивается к правильному ответу.
    final replayShape = frames.isEmpty
        ? null
        : frames[reviewStep.clamp(0, frames.length - 1)].shape;

    return switch (t) {
      PrismNetTask n => card(
        art(PrismNetPainter(n, prismPalette(context))),
        label: prismFaceCount(n.faceCount),
        key: const Key('prism-net-reference'),
      ),
      NetTask n => card(
        art(
          NetPainter(
            n.net,
            n.markOfCell,
            paper: const Color(0xFFF3F0FF),
            edge: const Color(0xFF6D5587),
          ),
        ),
        label: kindWord(TaskKind.net),
        key: const Key('эталон-развёртка'),
      ),
      MemoryTask m =>
        studying || reviewing
            ? card(
                art(ShapePainter(replayShape ?? m.rotation.base)),
                label: L.t('mrReference'),
                key: const Key('эталон-память'),
              )
            : card(
                SizedBox(
                  width: size,
                  height: size,
                  child: Center(
                    child: Text(
                      '?',
                      style: TextStyle(
                        fontSize: size * 0.4,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                key: const Key('эталон-спрятан'),
              ),
      RotationTask r => card(
        art(ShapePainter(replayShape ?? r.base)),
        label: L.t('mrReference'),
        key: const Key('эталон-поворот'),
      ),
      ObliqueTask o => card(
        art(ObliqueBodyPainter(o.dims, o.section)),
        key: const Key('эталон-сечение'),
      ),
      ViewpointTask v => card(
        art(ShapePainter(v.shape)),
        label: L.t('mrReference'),
        key: const Key('эталон-ракурс'),
      ),
      // «Недостающая часть» и «Срез»: пустые кубики нарисованы контуром прямо на фигуре —
      // что заполнять и какой слой смотреть, видно на месте, а не угадывается.
      MissingTask m => card(
        art(ShapePainter(m.whole, ghost: m.hole)),
        label: L.t('mrReference'),
        key: const Key('эталон-пустота'),
      ),
      SectionTask s => card(
        art(ShapePainter(s.shape, ghost: s.rest)),
        label: L.t('mrReference'),
        key: const Key('эталон-слой'),
      ),
      FormationTask f => card(
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final v in [
              (f.views.top, viewWord(ProjectionView.top)),
              (f.views.front, viewWord(ProjectionView.front)),
              (f.views.side, viewWord(ProjectionView.side)),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    art(
                      GridPainter(
                        v.$1,
                        fill: const Color(0xFFB39DDB),
                        edge: const Color(0xFF6D5587),
                      ),
                      size * 0.28,
                    ),
                    Text(
                      v.$2,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        key: const Key('эталон-три-вида'),
      ),
      AssemblyTask a => card(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            art(ShapePainter(a.parts[0]), size * 0.44),
            const Text(
              '+',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            art(ShapePainter(a.parts[1]), size * 0.44),
          ],
        ),
        key: const Key('эталон-куски'),
      ),
      SameTask s => card(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            art(ShapePainter(s.left), size * 0.44),
            const Text(
              '?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            art(ShapePainter(s.right), size * 0.44),
          ],
        ),
        key: const Key('эталон-пара'),
      ),
      ProjectionTask p => card(
        art(ShapePainter(p.shape)),
        label: L.t('mrReference'),
        key: const Key('эталон-проекция'),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}

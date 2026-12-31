import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_mode_picker.dart';
import '../../shell/hub_screen.dart' show HubCardTap;
import '../../shell/setup_scroll.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/practice_run.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/suite_switch.dart';
import '../counting_common/mode_setup.dart';
import '../quick_count/screen.dart' show quickCountSetupPreview, quickCountSetupSummary;
import '../span_hub/trail_seed.dart';
import '../span_hub/trail_checkpoint.dart';
import 'model.dart';

/// «Кубики Корси» на общем каркасе.
///
/// Ряд вспыхивает блок за блоком, человек повторяет его тычками — с L10 задом
/// наперёд. Доска нерегулярная, поэтому она не сетка, а картинка с блоками в
/// заданных точках; размер берётся от высоты, которую дал каркас, и от ширины —
/// смотря что меньше. Ровно на этом ошибалась веб-версия: доска 400×420 стояла
/// числом и вылезала за экран 390.
enum Phase { ready, show, hold, recall, done }

/// Что показать в поле после нажатия: верно, промах или ничего.
enum Feedback { none, right, wrong }
enum _CorsiBeat { flash, dim, recall, result }

/// Личный рекорд размаха — тот же ключ, что у веб-половины (`bumpPersonalBest('corsi', 'span')`).
///
/// ⚠️ Мост пока не возит веб-пространство `psygames.`: `SharedState.set` отбрасывает ключ молча
/// (задача координатору d3eeeba9) — рекорд живёт до выхода с экрана. Ключ оставлен веб-ским нарочно:
/// после правки моста рекорд станет общим без переноса данных.
const corsiBestSpanKey = 'psygames.best.span.corsi';
const corsiGridBestSpanKey = 'psygames_corsi_grid_best_span';
// v2 deliberately ignores the old selection: the first launch after this
// update is on the grid, but a new explicit classic selection persists.
const corsiLayoutKey = 'psygames_corsi_layout_v2';

enum CorsiLayout { classic, grid }

String _layoutLabel(CorsiLayout layout) =>
    layout == CorsiLayout.grid ? L.t('corsiGridLabel') : L.t('classicLabel');

class CorsiScreen extends StatefulWidget {
  const CorsiScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<CorsiScreen> createState() => _CorsiScreenState();
}

class _CorsiScreenState extends State<CorsiScreen> with WidgetsBindingObserver {
  static const _quickRoute = '/games/quick-count';
  SpanTrailCheckpoint? _trail;
  int? _trailSeed;
  bool _trailLeaving = false;
  bool _finishing = false;
  final _completedRows = <List<int>>[];
  late LevelLadder _ladder;
  LevelLadder? _quickLadder;
  bool _quickSelected = false;
  final _ladders = <CorsiLayout, LevelLadder>{};
  CorsiLayout _layout = CorsiLayout.classic;
  bool _switchingLayout = false;

  /// Поле в зарядке — таблица 3×3, как в самой игре (просьба Дениса 26.12.2026). Меняется только
  /// рисунок: лестница, отчёт и рекорд те же. Шаг «Оценки» остаётся россыпью: с ней сняты нормы.
  late final bool _trainingRound = GamePreset.progressive;
  CorsiLayout get _fieldLayout => _trainingRound ? CorsiLayout.grid : _layout;
  bool get _specialLaunch => GamePreset.isWarmup || GamePreset.isTransit ||
      (GamePreset.autostart && !GamePreset.flag('hubModePicked'));
  String get _layoutStoreKey => SharedState.gamePreferenceKey('corsi_layout_v2');
  String get _bestKey => _layout == CorsiLayout.classic
      ? corsiBestSpanKey
      : SharedState.gamePreferenceKey('corsi_grid_best_span');

  LevelLadder _makeLadder(CorsiLayout layout) => LevelLadder(
        gameId: layout == CorsiLayout.grid ? 'corsi_grid' : 'corsi',
        sessionType: 'corsi', store: SharedLevelStore(widget.state));
  bool _counted = false;

  /// «Пробный заход» (веб `practice_run`): партия, которая не записывается никуда.
  late final PracticeRun _practice = PracticeRun(widget.state);
  CorsiGame? _game;
  Phase _phase = Phase.ready;
  Feedback _feedback = Feedback.none;

  /// Какой блок горит прямо сейчас (во время показа).
  int? _lit;

  /// Человек попросил ответ: партия кончается без зачёта, блоки показывают порядок.
  bool _revealed = false;

  /// Итог боя с боссом на вехе лестницы; null — боя в этой партии не было.
  bool? _boss;

  /// Все паузы — на игровых часах каркаса: пауза приложения останавливает показ и замер.
  GameTimer? _timer;
  _CorsiBeat? _beat;
  int? _due;
  int _flashIndex = 0;
  int? _startedAt;

  /// Длительность партии в секундах — для строки итога.
  int _seconds = 0;

  /// Рекорд размаха; null — рекорда ещё нет.
  int? _bestSpan;

  late final _answerFeedback = AnswerFeedback(widget.state);

  @override
  void initState() {
    super.initState();
    _trail = SpanTrailCheckpoint.capture(widget.state);
    _trailSeed = spanTrailSeed();
    if (_trail != null) WidgetsBinding.instance.addObserver(this);
    if (GamePreset.isTransit && GamePreset.flag('spanTrail')) {
      _layout = CorsiLayout.values.asNameMap()[GamePreset.str('layout')] ??
          CorsiLayout.classic;
    } else if (!_specialLaunch && widget.state.get(_layoutStoreKey) != 'classic') {
      _layout = CorsiLayout.grid;
    }
    _ladder = _ladders[_layout] = _makeLadder(_layout);
    _bestSpan = int.tryParse(widget.state.get(_bestKey) ?? '');
    _boot();
  }

  @override
  void dispose() {
    _leaveTrail();
    if (_trail != null) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveTrail();
  }

  Future<void> _boot() async {
    if (!_specialLaunch) {
      final other = _layout == CorsiLayout.grid ? CorsiLayout.classic : CorsiLayout.grid;
      final ladder = _ladders[other] = _makeLadder(other);
      await ladder.load();
      if (!mounted) return;
      final quick = _quickLadder = LevelLadder(
        gameId: 'quick_count',
        store: SharedLevelStore(widget.state),
      );
      await quick.load();
      if (!mounted) return;
    }
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (GamePreset.autostart && !_restoreTrail()) {
      _trail?.clear();
      _start();
    }
  }

  Future<void> _chooseLayout(CorsiLayout layout) async {
    if (_phase != Phase.ready || _switchingLayout || _specialLaunch || layout == _layout) return;
    setState(() => _switchingLayout = true);
    await widget.state.set(_layoutStoreKey, layout.name);
    if (!mounted) return;
    setState(() {
      _layout = layout;
      _ladder = _ladders[layout]!..activateForCurrentScreen();
      _bestSpan = int.tryParse(widget.state.get(_bestKey) ?? '');
      _switchingLayout = false;
      _reset();
    });
  }

  void _reset() {
    _counted = false;
    _finishing = false;
    _timer?.cancel();
    _beat = null;
    _due = null;
    _flashIndex = 0;
    _completedRows.clear();
    _answerFeedback.clear();
    // В шаге зарядки и «Оценки» правила задаёт шаг: длина ряда, темп и направление
    // (см. LevelParams.preset). Уровень человека — только потолок длины.
    _game = GamePreset.isPreset
        ? CorsiGame(
            level: _ladder.level,
            params: LevelParams.preset(
              level: _ladder.level,
              want: GamePreset.num('startLen', 3),
              reverse: GamePreset.str('mode', 'forward') == 'backward',
            ),
          )
        : CorsiGame(level: _ladder.level, rnd: Random(_trailSeed));
    _phase = Phase.ready;
    _feedback = Feedback.none;
    _lit = null;
    _revealed = false;
    _boss = null;
    _startedAt = null;
    _seconds = 0;
    // Новая раздача — партия снова зачётная. Без этого одна открытая карточка
    // разбора замораживала лестницу: отметка общая на всё приложение.
    LessonUsed.reset();
  }

  void _start() {
    if (_switchingLayout) return;
    // Пробный заход (веб `practice_run`) решается ДО первого стимула; в шаге зарядки его не бывает.
    if (_phase == Phase.ready) {
      _practice.decide(allowed: _trail == null && !GamePreset.isPreset);
    }
    _startedAt ??= gameNow();
    _showSequence();
  }

  void _restart() {
    _trail?.clear();
    setState(_reset);
    if (_trail != null) _start();
  }

  void _saveTrail() {
    final g = _game;
    final started = _startedAt;
    if (_trail == null || _trailLeaving || _finishing || g == null || started == null ||
        _phase == Phase.done || _phase == Phase.ready) {
      return;
    }
    final now = gameNow();
    final due = _due;
    _trail!.write({
      'level': g.level, 'layout': _layout.name, 'phase': _phase.name,
      'beat': _beat?.name, 'index': _flashIndex,
      'remaining': due == null ? null : max(0, due - now),
      'elapsed': max(0, now - started),
      'completed': _completedRows, 'current': g.answer,
    });
  }

  void _leaveTrail() {
    if (_trail == null || _trailLeaving) return;
    _saveTrail();
    _trailLeaving = true;
    _timer?.cancel();
  }

  bool _restoreTrail() {
    final data = _trail?.read();
    final seed = _trailSeed;
    if (data == null || seed == null || data['level'] != _ladder.level ||
        data['layout'] != _layout.name) {
      return false;
    }
    try {
      final phase = Phase.values.byName(data['phase'] as String);
      final beatName = data['beat'] as String?;
      final beat = beatName == null ? null : _CorsiBeat.values.byName(beatName);
      final remaining = data['remaining'] as int?;
      final index = data['index'] as int;
      final elapsed = data['elapsed'] as int;
      final completed = [
        for (final row in data['completed'] as List) (row as List).cast<int>().toList(),
      ];
      final current = (data['current'] as List).cast<int>().toList();
      final replayed = CorsiGame.restoreTrail(
        level: _ladder.level, seed: seed, completed: completed, current: current,
      );
      if (replayed == null || elapsed < 0 ||
          (remaining != null && remaining < 0) || (beat == null) != (remaining == null)) {
        return false;
      }
      final (game: g, outcome: outcome) = replayed;
      final feedback = switch (outcome) {
        TapOutcome.roundWon => Feedback.right,
        TapOutcome.roundLost => Feedback.wrong,
        _ => Feedback.none,
      };
      final maxWait = switch (beat) {
        _CorsiBeat.flash => g.params.tickMs,
        _CorsiBeat.dim => g.params.flashMs,
        _CorsiBeat.recall => g.params.holdMs,
        _CorsiBeat.result => feedback == Feedback.right ? 600 : 700,
        null => 0,
      };
      if ((remaining ?? 0) > maxWait || index < 0 || index > g.sequence.length ||
          (beat == _CorsiBeat.dim && index == g.sequence.length) ||
          !switch (phase) {
            Phase.show => current.isEmpty && (beat == _CorsiBeat.flash || beat == _CorsiBeat.dim),
            Phase.hold => current.isEmpty && beat == _CorsiBeat.recall && g.params.holdMs > 0,
            Phase.recall => feedback == Feedback.none ? beat == null : beat == _CorsiBeat.result,
            _ => false,
          }) {
        return false;
      }
      if (data['lesson'] == true) LessonUsed.mark();
      setState(() {
        _game = g;
        _startedAt = gameNow() - elapsed;
        _phase = phase;
        _feedback = feedback;
        _lit = beat == _CorsiBeat.dim ? g.sequence[index] : null;
        _flashIndex = index;
        _completedRows.addAll(completed);
      });
      if (beat != null) _schedule(beat, remaining!, index);
      return true;
    } on ArgumentError {
      return false;
    } on TypeError {
      return false;
    }
  }

  void _schedule(_CorsiBeat beat, int delay, [int index = 0]) {
    _timer?.cancel();
    _beat = beat;
    _due = gameNow() + delay;
    _flashIndex = index;
    _timer = gameTimeout(Duration(milliseconds: delay), () {
      if (!mounted || _trailLeaving) return;
      _beat = null;
      _due = null;
      switch (beat) {
        case _CorsiBeat.flash:
          _flash(index);
        case _CorsiBeat.dim:
          setState(() => _lit = null);
          final params = _game!.params;
          _schedule(_CorsiBeat.flash, params.tickMs - params.flashMs, index + 1);
        case _CorsiBeat.recall:
          setState(() => _phase = Phase.recall);
          _saveTrail();
        case _CorsiBeat.result:
          _afterFeedback();
      }
    });
    _saveTrail();
  }

  /// Показ ряда: блок горит `flashMs`, следующий начинается через `tickMs`. Первый — тоже через
  /// `tickMs`, как веб-интервал: секунда «разгона» на то, чтобы перевести взгляд на доску.
  void _showSequence() {
    setState(() {
      _phase = Phase.show;
      _feedback = Feedback.none;
      _lit = null;
    });
    _schedule(_CorsiBeat.flash, _game!.params.tickMs);
  }

  void _flash(int i) {
    final g = _game!;
    if (!mounted) return;
    if (i >= g.sequence.length) {
      // Выше потолка объёма между показом и вводом стоит задержка — ось сложности.
      setState(() => _phase = g.params.holdMs > 0 ? Phase.hold : Phase.recall);
      if (g.params.holdMs == 0) {
        _saveTrail();
        return;
      }
      _schedule(_CorsiBeat.recall, g.params.holdMs);
      return;
    }
    setState(() => _lit = g.sequence[i]);
    _schedule(_CorsiBeat.dim, g.params.flashMs, i);
  }

  void _tap(int block) {
    final g = _game!;
    if (_phase != Phase.recall || _feedback != Feedback.none || isGameHeld() || _trailLeaving) return;
    final outcome = g.tap(block);
    if (outcome == TapOutcome.progress || outcome == TapOutcome.ignored) {
      if (outcome == TapOutcome.progress) unawaited(_answerFeedback.show('board', 'board'));
      setState(() {});
      if (outcome == TapOutcome.progress) _saveTrail();
      return;
    }
    final won = outcome == TapOutcome.roundWon;
    unawaited(_answerFeedback.show('board', won ? 'board' : null, right: won));
    if (won) {
      // Рекорд — по ходу, как веб `bumpPersonalBest`: «дошёл дальше, чем когда-либо» видно сразу.
      // Пробный заход в рекорд не идёт (веб: `roundCounts` = … && !practiceRef): партия не записывается никуда.
      if (!_practice.now && !GamePreset.flag('spanTrail') && g.span > (_bestSpan ?? 0)) {
        _bestSpan = g.span;
        widget.state.set(_bestKey, '${g.span}');
      }
    }
    setState(() => _feedback = won ? Feedback.right : Feedback.wrong);
    // Паузы взяты из веб-версии: после промаха человек успевает понять, где сбился.
    _schedule(_CorsiBeat.result, won ? 600 : 700);
  }

  void _afterFeedback() {
    final g = _game!;
    if (g.finished) {
      _finish();
      return;
    }
    setState(() {
      if (_trail != null) _completedRows.add(g.answer);
      _feedback == Feedback.right ? g.nextRound() : g.retryRound();
      _feedback = Feedback.none;
    });
    _showSequence();
  }

  /// Показать ответ: как у соседних перенесённых игр — партия заканчивается и в
  /// лестницу НЕ идёт ни победой, ни провалом. Подсмотренный ряд не должен ни
  /// поднимать уровень, ни опускать его.
  void _reveal() {
    _timer?.cancel();
    _trail?.clear();
    setState(() {
      _revealed = true;
      _phase = Phase.done;
      _feedback = Feedback.none;
      _lit = null;
    });
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _trail?.clear();
    final g = _game!;
    final seconds = _startedAt == null ? 0 : ((gameNow() - _startedAt!) / 1000).round();
    _seconds = seconds;
    // ⚠️ ПРОБНЫЙ ЗАХОД РАЗБИРАЕТСЯ ПЕРВЫМ (веб `settlePracticeRun`): ни уровня, ни отчёта, ни звёзд, ни боя.
    if (await _practice.settle()) {
      if (!mounted) return;
      setState(() {
        _phase = Phase.done;
        _feedback = Feedback.none;
        _lit = null;
      });
      return;
    }
    if (!mounted || !identical(_game, g)) return;
    /*
     * 🔴 МЕТКИ ПАРТИИ — КАК У ВЕБ-ЭКРАНА, А В ШАГЕ «ОЦЕНКИ» — МЕТКИ ШАГА.
     * «Оценка» опознаёт партию по difficulty и mode ДОСЛОВНО (sessionFitsStep,
     * frontend/src/services/assessment.ts) и берёт метрику из details.span. Без
     * этого домен «пространственная рабочая память» молча считался средним
     * (z = 0): замер 30.09.2026 — партия уходила с difficulty = уровень, без
     * details. Вне шага — как пишет corsi.tsx: difficulty = направление,
     * mode = L<уровень>.
     */
    final direction = g.params.reverse ? 'backward' : 'forward';
    final preset = GamePreset.isPreset;
    final difficulty = preset ? GamePreset.str('diff', 'medium') : direction;
    final mode = preset ? direction : _layout == CorsiLayout.grid ? 'grid-L${g.level}' : 'L${g.level}';
    // The existing history recovery interprets details.level on every corsi
    // session as a classic level. Keep the grid's level separately named.
    final details = <String, Object?>{
      if (_layout == CorsiLayout.grid) 'grid_level': g.level else 'level': g.level,
      'span': g.span,
      if (!_specialLaunch) 'layout': _layout.name,
    };
    // Уровень взят, если человек повторил ряд той длины, с которой уровень начинается.
    // Веха как в вебе (corsi.tsx, BOSS_EVERY = 3): каждый третий ЗАСЧИТАННЫЙ уровень —
    // бой «сложи подсвеченные», резкая смена правила: память позиций → счёт чисел.
    // Бой идёт ДО итога партии; пока он открыт, поле держит последний отклик и нажатий
    // не принимает (_tap ждёт Feedback.none), а «спокойного момента» для правила
    // уровня ещё нет — карточка правила не встанет поверх боя.
    bool? boss;
    var counted = false;
    if (g.passed) {
      boss = await BossRound.winThenBoss(context, _ladder,
          type: BossType.counting,
          color: const Color(0xFF0083B0),
          win: () async {
            counted = await _ladder.win(score: g.score, timeSeconds: seconds, errors: g.errors,
                mode: mode, difficulty: difficulty, details: details);
            return counted;
          });
    } else {
      await _ladder.fail(score: g.score, timeSeconds: seconds, errors: g.errors,
          mode: mode, difficulty: difficulty, details: details);
    }
    if (!mounted || !identical(_game, g)) return;
    setState(() {
      _counted = counted;
      _phase = Phase.done;
      _feedback = Feedback.none;
      _lit = null;
      _boss = boss;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final home = showPersonalGameHome(_phase == Phase.ready);
    final quick = _quickLadder;
    if (home && _quickSelected && quick != null) {
      return CountingModeSetup(
        title: L.t('corsi'),
        slug: 'quick-count',
        icon: Icons.bubble_chart_outlined,
        ladder: quick,
        preview: quickCountSetupPreview(quick.level),
        summary: quickCountSetupSummary(quick.level),
        rules: L.t('qcIntro'),
        onLesson: () => openDemoLesson(context, title: L.t('quickCount'),
            trials: [DemoTrial(text: '', rule: L.t('teachCountGroups'))]),
        settings: [_modeList()],
        onPick: (level) => setState(() => quick.selectForSetup(level)),
        onStart: () => Navigator.of(context).pop(HubCardTap(
          _quickRoute,
          replace: true,
          launchParams: {
            'auto': '1',
            'awaitQuickCountEntrance': '1',
            if (quick.isReplay) 'menuReplayLevel': '${quick.level}',
          },
        )),
      );
    }
    final shell = GameShell(
      allowPause: !home,
      startAction: home && !_switchingLayout ? GameStartAction(onTap: _start) : null,
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(gameId: 'corsi', level: _ladder.level, state: widget.state, calm: _phase == Phase.ready || _phase == Phase.done),
      title: L.t('corsi'),
      onLesson: () async {
        final lesson = openDemoLesson(context,
            title: L.t('corsi'), trials: corsiLessonTrials(layout: _fieldLayout));
        _saveTrail();
        await lesson;
      },
      // Шапка — как у веба: охват, длина показа / набрано, рекорд, уровень. Ошибок в шапке нет
      // НАМЕРЕННО (corsi.tsx): при подстройке сложности ошибка — норма, красный счётчик наказывает
      // за то, чего требует обучение.
      hud: [
        HudItem(label: L.t('hud_span'), value: '${g.span}', icon: Icons.straighten),
        _phase == Phase.show
            ? HudItem(label: L.t('lengthLabel'), value: '${g.sequence.length}', icon: Icons.visibility_outlined)
            : HudItem(
                label: L.t('hud_entered'),
                value: '${g.answer.length}/${g.sequence.length}',
                icon: Icons.touch_app_outlined),
        if (_bestSpan != null)
          HudItem(label: L.t('hud_best'), value: '$_bestSpan', icon: Icons.emoji_events_outlined),
        if (!GamePreset.isPreset) HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
      ],
      field: (context, h) => _phase == Phase.done
          ? _result(g, h)
          : AnswerMark(
              feedback: _answerFeedback,
              value: 'board',
              child: _Board(
                game: g,
                phase: _phase,
                feedback: _feedback,
                lit: _lit,
                revealed: _revealed,
                layout: _fieldLayout,
                onStart: _start,
                onTap: _tap,
                practice: GamePreset.isPreset ? null : _practice,
                relatedGames: !_specialLaunch && !GamePreset.flag('hubModePicked')
                    ? SuiteSwitch(route: '/games/corsi', state: widget.state, openPicker: true)
                    : null,
                layoutSelector: !_specialLaunch ? _modeList() : null,
                lead: home ? _setupLead(_layout, _ladder, (level) => setState(() {
                  _ladder.selectForSetup(level);
                  _reset();
                })) : null,
              ),
            ),
      auxRow: AuxBar(children: [
        AuxAction(
          // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
          inPause: true,
          icon: Icons.refresh,
          label: L.t('restart'),
          onPressed: _restart,
        ),
        if (!home) AuxAction(
          icon: Icons.visibility_outlined,
          label: L.t('puzzleShowSolution'),
          tint: const Color(0xFFB45309),
          onPressed: _phase == Phase.recall && _feedback == Feedback.none ? _reveal : null,
        ),
      ]),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
      ],
    );
    if (_trail == null) return shell;
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leaveTrail();
      },
      child: shell,
    );
  }

  Widget _setupLead(CorsiLayout layout, LevelLadder ladder, ValueChanged<int> pick) {
    final preview = CorsiGame(level: ladder.level);
    return GameSetupLead.ranked(
      slug: 'corsi', icon: Icons.grid_on, ladder: ladder,
      preview: LayoutBuilder(
        key: ValueKey('corsi-setup-${ladder.level}'),
        builder: (_, box) => CorsiBoardView(
          width: box.maxWidth,
          height: 146,
          layout: layout,
          block: (i, _) => _Block(
            index: i, game: preview, phase: Phase.show, feedback: Feedback.none,
            lit: 4, order: 0, onTap: (_) {}, preview: true,
          ),
        ),
      ),
      onPick: pick,
    );
  }

  Widget _modeList() => GameModeList(
    key: const Key('corsi-layout-selector'),
    options: [
      for (final layout in [CorsiLayout.grid, CorsiLayout.classic])
        (
          route: layout.name, name: _layoutLabel(layout), description: '',
          art: null, icon: layout == CorsiLayout.grid ? Icons.grid_on : Icons.scatter_plot,
          level: _ladders[layout]!.level, levelKey: _ladders[layout]!.gameId,
        ),
      (
        route: _quickRoute, name: L.t('quickCount'), description: '', art: null,
        icon: Icons.bubble_chart_outlined, level: _quickLadder!.level, levelKey: 'quick_count',
      ),
    ],
    selectedRoute: _quickSelected ? _quickRoute : _layout.name,
    onSelect: (mode) {
      if (_switchingLayout) return;
      setState(() => _quickSelected = mode.route == _quickRoute);
      if (_quickSelected) {
        _quickLadder!.activateForCurrentScreen();
      } else {
        _ladder.activateForCurrentScreen();
        _chooseLayout(CorsiLayout.values.byName(mode.route));
      }
    },
    settingsFor: (mode) => _switchingLayout ? null : () => _openModeSetup(mode.route),
  );

  Future<void> _openModeSetup(String route) async {
    if (_phase != Phase.ready || _switchingLayout) return;
    final layout = route == _quickRoute ? null : CorsiLayout.values.byName(route);
    final ladder = layout == null ? _quickLadder! : _ladders[layout]!;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: StatefulBuilder(
          builder: (_, update) => SingleChildScrollView(
            key: ValueKey('corsi-settings-${layout?.name ?? 'quick-count'}'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              children: [
                Text(layout == null ? L.t('quickCount') : _layoutLabel(layout),
                    style: Theme.of(context).textTheme.titleLarge),
                if (layout == null)
                  GameSetupLead.ranked(
                    slug: 'quick-count', icon: Icons.bubble_chart_outlined,
                    ladder: ladder, preview: quickCountSetupPreview(ladder.level),
                    onPick: (level) => update(() => ladder.selectForSetup(level)),
                  )
                else
                  _setupLead(layout, ladder, (level) {
                    update(() => ladder.selectForSetup(level));
                    if (mounted && layout == _layout) setState(_reset);
                  }),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): «дальше» — сразу следующий ряд (после победы
  /// лестница уже на следующем уровне), «Настройки» — экран «Начать» с плашками набора. Счёт, время, ошибки —
  /// то, что веб показывает экраном итога. Подсмотренный ответ в лестницу не идёт: итог «ещё раз» без
  /// автоперехода, а под ним — доска с номерами ряда, чтобы ответ можно было разглядеть.
  Widget _result(CorsiGame g, double h) => SizedBox(
        height: h,
        child: LevelResult.rankedRound(
          passed: g.passed && !_revealed,
          playedLevel: g.level,
          ladder: _ladder,
          countedWin: _counted,
          personal: !_revealed && !GamePreset.isPreset && !_practice.used,
          score: _revealed
              ? null
              : '${L.t('score')}: ${g.score} · ${L.t('time')}: ${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}'
                  ' · ${L.t('errors')}: ${g.errors}',
          details: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_specialLaunch) Text(_layoutLabel(_layout), key: const Key('corsi-result-layout')),
              BossOutcomeLine(_boss),
              PracticeRunSpent(controller: _practice),
              if (_revealed)
                SizedBox(
                  height: h * 0.5,
                  child: _Board(
                    game: g,
                    phase: _phase,
                    feedback: _feedback,
                    lit: _lit,
                    revealed: true,
                    layout: _fieldLayout,
                    onStart: _start,
                    onTap: (_) {},
                  ),
                ),
            ],
          ),
          next: () {
            setState(_reset);
            _start();
          },
          settings: () => setState(_reset),
        ),
      );
}

/// Доска: девять блоков в заданных точках, размер — от поля каркаса.
class _Board extends StatelessWidget {
  const _Board({
    required this.game,
    required this.phase,
    required this.feedback,
    required this.lit,
    required this.revealed,
    required this.layout,
    required this.onStart,
    required this.onTap,
    this.practice,
    this.lead,
    this.layoutSelector,
    this.relatedGames,
  });

  final CorsiGame game;
  final Phase phase;
  final Feedback feedback;
  final int? lit;
  final bool revealed;
  final CorsiLayout layout;
  final Widget? layoutSelector;
  final Widget? relatedGames;
  final VoidCallback onStart;
  final void Function(int) onTap;

  /// «Пробный заход» — переключатель на экране настройки (личная игра).
  final PracticeRun? practice;
  final Widget? lead;

  @override
  Widget build(BuildContext context) {
    if (phase == Phase.ready) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?lead,
            if (layoutSelector != null) ...[const SizedBox(height: 12), layoutSelector!, const SizedBox(height: 12)],
            Text(
              _direction(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (practice != null) PracticeRunSwitch(controller: practice!),
            ?relatedGames,
            if (lead == null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: onStart, child: Text(L.t('start'))),
            ],
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        // The direction is visible before the first flash. Keep the same
        // space above the board on recall so the positions don't move.
        final showing = phase == Phase.show || phase == Phase.hold;
        final styles = Theme.of(context).textTheme;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (phase != Phase.done)
                  Visibility(
                    visible: showing,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Text(L.t('memorize'), style: styles.bodyMedium, maxLines: 1),
                  ),
                Text(
                  phase == Phase.done ? L.t('puzzleShowSolution') : _direction(),
                  key: const Key('corsi-direction-prompt'),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: styles.titleSmall,
                ),
              ]),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (_, field) => Align(
                  alignment: Alignment.topCenter,
                  child: CorsiBoardView(
                    width: max(0.0, c.maxWidth - 24),
                    height: field.maxHeight,
                    layout: layout,
                    block: (i, side) => _Block(
                      index: i,
                      game: game,
                      phase: phase,
                      feedback: feedback,
                      lit: lit,
                      order: revealed ? game.expected.indexOf(i) + 1 : 0,
                      onTap: onTap,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _direction() =>
      game.params.reverse ? L.t('reproduceBackward') : L.t('reproduceForward');
}

class _Block extends StatelessWidget {
  const _Block({
    required this.index,
    required this.game,
    required this.phase,
    required this.feedback,
    required this.lit,
    required this.order,
    required this.onTap,
    this.preview = false,
  });

  final int index;
  final CorsiGame game;
  final Phase phase;
  final Feedback feedback;
  final int? lit;

  /// Номер блока в ответе (1…n), когда показан ответ; 0 — блок в ответ не входит.
  final int order;
  final void Function(int) onTap;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tapped = game.answer.contains(index);
    final last = game.answer.isNotEmpty && game.answer.last == index;

    Color fill = scheme.surfaceContainerHighest;
    if (order > 0) {
      fill = scheme.primaryContainer;
    } else if (phase == Phase.show && lit == index) {
      fill = scheme.primary;
    } else if (feedback == Feedback.right && last) {
      fill = scheme.primary;
    } else if (feedback == Feedback.wrong && last) {
      fill = scheme.errorContainer;
    } else if (tapped) {
      fill = scheme.secondary;
    }

    final enabled = !preview && phase == Phase.recall && feedback == Feedback.none;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: Key(preview ? 'corsi-preview-block-$index' : 'corsi-block-$index'),
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? () => onTap(index) : null,
        child: order > 0
            ? Center(
                child: Text('$order',
                    key: Key('corsi-order-$index'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: scheme.onPrimaryContainer)),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

/// Доска Корси — ОДНА для партии и для разбора: девять блоков в точках веб-доски,
/// масштаб от меньшего из ширины и высоты. Разбор, нарисованный «похоже», учил бы не
/// той игре: здесь трудность и есть расположение блоков.
class CorsiBoardView extends StatelessWidget {
  const CorsiBoardView({
    super.key,
    required this.width,
    required this.height,
    required this.block,
    this.route = const [],
    this.layout = CorsiLayout.classic,
  });

  final double width;
  final double height;
  final Widget Function(int index, double side) block;

  /// Линия маршрута через центры блоков — только в разборе.
  final List<int> route;
  final CorsiLayout layout;

  @override
  Widget build(BuildContext context) {
    final scale = max(0.0, min(width / corsiBoardWidth, height / corsiBoardHeight));
    final side = (layout == CorsiLayout.grid ? 92 : 60) * scale;
    final positions = layout == CorsiLayout.grid ? corsiGridPositions : corsiPositions;
    return SizedBox(
      width: corsiBoardWidth * scale,
      height: corsiBoardHeight * scale,
      child: Stack(
        children: [
          if (route.length > 1)
            Positioned.fill(
              child: CustomPaint(
                painter: _RoutePainter(route, scale, Theme.of(context).colorScheme.primary, positions),
              ),
            ),
          for (var i = 0; i < positions.length; i++)
            Positioned(
              left: positions[i].x * scale - side / 2,
              top: positions[i].y * scale - side / 2,
              width: side,
              height: side,
              child: block(i, side),
            ),
        ],
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route, this.scale, this.color, this.positions);
  final List<int> route;
  final double scale;
  final Color color;
  final List<({double x, double y})> positions;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 4 * scale
      ..strokeCap = StrokeCap.round;
    for (var k = 1; k < route.length; k++) {
      final a = positions[route[k - 1]];
      final b = positions[route[k]];
      canvas.drawLine(Offset(a.x * scale, a.y * scale), Offset(b.x * scale, b.y * scale), paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.route != route || old.scale != scale || old.color != color || old.positions != positions;
}

/// Доска разбора: блоки ряда пронумерованы в ПОРЯДКЕ НАЖАТИЯ, между ними — маршрут.
/// `level` и `sequence` — те, по которым пример собран, чтобы проба могла сыграть
/// показанный ответ настоящей партией.
class CorsiLessonArt extends StatelessWidget {
  const CorsiLessonArt({
    super.key,
    required this.level,
    required this.sequence,
    this.missedStep,
    this.layout = CorsiLayout.classic,
  });

  final int level;

  /// Ряд в порядке ПОКАЗА.
  final List<int> sequence;

  /// Шаг ответа (с нуля), вспышку которого человек пропустил взглядом: на доске «?».
  final int? missedStep;
  final CorsiLayout layout;

  /// Порядок нажатия — правилом самой игры, а не своей копией.
  List<int> get order => CorsiGame(level: level, sequence: sequence).expected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final answer = order;
    // Пропорции доски 400×420 сохранены: расположение блоков и есть задача. Ужимает
    // её под экран общая DemoCard — по ширине и, с #22, по высоте.
    return CorsiBoardView(
      width: 280,
      height: 294,
      layout: layout,
      route: missedStep == null ? answer : const [],
      block: (i, side) {
        final step = answer.indexOf(i);
        final missed = step >= 0 && step == missedStep;
        final fill = step < 0
            ? scheme.surface
            : missed
                ? scheme.errorContainer
                : scheme.primaryContainer;
        return DecoratedBox(
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(10)),
          child: step < 0
              ? const SizedBox.expand()
              : Center(
                  child: Text(
                    missed ? '?' : '${step + 1}',
                    key: Key('corsi-lesson-block-$i'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: side * 0.42,
                      color: missed ? scheme.onErrorContainer : scheme.onPrimaryContainer,
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// Примеры разбора — ИЗ ГЕНЕРАТОРА САМОЙ ИГРЫ, не придуманные: ряд тянет
/// `CorsiGame.drawSequence`, порядок ответа считает `CorsiGame.expected`.
///
/// Три приёма, и каждый про то, на чём здесь ошибаются:
/// · маршрут — вспышки складывают в путь, а не держат по одной (прямой порядок, L2);
/// · обратный порядок — путь запоминают вперёд, а проходят с конца (с L10);
/// · взгляд на доске — одна пропущенная вспышка рвёт весь маршрут, «?» на её месте.
List<DemoTrial> corsiLessonTrials({Random? rnd, CorsiLayout layout = CorsiLayout.classic}) {
  final r = rnd ?? Random(930);
  final forward = CorsiGame(level: 2, rnd: r).sequence;
  final backward = CorsiGame(level: 10, rnd: r).drawSequence(4);
  return [
    DemoTrial(
      text: '',
      sub: L.t('reproduceForward'),
      rule: L.t('teachCorsiPath'),
      art: CorsiLessonArt(level: 2, sequence: forward, layout: layout),
    ),
    DemoTrial(
      text: '',
      sub: L.t('reproduceBackward'),
      rule: L.t('teachCorsiBackward'),
      art: CorsiLessonArt(level: 10, sequence: backward, layout: layout),
    ),
    DemoTrial(
      text: '',
      sub: L.t('reproduceForward'),
      rule: L.t('teachCorsiEyes'),
      art: CorsiLessonArt(level: 2, sequence: forward, missedStep: 2, layout: layout),
    ),
  ];
}

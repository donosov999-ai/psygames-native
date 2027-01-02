import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/level_rules.dart';
import 'circle.dart';
import 'field.dart';
import 'model.dart';

/// «Трекер объектов» на общем каркасе — игра про удержание нескольких целей.
///
/// 🔴 ПОЛЕ КВАДРАТНОЕ И БЕРЁТ СТОРОНУ У МЕНЬШЕЙ ИЗ ДВУХ ВЕЛИЧИН. В вебе сторона
/// считалась ТОЛЬКО от ширины экрана (`min(640, max(240, ширина − 16))`), и на
/// низком экране квадрат вылезал за низ — та самая жалоба «игры ездят». Здесь
/// сторона = min(ширина поля, высота поля каркаса), и высота приходит числом.
///
/// ⚠️ РАЗМЕР ШАРИКА ПЕРЕНЕСЁН ИЗ ВЕБА ВМЕСТЕ С НИЖНЕЙ ГРАНИЦЕЙ 48 ТОЧЕК. Это не
/// украшение: на малых полях доля радиуса даёт шарик, в который не попасть пальцем.
/// Правило вёрстки здесь такое же правило, как правило игры, и переносится так же.
class ObjectTrackerScreen extends StatefulWidget {
  const ObjectTrackerScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<ObjectTrackerScreen> createState() => _ObjectTrackerScreenState();
}

enum _Phase { setup, preview, moving, selection, reveal, result }

class _ObjectTrackerScreenState extends State<ObjectTrackerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, AuthoredAttempt<ObjectTrackerScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  static const Duration _previewFor = Duration(milliseconds: 1800);
  static const Duration _revealFor = Duration(milliseconds: 1200);
  static const double _reducedStepMs = 250;

  /// У режимов свои уровни и звёзды; прежний прогресс игры — у «Вразброс».
  late final _ladders = {
    for (final layout in TrackerLayout.values)
      layout: LevelLadder(
        gameId: layout == TrackerLayout.grid ? 'object_tracker_grid' : 'object_tracker',
        sessionType: 'object_tracker',
        store: SharedLevelStore(widget.state),
        // Потолка нет (правило Дениса 06.09): выше 41-го растёт скорость.
        maxLevel: 999,
      ),
  };
  TrackerLayout _layout = TrackerLayout.free;
  LevelLadder get _ladder => _ladders[_layout]!;
  String get _layoutKey => SharedState.gamePreferenceKey('object_tracker_layout');
  late Ticker _ticker;
  late final VoidCallback _stopListeningToHold;
  Duration _lastTick = Duration.zero;

  TrackerCircle? _circle;
  ObjectTrackerRound? get _round => _circle?.round;

  /// Который круг уровня идёт (с нуля) и сколько их взято и потеряно.
  int _index = 0, _wins = 0, _losses = 0;

  /// Сумма по кругам — строка итога говорит про весь уровень.
  int _hits = 0, _total = 0, _extra = 0;
  GameTimer? _queued;
  bool get _decided =>
      _wins >= trackerCirclesToWin || _losses > trackerCircles - trackerCirclesToWin;
  TrackerWorld? _world;
  _Phase _phase = _Phase.setup;
  final List<String> _selected = [];
  /// Сыгранный уровень — для общего итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;
  bool _reduced = false;
  bool _ready = false;
  bool _submitted = false;
  bool _countedWin = false;
  bool _ranked = false;
  bool _useLaunchLevel = true;
  int _attempt = 0;
  double _carryMs = 0;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    // Шаг тропы и зарядки несёт режим сам (`layout=grid`), личный выбор его не меняет.
    final own = showPersonalGameHome(true);
    final name = own ? widget.state.get(_layoutKey) : GamePreset.str('layout');
    _layout = TrackerLayout.values.asNameMap()[name] ?? TrackerLayout.free;
    _ticker = createTicker(_onTick);
    _stopListeningToHold = onGameHold((held) {
      if (!held) _lastTick = Duration.zero;
    });
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _queued?.cancel();
    _ticker.dispose();
    _stopListeningToHold();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    if (showPersonalGameHome(true)) {
      for (final layout in TrackerLayout.values) {
        if (layout != _layout) await _ladders[layout]!.load();
      }
    }
    // Выбранная грузится последней: она и есть «текущая» для паузы и карты уровней.
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!showPersonalGameHome(true)) _preview(restoreTrail: true);
      _ready = true;
    });
  }

  /// Зерно круга — `object-tracker-<уровень>`, как в вебе: тот же уровень даёт
  /// тот же расклад, и «ещё раз» повторяет ровно ту партию.
  /// 🔴 УРОВЕНЬ ПАРТИИ — ИЗ ШАГА ЗАРЯДКИ, ЕСЛИ ШАГ ЕГО ЗАДАЛ, ИНАЧЕ ЛИЧНЫЙ.
  ///
  /// Как в вебе (`object-tracker.tsx`: `Math.min(LEVELS, num('level', lvl.level))`):
  /// шаг несёт уровень по правилу «освоенный минус 20 %», а потолок лестницы
  /// держится и здесь — выше генератор не растёт. Зерно строится от него же.
  /// Уровень шага зарядки — но не выше предела лестницы: с 02.10.2026 это 999, а не прежний потолок 41.
  int get _playLevel => _useLaunchLevel
      ? GamePreset.num('level', _ladder.level).clamp(1, _ladder.maxLevel)
      : _ladder.level;

  String get _seed => authoredTaskId ??
      (_layout == TrackerLayout.grid ? 'object-tracker-grid-$_playLevel' : 'object-tracker-$_playLevel');

  void _preview({bool restoreTrail = false}) {
    _attempt += 1;
    _wins = _losses = _hits = _total = _extra = 0;
    _countedWin = false;
    _levelPlayed = _playLevel;
    _ranked = _levelPlayed == _ladder.level || GamePreset.isWarmup;
    _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    _ticker.stop();
    _lastTick = Duration.zero;
    _carryMs = 0;
    _load(0);
    if (restoreTrail && hasAuthoredAttempt) _restoreTrail();
    if (_phase == _Phase.moving && !_reduced) _ticker.start();
    saveAuthoredAttempt();
  }

  /// Круг [index] того же уровня. Второй и третий стартуют сами: цели показаны —
  /// и поехали; пошаговый режим по-прежнему ждёт нажатия.
  void _load(int index) {
    _queued?.cancel();
    _queued = null;
    _submitted = false;
    _index = index;
    _circle = TrackerCircle.deal(_seed, _levelPlayed, index, layout: _layout);
    _world = _round!.initialWorld.copy();
    _lastTick = Duration.zero;
    _carryMs = 0;
    _phase = _Phase.preview;
    _selected.clear();
    if (index > 0 && !_reduced) _queued = gameTimeout(_previewFor, _begin);
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final world = _world;
    if (world == null || _phase == _Phase.setup || _phase == _Phase.result || (_submitted && _decided)) return null;
    // Ответ уже показан: возвращаться надо к следующему кругу, а не к тому же выбору.
    final answered = _phase == _Phase.reveal;
    final shown = answered
        ? TrackerCircle.deal(_seed, _levelPlayed, _index + 1, layout: _layout).round.initialWorld
        : world;
    return {
      'v': 2,
      'level': _levelPlayed,
      'layout': _layout.name,
      'circle': answered ? _index + 1 : _index,
      'sum': [_wins, _losses, _hits, _total, _extra],
      'phase': answered ? _Phase.preview.name : _phase.name,
      'selected': answered ? const <String>[] : List<String>.of(_selected),
      'gentle': _reduced,
      'timeMs': shown.timeMs,
      'carryMs': answered ? 0 : _carryMs,
      'close': shown.closeApproaches,
      'pairs': shown.closePairs,
      'objects': shown.objects.map((item) => item.toJson()).toList(),
    };
  }

  /// Снимок v1 — один круг прежнего уровня: с тремя кругами он не стыкуется, и шаг
  /// начинается заново (терялось бы три секунды игры).
  void _restoreTrail() {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 2 || saved?['level'] != _levelPlayed || saved?['layout'] != _layout.name) return;
    final index = saved?['circle'];
    final sum = saved?['sum'];
    if (index is! int || index < 0 || index >= trackerCircles ||
        sum is! List || sum.length != 5 || sum.any((n) => n is! int || n < 0)) {
      return;
    }
    final [wins, losses, hits, total, extra] = sum.cast<int>();
    if (wins + losses != index || wins >= trackerCirclesToWin ||
        losses > trackerCircles - trackerCirclesToWin || hits > total) {
      return;
    }
    final round = TrackerCircle.deal(_seed, _levelPlayed, index, layout: _layout).round;
    final phase = _Phase.values.asNameMap()[saved?['phase']];
    final time = saved?['timeMs'];
    final carry = saved?['carryMs'];
    final close = saved?['close'];
    final pairs = saved?['pairs'];
    final data = saved?['objects'];
    final gentle = saved?['gentle'];
    final selected = saved?['selected'];
    if (!const [_Phase.preview, _Phase.moving, _Phase.selection].contains(phase) ||
        time is! num || !time.isFinite || time < 0 || time > round.durationMs ||
        (phase == _Phase.preview && time != 0) ||
        ((phase == _Phase.selection) != (time == round.durationMs)) ||
        carry is! num || !carry.isFinite || carry < 0 || carry >= 16 ||
        close is! int || close < 0 ||
        pairs is! List || pairs.any((pair) => pair is! String) ||
        gentle is! bool ||
        data is! List || data.length != round.objectCount ||
        selected is! List || selected.length >= round.targetCount ||
        selected.toSet().length != selected.length ||
        (phase != _Phase.selection && selected.isNotEmpty)) {
      return;
    }
    final initial = round.initialWorld.objects;
    final ids = initial.map((item) => item.id).toSet();
    if (!ids.containsAll(selected)) return;
    final objects = <TrackerObjectState>[];
    for (final (i, item) in data.indexed) {
      if (item is! Map || item['id'] != initial[i].id) return;
      final coordinates = [item['x'], item['y'], item['vx'], item['vy']];
      if (coordinates.any((value) => value is! num || !value.isFinite)) return;
      final [x, y, vx, vy] = coordinates.cast<num>().map((v) => v.toDouble()).toList();
      objects.add(TrackerObjectState(id: initial[i].id, x: x, y: y, vx: vx, vy: vy));
    }
    final world = TrackerWorld(
      timeMs: time.toDouble(), objects: objects,
      closeApproaches: close, closePairs: pairs.cast<String>().toList(),
    );
    if (!validateTrackerWorld(round, world).insideField) return;
    _reduced = gentle;
    _load(index);
    _wins = wins;
    _losses = losses;
    _hits = hits;
    _total = total;
    _extra = extra;
    _world = world;
    _phase = phase!;
    _carryMs = carry.toDouble();
    _selected.addAll(selected.cast<String>());
  }

  void _chooseLayout(TrackerLayout layout) {
    if (_phase != _Phase.setup || layout == _layout) return;
    setState(() {
      _layout = layout;
      _ladder.activateForCurrentScreen();
    });
    unawaited(widget.state.set(_layoutKey, layout.name));
  }

  void _pick(int level) {
    _useLaunchLevel = false;
    _ladder.selectForSetup(level);
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _pick(level);
      LessonUsed.reset();
      if (play || GamePreset.isWarmup || GamePreset.isTransit) {
        _preview();
      } else {
        _attempt += 1;
        _queued?.cancel();
        _ticker.stop();
        _answerFeedback.clear();
        _phase = _Phase.setup;
        _circle = null;
        _world = null;
      }
    });
  }

  void _next() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelPlayed;
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    _restart(play: true, level: newlyUnlocked || !_ranked || owned ? null : _levelPlayed);
  }

  void _begin() {
    if (_phase != _Phase.preview || isGameHeld()) return;
    _queued?.cancel();
    setState(() => _phase = _Phase.moving);
    saveAuthoredAttempt();
    if (_reduced) return;   // в щадящем режиме мир двигают нажатием, а не кадрами
    _lastTick = Duration.zero;
    _ticker.start();
  }

  /// Обновляем отметку кадра и под паузой, чтобы её длительность не стала
  /// скачком движения после возврата.
  void _onTick(Duration elapsed) {
    final round = _round!;
    final delta = _lastTick == Duration.zero ? 16.0 : (elapsed - _lastTick).inMicroseconds / 1000.0;
    _lastTick = elapsed;
    if (isGameHeld()) return;
    final before = _world!;
    var step = delta;
    if (hasAuthoredAttempt) {
      _carryMs += delta;
      step = (_carryMs / 16).floorToDouble() * 16;
      _carryMs -= step;
      if (step == 0) return;
    }
    final next = _circle!.advance(before, step);
    setState(() => _world = next);
    if (next.timeMs >= round.durationMs) {
      _ticker.stop();
      setState(() => _phase = _Phase.selection);
    }
    if (_phase == _Phase.selection || next.timeMs ~/ 1000 != before.timeMs ~/ 1000) {
      saveAuthoredAttempt();
    }
  }

  void _step() {
    if (_phase != _Phase.moving || isGameHeld()) return;
    final round = _round!;
    final next = _circle!.advance(_world!, _reducedStepMs);
    setState(() => _world = next);
    if (next.timeMs >= round.durationMs) setState(() => _phase = _Phase.selection);
    saveAuthoredAttempt();
  }

  void _toggle(String id) {
    if (_phase != _Phase.selection || _submitted) return;
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else if (_selected.length < _round!.targetCount) {
        _selected.add(id);
      }
    });
    // Отмечено столько, сколько было целей, — это и есть ответ: отдельной кнопки нет
    // (Денис 02.01.2027). Передумать можно до последнего шарика.
    if (_selected.length == _round!.targetCount) {
      unawaited(_submit());
    } else {
      saveAuthoredAttempt();
    }
  }

  Future<void> _submit() async {
    if (_phase != _Phase.selection || _submitted || _selected.isEmpty) return;
    final attempt = _attempt;
    final metrics = scoreObjectTrackerCompletion(
      _circle!.answer,
      List<String>.of(_selected),
      durationMs: _world!.timeMs.round(),
      closeApproaches: _world!.closeApproaches,
    );
    final right = isPassed(metrics);
    final seen = Completer<void>();
    // Claim before awaiting storage: even a second tap before rebuild is inert.
    setState(() {
      _submitted = true;
      _phase = _Phase.reveal;
      right ? _wins += 1 : _losses += 1;
      _hits += metrics.hits;
      _total += metrics.hits + metrics.misses;
      _extra += metrics.falseSelections;
    });
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    // Ответ виден на самом поле, и только потом — следующий круг или итог.
    final next = _index + 1;
    _queued = gameTimeout(_revealFor, () {
      if (_decided) {
        seen.complete();
      } else if (mounted) {
        setState(() {
          _answerFeedback.clear();
          _load(next);
        });
        saveAuthoredAttempt();
      }
    });
    if (!_decided) {
      saveAuthoredAttempt();
      return;
    }
    clearAuthoredAttempt();
    final passed = _wins >= trackerCirclesToWin;
    var counted = false;
    if (passed) {
      counted = await _ladder.win(errors: _losses, advance: _ranked, details: {'layout': _layout.name});
    } else {
      await _ladder.fail(errors: _losses, advance: _ranked, details: {'layout': _layout.name});
    }
    await seen.future;
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _countedWin = counted;
      _phase = _Phase.result;
    });
  }

  String get _line {
    switch (_phase) {
      case _Phase.setup:
        return L.t('objectTrackerDesc');
      case _Phase.preview:
        return L.f('trkPreview', {'n': '${_round!.targetCount}'});
      case _Phase.moving:
        return L.t('trkMoving');
      case _Phase.selection:
        return L.t('trkSelect');
      case _Phase.reveal:
      case _Phase.result:
        return L.f('trkResultWin', {'hits': '$_hits', 'total': '$_total', 'extra': '$_extra'});
    }
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('objectTracker');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachTrackerGroup')),
      ];

  void _openLesson() => openDemoLesson(context, title: _title, trials: _demoTrials());

  Widget _setupField() {
    // The sample uses the same level geometry, but must not show the actual
    // marked balls that have to be remembered after Start.
    final circle = TrackerCircle.deal('tracker-setup-$_playLevel', _playLevel, 0, layout: _layout);
    return FittedBox(
      key: const Key('tracker-setup-field'),
      fit: BoxFit.scaleDown,
      child: SizedBox.square(
        dimension: 340,
        child: TrackerField(
          circle: circle,
          world: circle.round.initialWorld,
          stage: TrackerStage.preview,
          selected: const [],
          height: 340,
          setup: true,
        ),
      ),
    );
  }

  Widget _setup() => GameShell(
    title: _title,
    allowPause: false,
    startAction: GameStartAction(onTap: () => setState(_preview)),
    onLesson: _openLesson,
    field: (context, h) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        GameSetupLead.ranked(
          key: ValueKey('tracker-lead-${_layout.name}'),
          slug: 'object-tracker',
          icon: Icons.adjust,
          ladder: _ladder,
          preview: _setupField(),
          previewHeight: 224,
          onPick: (level) => setState(() => _pick(level)),
        ),
        if (_playLevel != _ladder.level)
          Text('${L.t('level')}: $_playLevel'),
        Align(
          child: SegmentedButton<TrackerLayout>(
            key: const Key('tracker-layout'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: TrackerLayout.grid,
                icon: const Icon(Icons.grid_on),
                label: Text(L.t('layoutGrid')),
              ),
              ButtonSegment(
                value: TrackerLayout.free,
                icon: const Icon(Icons.scatter_plot),
                label: Text(L.t('layoutScatter')),
              ),
            ],
            selected: {_layout},
            onSelectionChanged: (picked) => _chooseLayout(picked.single),
          ),
        ),
        const SizedBox(height: 12),
        Text(L.t('objectTrackerDesc'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(L.t('trkThreeRounds')),
        const SizedBox(height: 8),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            key: const Key('tracker-gentle-toggle'),
            contentPadding: EdgeInsets.zero,
            title: Text(L.t('trkGentle')),
            value: _reduced,
            onChanged: (value) => setState(() => _reduced = value),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.setup) return _setup();
    final round = _round!;
    final world = _world!;
    final inPlay = _phase != _Phase.result;
    return GameShell(
      title: _title,
      profilePlaySurface: true,
      // Полоса стоит весь круг, а не только пока шары едут: появляясь, она сдвигала поле.
      timeProgress: inPlay && !_reduced
          ? GameTimeProgress(
              elapsedMs: world.timeMs.round(),
              totalMs: round.durationMs.round(),
            )
          : null,
      onLesson: _openLesson,
      allowPause: inPlay || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      // Новая помеха объявляется до круга, в спокойный момент.
      levelRule: LevelRuleSpot(
        gameId: 'object_tracker',
        level: _levelPlayed,
        state: widget.state,
        calm: !inPlay || (_phase == _Phase.preview && _index == 0),
      ),
      hud: inPlay ? [
        HudItem(label: L.t('level'), value: '$_levelPlayed', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${_index + 1}/$trackerCircles', icon: Icons.repeat),
        HudItem(label: L.t('trkTargets'), value: '${round.targetCount}', icon: Icons.adjust),
        // Счётчик один на весь раунд: время показывает полоса, а смена подписи
        // меняла высоту строки и двигала поле.
        HudItem(
          label: L.t('puzzleHudMarked'),
          value: '${_selected.length}/${round.targetCount}',
          icon: Icons.check_circle_outline,
        ),
      ] : const [],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень, а снимок
      // поля с открытыми целями остаётся в подробностях — правду о круге человек видит, как раньше.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: _wins >= trackerCirclesToWin,
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                personal: _ranked,
                score: _line,
                details: TrackerField(
                  circle: _circle!,
                  world: world,
                  stage: TrackerStage.answer,
                  selected: _selected,
                  height: math.min(h * 0.3, 220),
                ),
                next: _next,
                settings: () => _restart(),
              ),
            )
          : TrackerField(
              circle: _circle!,
              world: world,
              stage: switch (_phase) {
                _Phase.preview => TrackerStage.preview,
                _Phase.moving => TrackerStage.moving,
                _Phase.selection => TrackerStage.selection,
                _ => TrackerStage.answer,
              },
              selected: _selected,
              height: h,
              onTap: _submitted ? null : _toggle,
            ),
        ),
      auxRow: inPlay ? AuxBar(children: [
        // Кнопка стоит весь круг и только гаснет: исчезая, она меняла высоту ряда и двигала поле.
          AuxAction(
            key: const Key('tracker-gentle-action'),
            icon: Icons.slow_motion_video,
            label: L.t('trkGentle'),
            active: _reduced,
            onPressed: _phase == _Phase.preview && _index == 0
                ? () {
                    setState(() => _reduced = !_reduced);
                    saveAuthoredAttempt();
                  }
                : null,
          ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'),
          onPressed: () => _restart(play: true)),
      ]) : null,
      toolbar: inPlay ? Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Две строки отведены всегда: длинная подпись переносилась и двигала поле.
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(20) * 2,
            child: Center(
              child: Text(
                _line,
                key: Key('tracker-line-${_phase.name}'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Место кнопки занято всегда: без него поле прыгало бы между показом,
          // движением и выбором.
          SizedBox(
            height: 48,
            child: switch (_phase) {
              _Phase.preview when _index == 0 || _reduced => FilledButton.icon(
                key: const Key('поехали'),
                onPressed: _begin,
                icon: const Icon(Icons.play_arrow),
                label: Text(L.t('onbSlideGoTitle')),
              ),
              _Phase.moving when _reduced => FilledButton.icon(
                key: const Key('шаг'),
                onPressed: _step,
                icon: const Icon(Icons.skip_next),
                label: Text(L.t('hud_step')),
              ),
              _ => null,
            },
          ),
        ]),
      ) : null,
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart(play: true)),
      ],
    );
  }
}

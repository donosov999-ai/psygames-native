import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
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

enum _Phase { setup, preview, moving, selection, result }

class _ObjectTrackerScreenState extends State<ObjectTrackerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, AuthoredAttempt<ObjectTrackerScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  static const double _minBall = 48;
  static const double _fieldMax = 640;
  static const double _fieldPad = 8;
  static const double _reducedStepMs = 250;

  late LevelLadder _ladder;
  late Ticker _ticker;
  late final VoidCallback _stopListeningToHold;
  Duration _lastTick = Duration.zero;

  ObjectTrackerRound? _round;
  TrackerWorld? _world;
  _Phase _phase = _Phase.setup;
  final List<String> _selected = [];
  ObjectTrackerMetrics? _result;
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
    // Потолка нет (правило Дениса 06.09): выше 41-го растёт скорость — см. model.dart.
    _ladder = LevelLadder(gameId: 'object_tracker', store: SharedLevelStore(widget.state), maxLevel: 999);
    _ticker = createTicker(_onTick);
    _stopListeningToHold = onGameHold((held) {
      if (!held) _lastTick = Duration.zero;
    });
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _ticker.dispose();
    _stopListeningToHold();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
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

  String get _seed => authoredTaskId ?? 'object-tracker-$_playLevel';

  void _preview({bool restoreTrail = false}) {
    _attempt += 1;
    _submitted = false;
    _countedWin = false;
    _levelPlayed = _playLevel;
    _ranked = _levelPlayed == _ladder.level || GamePreset.isWarmup;
    _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    _ticker.stop();
    _lastTick = Duration.zero;
    _carryMs = 0;
    final round = generateObjectTrackerRound(_seed, _playLevel);
    _round = round;
    _world = round.initialWorld.copy();
    _phase = _Phase.preview;
    _selected.clear();
    _result = null;
    if (restoreTrail && hasAuthoredAttempt) _restoreTrail(round);
    if (_phase == _Phase.moving && !_reduced) _ticker.start();
    saveAuthoredAttempt();
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final world = _world;
    if (world == null || _phase == _Phase.setup || _phase == _Phase.result || _submitted) return null;
    return {
      'v': 1,
      'level': _levelPlayed,
      'phase': _phase.name,
      'selected': List<String>.of(_selected),
      'gentle': _reduced,
      'timeMs': world.timeMs,
      'carryMs': _carryMs,
      'close': world.closeApproaches,
      'pairs': world.closePairs,
      'objects': world.objects.map((item) => item.toJson()).toList(),
    };
  }

  void _restoreTrail(ObjectTrackerRound round) {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 1 || saved?['level'] != round.level) return;
    final phase = _Phase.values.asNameMap()[saved?['phase']];
    final time = saved?['timeMs'];
    final carry = saved?['carryMs'];
    final close = saved?['close'];
    final pairs = saved?['pairs'];
    final data = saved?['objects'];
    final gentle = saved?['gentle'];
    final selected = saved?['selected'];
    if (phase == null || phase == _Phase.setup || phase == _Phase.result ||
        time is! num || !time.isFinite || time < 0 || time > round.durationMs ||
        (phase == _Phase.preview && time != 0) ||
        ((phase == _Phase.selection) != (time == round.durationMs)) ||
        carry is! num || !carry.isFinite || carry < 0 || carry >= 16 ||
        close is! int || close < 0 ||
        pairs is! List || pairs.any((pair) => pair is! String) ||
        gentle is! bool ||
        data is! List || data.length != round.objectCount ||
        selected is! List || selected.length > round.targetCount ||
        selected.toSet().length != selected.length ||
        (phase != _Phase.selection && selected.isNotEmpty)) {
      return;
    }
    final initial = round.initialWorld.objects;
    final ids = initial.map((item) => item.id).toSet();
    if (!ids.containsAll(selected)) return;
    final objects = <TrackerObjectState>[];
    for (final (index, item) in data.indexed) {
      if (item is! Map || item['id'] != initial[index].id) return;
      final coordinates = [item['x'], item['y'], item['vx'], item['vy']];
      if (coordinates.any((value) => value is! num || !value.isFinite)) return;
      final [x, y, vx, vy] = coordinates.cast<num>().map((v) => v.toDouble()).toList();
      objects.add(TrackerObjectState(id: initial[index].id, x: x, y: y, vx: vx, vy: vy));
    }
    final world = TrackerWorld(
      timeMs: time.toDouble(), objects: objects,
      closeApproaches: close, closePairs: pairs.cast<String>().toList(),
    );
    if (!validateTrackerWorld(round, world).insideField) return;
    _world = world;
    _phase = phase;
    _reduced = gentle;
    _carryMs = carry.toDouble();
    _selected.addAll(selected.cast<String>());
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
        _ticker.stop();
        _answerFeedback.clear();
        _phase = _Phase.setup;
        _round = null;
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
    final next = advanceTrackerWorld(round, before, step);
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
    final next = advanceTrackerWorld(round, _world!, _reducedStepMs);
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
    saveAuthoredAttempt();
  }

  Future<void> _submit() async {
    if (_phase != _Phase.selection || _submitted || _selected.isEmpty) return;
    // Claim before awaiting storage: even a second tap before rebuild is inert.
    setState(() => _submitted = true);
    clearAuthoredAttempt();
    final attempt = _attempt;
    final round = _round!;
    final metrics = scoreObjectTrackerCompletion(
      round,
      List<String>.of(_selected),
      durationMs: _world!.timeMs.round(),
      closeApproaches: _world!.closeApproaches,
    );
    final right = isPassed(metrics);
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    var counted = false;
    if (right) {
      counted = await _ladder.win(advance: _ranked);
    } else {
      await _ladder.fail(advance: _ranked);
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _result = metrics;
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
      case _Phase.result:
        final m = _result!;
        return L.f('trkResultWin', {'hits': '${m.hits}', 'total': '${m.hits + m.misses}', 'extra': '${m.falseSelections}'});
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
    final round = generateObjectTrackerRound('tracker-setup-$_playLevel', _playLevel);
    return FittedBox(
      key: const Key('tracker-setup-field'),
      fit: BoxFit.scaleDown,
      child: SizedBox.square(
        dimension: 340,
        child: _Field(
          round: round,
          world: round.initialWorld,
          phase: _Phase.preview,
          selected: const [],
          height: 340,
          minBall: _minBall,
          fieldMax: _fieldMax,
          pad: _fieldPad,
          onTap: null,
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
          slug: 'object-tracker',
          icon: Icons.adjust,
          ladder: _ladder,
          preview: _setupField(),
          previewHeight: 224,
          onPick: (level) => setState(() => _pick(level)),
        ),
        if (_playLevel != _ladder.level)
          Text('${L.t('level')}: $_playLevel'),
        Text(L.t('objectTrackerDesc'), style: Theme.of(context).textTheme.titleSmall),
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
    final left = round.durationMs - world.timeMs;
    final inPlay = _phase != _Phase.result;
    return GameShell(
      title: _title,
      timeProgress: _phase == _Phase.moving && !_reduced
          ? GameTimeProgress(
              elapsedMs: world.timeMs.round(),
              totalMs: round.durationMs.round(),
            )
          : null,
      onLesson: _openLesson,
      allowPause: inPlay || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      hud: inPlay ? [
        HudItem(label: L.t('level'), value: '$_levelPlayed', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('trkTargets'), value: '${round.targetCount}', icon: Icons.adjust),
        HudItem(
          label: _phase == _Phase.moving ? L.t('timeLeftLabel') : L.t('puzzleHudMarked'),
          value: _phase == _Phase.moving
              ? '${(left / 1000).ceil()} ${L.t('secShort')}'
              : '${_selected.length}/${round.targetCount}',
          icon: _phase == _Phase.moving ? Icons.timer_outlined : Icons.check_circle_outline,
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
                passed: isPassed(_result!),
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                personal: _ranked,
                score: _line,
                details: _Field(
                  round: round,
                  world: world,
                  phase: _phase,
                  selected: _selected,
                  height: math.min(h * 0.3, 220),
                  minBall: _minBall,
                  fieldMax: _fieldMax,
                  pad: _fieldPad,
                  onTap: null,
                ),
                next: _next,
                settings: () => _restart(),
              ),
            )
          : _Field(
              round: round,
              world: world,
              phase: _phase,
              selected: _selected,
              height: h,
              minBall: _minBall,
              fieldMax: _fieldMax,
              pad: _fieldPad,
              onTap: _submitted ? null : _toggle,
            ),
        ),
      auxRow: inPlay ? AuxBar(children: [
        if (_phase == _Phase.preview)
          AuxAction(
            key: const Key('tracker-gentle-action'),
            icon: Icons.slow_motion_video,
            label: L.t('trkGentle'),
            active: _reduced,
            onPressed: () {
              setState(() => _reduced = !_reduced);
              saveAuthoredAttempt();
            },
          ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'),
          onPressed: () => _restart(play: true)),
      ]) : null,
      toolbar: inPlay ? Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_line, key: const Key('строка'), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          if (_phase == _Phase.preview)
            FilledButton.icon(
              key: const Key('поехали'),
              onPressed: _begin,
              icon: const Icon(Icons.play_arrow),
              label: Text(L.t('onbSlideGoTitle')),
            ),
          if (_phase == _Phase.moving && _reduced)
            FilledButton.icon(
              key: const Key('шаг'),
              onPressed: _step,
              icon: const Icon(Icons.skip_next),
              label: Text(L.t('hud_step')),
            ),
          if (_phase == _Phase.selection)
            FilledButton.icon(
              key: const Key('готово'),
              onPressed: _submitted || _selected.isEmpty ? null : _submit,
              icon: const Icon(Icons.check),
              label: Text(L.t('storyDone')),
            ),
        ]),
      ) : null,
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart(play: true)),
      ],
    );
  }
}

/// Квадратное поле: сторона берётся у МЕНЬШЕЙ из величин — ширины и высоты,
/// которую отдал каркас. Шарик не мельче 48 точек, иначе в него не попасть пальцем.
class _Field extends StatelessWidget {
  const _Field({
    required this.round,
    required this.world,
    required this.phase,
    required this.selected,
    required this.height,
    required this.minBall,
    required this.fieldMax,
    required this.pad,
    required this.onTap,
    this.setup = false,
  });

  final ObjectTrackerRound round;
  final TrackerWorld world;
  final _Phase phase;
  final List<String> selected;
  final double height, minBall, fieldMax, pad;
  final void Function(String)? onTap;
  final bool setup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      final side = math.min(fieldMax, math.max(0.0, math.min(c.maxWidth, height) - pad * 2));
      final diameter = math.max(minBall, side * round.objectRadius * 2);
      final targets = round.targetIds.toSet();

      return Center(
        child: SizedBox(
          key: Key(setup ? 'setup-поле' : 'поле'),
          width: side,
          height: side,
          child: Stack(children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            for (var i = 0; i < world.objects.length; i += 1)
              _Ball(
                key: Key('${setup ? 'setup-' : ''}шарик$i'),
                index: i,
                object: world.objects[i],
                side: side,
                diameter: diameter,
                marked: phase == _Phase.preview && targets.contains(world.objects[i].id),
                chosen: selected.contains(world.objects[i].id),
                revealed: phase == _Phase.result && targets.contains(world.objects[i].id),
                enabled: phase == _Phase.selection && onTap != null,
                onTap: () => onTap?.call(world.objects[i].id),
              ),
          ]),
        ),
      );
    });
  }
}

class _Ball extends StatelessWidget {
  const _Ball({
    super.key,
    required this.index,
    required this.object,
    required this.side,
    required this.diameter,
    required this.marked,
    required this.chosen,
    required this.revealed,
    required this.enabled,
    required this.onTap,
  });

  final int index;
  final TrackerObjectState object;
  final double side, diameter;
  final bool marked, chosen, revealed, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Место шарика прижато к полю ТЕМ ЖЕ зажимом, что в вебе: центр не даёт
    // шарику вылезти краем за поле, когда диаметр поднят до минимальных 48.
    final leftPx = math.min(side - diameter, math.max(0.0, object.x * side - diameter / 2));
    final topPx = math.min(side - diameter, math.max(0.0, object.y * side - diameter / 2));
    final outlined = marked || chosen || revealed;
    return Positioned(
      left: leftPx,
      top: topPx,
      child: Semantics(
        button: enabled,
        label: [
          L.f('trkBallA11y', {'n': '${index + 1}'}),
          if (marked) L.t('trkA11yTarget'),
          if (chosen) L.t('trkA11yChosen'),
          if (revealed) L.t('trkA11yWasTarget'),
        ].join(', '),
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: chosen ? 0.9 : 0.55),
              shape: BoxShape.circle,
              border: Border.all(
                color: outlined ? _auroraOr(context, GameColors.of(context).highlight, scheme.tertiary) : Colors.transparent,
                width: outlined ? 5 : 0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;

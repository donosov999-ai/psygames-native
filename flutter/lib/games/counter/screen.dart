import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/puzzle_cover_art.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart' show showPersonalGameHome;
import '../counting_common/mode_setup.dart';
import '../../shell/suite_switch.dart' show SuiteModeAction;
import '../sum_mixed/route.dart' show sumMixedMode;
import '../sum_mixed/target_display.dart';
import '../../shell/swipe_select.dart';
import '../counting_common/generator_shadow.dart';
import 'model.dart';
import 'growth_grid_screen.dart';
import 'number_groups.dart';
import 'number_groups_screen.dart';
import 'number_star_screen.dart';
import 'shooting_gallery_screen.dart';

/// «Собери сумму» на общем каркасе: сетка чисел, сверху цель.
///
/// 🔴 ЗАЧЁТ ИДЁТ ПО СУММЕ, А НЕ ПО ЗАДУМАННЫМ КЛЕТКАМ. Цель строится сложением
/// двух (или трёх) клеток, но принимается ЛЮБОЙ набор с нужной суммой — иначе
/// игрок, нашедший другую верную пару, получил бы «неверно» за правильный ответ.
///
/// 🔴 ПЕРЕБОР — ОШИБКА С ЗАДЕРЖКОЙ СБРОСА (300 мс), а не мгновенная очистка:
/// в вебе на этом обожглись — нажатие, попавшее в окно сброса, терялось.
class CounterScreen extends StatefulWidget {
  const CounterScreen({super.key, required this.state, this.rnd, this.trailRounds});

  final SharedState state;
  final int? trailRounds;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<CounterScreen> createState() => _CounterScreenState();
}

enum _Phase { playing, success, timeout, result }

class _CounterScreenState extends State<CounterScreen>
    with WidgetsBindingObserver, AuthoredAttempt<CounterScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  /// Задержки веб-версии: успех показывается дольше промаха.
  static const _successDelay = Duration(milliseconds: 800);
  static const _timeoutDelay = Duration(milliseconds: 700);
  static const _resetDelay = Duration(milliseconds: 300);
  static const _tickMs = 100;

  late LevelLadder _ladder;
  late Rng _rng;
  late CounterCfg _cfg;

  List<int> _numbers = const [];
  final Set<int> _picked = {};
  int _target = 0;
  int _round = 1;
  int _hits = 0;
  int _errors = 0;
  int _timeouts = 0;
  bool _won = false;

  /// Сыгранный уровень — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  bool _home = false;
  int get _roundCount => GamePreset.isTransit
      ? widget.trailRounds ?? _cfg.rounds
      : _cfg.rounds;
  bool _countedWin = false;
  _Phase _phase = _Phase.playing;
  int _leftMs = 0;
  GameTimer? _tick;
  GameTimer? _next;
  GameTimer? _clear;
  bool _ending = false;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow =
      LadderShadow(widget.state, gameId: 'counter', stepKeys: counterStepKeys);

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(
      gameId: 'counter',
      store: SharedLevelStore(widget.state),
      maxLevel: 999,
    );
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _tick?.cancel();
    _next?.cancel();
    _clear?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _home = showPersonalGameHome(true);
      if (!_home) _reset(restore: true);
      _ready = true;
    });
  }

  void _reset({bool restore = false}) {
    _home = false;
    _countedWin = false;
    // Новая партия — снова зачётная. Отметку «разбор смотрели» ставит плеер, а
    // снимать её обязана новая раздача (договор shell/lesson.dart): без этого
    // один открытый разбор навсегда выключал бы рост уровня — отметка общая.
    LessonUsed.reset();
    _tick?.cancel();
    _next?.cancel();
    _clear?.cancel();
    _answerFeedback.clear();
    _levelPlayed = _ladder.level;
    _cfg = counterLevelParams(_ladder.level);
    _shadow.deal(_ladder.level);
    _round = 1;
    _hits = 0;
    _errors = 0;
    _timeouts = 0;
    _ending = false;
    _won = false;
    _phase = _Phase.playing;
    _beginRound();
    if (restore) _restoreAttempt();
  }

  void _beginRound() {
    _tick?.cancel();
    _clear?.cancel();
    _picked.clear();
    final deal = makeCounterRound(
      _cfg.gridSize,
      _cfg.cellMax,
      _cfg.tripleShare,
      _rng,
    );
    _numbers = deal.numbers;
    _target = deal.target;
    _leftMs = _cfg.roundLimitMs;
    _armTick();
  }

  void _armTick([int? untilTick]) {
    if (untilTick != null && untilTick < _tickMs) {
      _tick = gameTimeout(Duration(milliseconds: untilTick), () {
        _tickOnce();
        if (mounted && _phase == _Phase.playing) _armTick();
      });
      return;
    }
    // Окно раунда: не собрал сумму до нуля — раунд провален, как в вебе.
    _tick = gameInterval(const Duration(milliseconds: _tickMs), _tickOnce);
  }

  void _tickOnce() {
    if (!mounted) return;
    setState(() => _leftMs = math.max(0, _leftMs - _tickMs));
    if (_leftMs <= 0) _onTimeout();
  }

  @override
  Map<String, Object?>? authoredSnapshot() => !_ready || _home || _ending ||
      _phase == _Phase.result ? null : {
    'round': _round, 'hits': _hits, 'errors': _errors, 'timeouts': _timeouts,
    'phase': _phase.name, 'picked': _picked.toList(),
    'left': _leftMs, 'tick': ?_tick?.remainingMs, 'next': ?_next?.remainingMs,
    'clear': ?_clear?.remainingMs,
  };

  void _restoreAttempt() {
    final saved = savedAuthoredAttempt;
    if (saved == null) return;
    final round = saved['round'];
    final hits = saved['hits'];
    final errors = saved['errors'];
    final timeouts = saved['timeouts'];
    final phase = _Phase.values.asNameMap()[saved['phase']];
    final left = saved['left'];
    final picked = saved['picked'];
    if (round is! int || round < 1 || round > _roundCount ||
        hits is! int || hits < 0 || hits > round ||
        errors is! int || errors < 0 || timeouts is! int || timeouts < 0 ||
        phase == null || phase == _Phase.result ||
        left is! int || left < 0 || left > _cfg.roundLimitMs ||
        picked is! List || picked.any((i) => i is! int || i < 0 || i >= _numbers.length)) {
      return;
    }
    for (var i = 1; i < round; i++) {
      _beginRound();
    }
    _tick?.cancel();
    _round = round;
    _hits = hits;
    _errors = errors;
    _timeouts = timeouts;
    _leftMs = left;
    _phase = phase;
    _picked.addAll(picked.cast<int>());
    if (_phase == _Phase.playing) {
      _armTick(saved['tick'] is int ? (saved['tick'] as int).clamp(0, _tickMs) : null);
      if (saved['clear'] case final int ms) _armClear(ms.clamp(0, _resetDelay.inMilliseconds));
    } else {
      final delay = _phase == _Phase.success ? _successDelay : _timeoutDelay;
      final ms = saved['next'];
      _next = gameTimeout(ms is int ? Duration(milliseconds: ms.clamp(0, delay.inMilliseconds)) : delay, _advance);
    }
  }

  int get _sum => _picked.fold(0, (s, i) => s + _numbers[i]);

  void _tap(int index) {
    if (_phase != _Phase.playing) return;
    setState(() {
      if (!_picked.remove(index)) _picked.add(index);
    });
    if (_sum == _target) {
      _hit();
    } else if (_sum > _target) {
      _overshoot();
    }
    saveAuthoredAttempt();
  }

  /// Протяжка по плиткам (общий жест каркаса, `shell/swipe_select.dart`): берёт плитку, не
  /// переключая её; возврат на предыдущую снимает последнюю. Правила суммы те же, что у тапа.
  void _swipePick(int index) {
    // 🔴 Пока выбор гаснет после перебора (300 мс), протяжка новых плиток не берёт: палец идёт дальше
    // и каждая следующая плитка заново «перебирала» бы сумму — «ошибки 0 → 3» за одно движение
    // (замер координатора на эмуляторе 13.11). Тап в это окно по-прежнему работает (правило веба).
    if (_clear?.isActive ?? false) return;
    if (_phase == _Phase.playing && !_picked.contains(index)) _tap(index);
  }

  void _swipeUnpick(int index) {
    if (_phase == _Phase.playing && _picked.contains(index)) _tap(index);
  }

  void _hit() {
    unawaited(_answerFeedback.show('board', 'board'));
    _tick?.cancel();
    setState(() {
      _hits += 1;
      _phase = _Phase.success;
    });
    _next?.cancel();
    _next = gameTimeout(_successDelay, _advance);
  }

  /// Перебор: ошибка сразу, а выбор гаснет через 300 мс — нажатие, попавшее в
  /// это окно, обязано сработать (правило веб-версии).
  void _overshoot() {
    unawaited(_answerFeedback.show('board', null, right: false));
    setState(() => _errors += 1);
    _clear?.cancel();
    _armClear(_resetDelay.inMilliseconds);
  }

  void _armClear(int ms) {
    _clear = gameTimeout(Duration(milliseconds: ms), () {
      if (!mounted) return;
      setState(_picked.clear);
      saveAuthoredAttempt();
    });
  }

  void _onTimeout() {
    unawaited(_answerFeedback.show('board', null, right: false));
    _tick?.cancel();
    setState(() {
      _timeouts += 1;
      _errors += 1;
      _phase = _Phase.timeout;
    });
    _next?.cancel();
    _next = gameTimeout(_timeoutDelay, _advance);
    saveAuthoredAttempt();
  }

  Future<void> _advance() async {
    if (!mounted) return;
    if (_round >= _roundCount) {
      _ending = true;
      final passed = _hits / _roundCount >= counterPassAccuracy;
      _shadow.outcome(passed: passed, errors: _errors);
      // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «сложи подсвеченные».
      bool? boss;
      var counted = false;
      if (passed) {
        final win = await BossRound.countedWinThenBoss(context, _ladder,
            type: BossType.counting, color: const Color(0xFFFA709A));
        counted = win.counted;
        boss = win.boss;
      } else {
        await _ladder.fail();
      }
      if (!mounted) return;
      clearAuthoredAttempt();
      setState(() {
        _won = passed;
        _countedWin = counted;
        _boss = boss;
        _phase = _Phase.result;
      });
      return;
    }
    setState(() {
      _round += 1;
      _phase = _Phase.playing;
      _beginRound();
    });
    saveAuthoredAttempt();
  }

  /// РАЗБОР — НА НАСТОЯЩЕЙ РАЗДАЧЕ, А НЕ НА ПРИДУМАННЫХ ЧИСЛАХ.
  ///
  /// Пример берётся у того же генератора, что раздаёт партию, и пара под цель
  /// ищется перебором — как её ищет человек. Иначе разбор учил бы не той игре:
  /// в ней цель всегда собирается из клеток ЭТОЙ сетки.
  List<DemoTrial> _demoTrials() {
    final trials = <DemoTrial>[];
    for (final step in [
      (level: 1, rule: L.t('counterHint')),
      (level: 26, rule: L.t('desc_counter_rules')),
    ]) {
      final cfg = counterLevelParams(step.level);
      final deal = makeCounterRound(cfg.gridSize, cfg.cellMax, cfg.tripleShare, createRng('lesson-${step.level}'));
      final pick = _findPick(deal.numbers, deal.target);
      trials.add(DemoTrial(
        text: '${deal.target}',
        sub: pick.map((i) => '${deal.numbers[i]}').join(' + '),
        answer: pick.map((i) => '${deal.numbers[i]}').join(' · '),
        rule: step.rule,
      ));
    }
    return trials;
  }

  /// Клетки под цель — перебором по двум и трём, как ищет человек.
  List<int> _findPick(List<int> nums, int goal) {
    for (var i = 0; i < nums.length; i += 1) {
      for (var j = i + 1; j < nums.length; j += 1) {
        if (nums[i] + nums[j] == goal) return [i, j];
        for (var k = j + 1; k < nums.length; k += 1) {
          if (nums[i] + nums[j] + nums[k] == goal) return [i, j, k];
        }
      }
    }
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_home) {
      final cfg = counterLevelParams(_ladder.level);
      return CountingModeSetup(
        title: L.t('suiteSum'),
        mode: L.t('suiteModeSpeed'),
        slug: 'counter',
        icon: Icons.grid_on,
        ladder: _ladder,
        preview: previewCounterField(cfg, _ladder.level),
        rules: L.t('counterHint'),
        summary: '${cfg.gridSize}×${cfg.gridSize} · ${L.t('hud_trials')}: ${cfg.rounds} · ${countingRoundTime(cfg.roundLimitMs)}',
        settings: [
          OutlinedButton(
            onPressed: () => NumberStarScreen.open(context),
            child: PuzzleCoverLabel('037', NumberStarScreen.title),
          ),
          OutlinedButton(
            onPressed: () => ShootingGalleryScreen.open(context),
            child: PuzzleCoverLabel('091', ShootingGalleryScreen.title),
          ),
          OutlinedButton(
            onPressed: () => GrowthGridScreen.open(context),
            child: PuzzleCoverLabel('125', GrowthGridScreen.title),
          ),
          for (final layout in GroupLayout.values)
            OutlinedButton(
              onPressed: () => NumberGroupsScreen.open(context, layout),
              child: PuzzleCoverLabel(
                layout == GroupLayout.hexagons ? '064' : '082',
                NumberGroupsScreen.title(layout),
              ),
            ),
        ],
        onPick: (level) => setState(() => _ladder.selectForSetup(level)),
        onStart: () => setState(_reset),
        onLesson: () => openDemoLesson(context, title: L.t('suiteSum'), trials: _demoTrials()),
      );
    }
    return GameShell(
      title: L.t('suiteSum'),
      timeProgress: _phase == _Phase.result
          ? null
          : GameTimeProgress.fromRemaining(
              remainingMs: _leftMs,
              totalMs: _cfg.roundLimitMs,
            ),
      onLesson: () => openDemoLesson(context, title: L.t('suiteSum'), trials: _demoTrials()),
      hud: [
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
        HudItem(
          label: L.t('round'),
          value: '$_round/$_roundCount',
          icon: Icons.repeat,
        ),
        HudItem(
          label: L.t('timeLeftLabel'),
          value: '${(_leftMs / 1000).ceil()}${L.t('secShort')}',
          icon: Icons.timer_outlined,
        ),
        HudItem(
          label: L.t('hud_correct'),
          value: '$_hits',
          icon: Icons.check_circle_outline,
        ),
        HudItem(
          label: L.t('errors'),
          value: '$_errors',
          icon: Icons.error_outline,
        ),
      ],
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(height: h, child: _result())
          : AnswerMark(
              feedback: _answerFeedback,
              value: 'board',
              child: CounterField(
                numbers: _numbers,
                picked: _picked,
                gridSize: _cfg.gridSize,
                target: _target,
                sum: _sum,
                feedback: _phase == _Phase.success
                    ? CounterFeedback.success
                    : _phase == _Phase.timeout
                        ? CounterFeedback.timeout
                        : CounterFeedback.none,
                height: h,
                onTap: _tap,
                onSwipePick: _swipePick,
                onSwipeUnpick: _swipeUnpick,
              ),
            ),
      auxRow: AuxBar(
        children: [
          // Набор «Собери сумму»: режим — листом (экрана настройки у партии нет).
          SuiteModeAction(route: '/games/counter', state: widget.state, extra: sumMixedMode),
          AuxAction(
            icon: Icons.backspace_outlined,
            label: L.t('a11yErase'),
            onPressed: _phase == _Phase.playing && _picked.isNotEmpty
                ? () => setState(_picked.clear)
                : null,
          ),
          AuxAction(
            // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: () => setState(_reset),
          ),
        ],
      ),
      toolbar: _phase == _Phase.result ? null : _toolbar(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_reset),
        ),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход — сразу новая партия (после победы
  /// лестница уже на следующем уровне). Просрочки показываются отдельно от переборов: это разные промахи —
  /// «не успел искать» и «сложил лишнего», и лечатся они по-разному.
  Widget _result() => LevelResult.rankedRound(
        passed: _won,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        score: '$_hits/$_roundCount · ${L.t('errors')} $_errors · ${L.t('hud_missed')} $_timeouts',
        details: BossOutcomeLine(_boss),
        next: () => setState(() {
          if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
            _ladder.selectForSetup(_levelPlayed);
          }
          _reset();
        }),
        settings: () => setState(() => _home = true),
      );

  Widget _toolbar(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        L.t('counterHint'),
        key: const Key('hint'),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: text.bodySmall,
      ),
    );
  }
}

/// Отклик на ход, который рисует поле: ничего / верно / время вышло.
enum CounterFeedback { none, success, timeout }

/// An illustrative deal for the selected level, not the live attempt's RNG.
Widget previewCounterField(CounterCfg cfg, int level, {String mode = 'counter'}) {
  final side = cfg.gridSize;
  final deal = makeCounterRound(
    side, cfg.cellMax, cfg.tripleShare, createRng('setup:$mode:$level'),
  );
  return CounterField(
    key: ValueKey('$mode-preview-$level'),
    numbers: deal.numbers,
    picked: const {},
    gridSize: side,
    target: deal.target,
    sum: 0,
    feedback: CounterFeedback.none,
    height: 146,
    compactPreview: true,
    onTap: (_) {},
    onSwipePick: (_) {},
    onSwipeUnpick: (_) {},
  );
}

/// Поле: цель, набранная сумма и сетка. Размер клетки считает `counterCellSize`
/// от высоты, которую отдал каркас, — та же формула, что в вебе. Публичное: то же поле рисует
/// режим «Вперемешку» набора «Собери сумму» (`games/sum_mixed`) — второй копии вёрстки нет.
class CounterField extends StatelessWidget {
  const CounterField({
    super.key,
    required this.numbers,
    required this.picked,
    required this.gridSize,
    required this.target,
    required this.sum,
    required this.feedback,
    required this.height,
    required this.onTap,
    required this.onSwipePick,
    required this.onSwipeUnpick,
    this.compactPreview = false,
  });

  final List<int> numbers;
  final Set<int> picked;
  final int gridSize;
  final int target;
  final int sum;
  final CounterFeedback feedback;
  final double height;
  final void Function(int) onTap;
  final void Function(int) onSwipePick;
  final void Function(int) onSwipeUnpick;
  final bool compactPreview;

  Widget _preview(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: SumTargetDisplay(
            value: target,
            status: '',
            targetKey: const Key('target'),
            statusKey: const Key('sum'),
            maxHeight: 103,
          ),
        ),
        Expanded(
          flex: 3,
          child: LayoutBuilder(builder: (_, bounds) {
            final gap = gridSize <= 5 ? 4.0 : 2.0;
            final span = math.min(bounds.maxWidth, bounds.maxHeight);
            final cell = ((span - gap * (gridSize - 1)) / gridSize).clamp(1.0, 38.0);
            return Center(
              child: SizedBox(
                width: cell * gridSize + gap * (gridSize - 1),
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < numbers.length; i++)
                      _Cell(
                        key: Key('cell$i'),
                        value: numbers[i],
                        size: cell,
                        selected: false,
                        onTap: null,
                        compact: true,
                      ),
                  ],
                ),
              ),
            );
          }),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (compactPreview) return _preview(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        // 🔴 ШАПКА ПОЛЯ СЧИТАЕТСЯ ИЗ МЕСТА, А НЕ УГАДЫВАЕТСЯ. Цель и набранная
        // сумма стоят НАД сеткой, поэтому их высота вычитается из того, что
        // досталось сетке: иначе нижний ряд уезжает под ряд значков (тот самый
        // дефект, из-за которого в вебе 16.09.2026 три клетки стали ненажимаемыми).
        // ⚠️ У СТРОКИ ОТКЛИКА («ВЕРНО!» / «Время вышло») ТОЖЕ ДОЛЖЕН БЫТЬ БЮДЖЕТ.
        // Без него строка появлялась поверх сверстанного и роняла колонку на 4 px
        // ровно в момент ответа — то есть каждый второй кадр партии. Место под неё
        // держится всегда, поэтому сетка не дёргается, когда отклик приходит.
        const footH = 22.0;
        final minBoard = gridSize * 28.0 + (gridSize - 1) * 8;
        final headH = (height - minBoard - footH - 8).clamp(
          76.0, SumTargetDisplay.height,
        );
        final place = math.max(60.0, height - headH - footH);
        final cell = counterCellSize(
          gridSize: gridSize,
          width: c.maxWidth,
          height: height,
          placeW: c.maxWidth,
          placeH: place,
        );
        final board = cell * gridSize + (gridSize - 1) * 8;
        return Column(
          children: [
            SumTargetDisplay(
              value: target,
              status: '${L.t('label_your_sum')} $sum',
              targetKey: const Key('target'),
              statusKey: const Key('sum'),
              maxHeight: headH,
            ),
            Expanded(
              // ⚠️ У КЛЕТКИ ЕСТЬ ПОЛ 28 px (порог нажатия), и на тесном экране сетка
              // 9×9 в поле физически не помещается. Тогда поле ПРОКРУЧИВАЕТСЯ: лучше
              // домотать, чем иметь клетки, по которым нельзя попасть. Когда доска
              // влезает, прокрутки нет — список короче окна.
              child: SingleChildScrollView(
                child: Center(
                  child: SizedBox(
                    width: board,
                    child: SwipeSelect(
                      isSelected: picked.contains,
                      onSelect: onSwipePick,
                      onUnselect: onSwipeUnpick,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < numbers.length; i += 1)
                            SwipeTarget(
                              index: i,
                              child: _Cell(
                                key: Key('cell$i'),
                                value: numbers[i],
                                size: cell,
                                selected: picked.contains(i),
                                onTap: () => onTap(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: footH,
              child: feedback != CounterFeedback.none
                  ? Center(
                      child: Text(
                        feedback == CounterFeedback.success
                            ? L.t('label_correct_excl')
                            : L.t('timeIsUp'),
                        key: const Key('feedback'),
                        style: text.titleSmall?.copyWith(
                          color: feedback == CounterFeedback.success
                              ? scheme.primary
                              : scheme.error,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.value,
    required this.size,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final int value;
  final double size;
  final bool selected;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        // Плитка сохраняет размер нажатия; цифра не перерастает цель даже
        // на большом поле с малым количеством клеток.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 4),
            child: Text(
              '$value',
              style: TextStyle(
                fontSize: SumTargetDisplay.tileFontSize(size),
                fontWeight: FontWeight.w700,
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

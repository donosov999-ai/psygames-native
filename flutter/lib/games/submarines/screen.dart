import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/seeded_random.dart';
import '../sorting_hub/procedural_course.dart';
import 'model.dart';
import 'duel_model.dart';

part 'sea_board.dart';
part 'duel_screen.dart';

/// «Морской бой» — развилка «Поиск глазами», движок MindLab `submarinos/sea.py`.
///
/// Нажатие по клетке — выстрел. Полный силуэт открывается только после потопления.
/// Под полем флот: какие корабли ещё живы. Ступень взята, если флот потоплен за
/// бюджет выстрелов; бюджет кончился — флот показывается, ступень не взята.
class SubmarinesScreen extends StatefulWidget {
  const SubmarinesScreen({super.key, required this.state, this.seed});

  final SharedState state;

  /// Зерно раздачи для проб; без него — случайная.
  final int? seed;

  @override
  State<SubmarinesScreen> createState() => _SubmarinesScreenState();
}

class _SubmarinesScreenState extends State<SubmarinesScreen>
    with WidgetsBindingObserver, AuthoredAttempt<SubmarinesScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder;
  late final math.Random _rnd;
  SubBoard? _board;
  int _levelNo = 1;
  bool _over = false;
  bool _won = false;
  bool _countedWin = false;

  /// Исход записан лестницей — можно показать итог: до того он не знает, взят ли уровень.
  bool _settled = false;
  // Часы партии (lib/shell/game_clock.dart): стоят под паузой, разбором и в фоне.
  int _startedMs = gameNow();

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rnd = math.Random(widget.seed);
    _ladder = LevelLadder(
      gameId: 'submarines',
      store: SharedLevelStore(widget.state),
    );
    _boot();
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() => _newLevel(restoreTrail: true));
  }

  void _newLevel({bool restoreTrail = false}) {
    // Новая партия — снова зачётная: отметку разбора снимает новая раздача.
    LessonUsed.reset();
    _levelNo = _ladder.level;
    final task = authoredTaskId;
    _board = SubBoard.deal(
      _levelNo,
      task == null ? _rnd : TrailSeededRandom(task),
    );
    _over = false;
    _won = false;
    _countedWin = false;
    _settled = false;
    _startedMs = gameNow();
    if (restoreTrail && task != null) _restoreTrail();
    saveAuthoredAttempt();
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final board = _board;
    if (board == null || _over) return null;
    return {
      'v': 1,
      'level': _levelNo,
      'elapsedMs': gameNow() - _startedMs,
      'shots': [
        for (final (row, col) in board.sea.shots.keys) row * board.level.size + col,
      ],
    };
  }

  void _restoreTrail() {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 1 || saved?['level'] != _levelNo) return;
    final elapsed = saved?['elapsedMs'];
    final shots = saved?['shots'];
    final board = _board!;
    final size = board.level.size;
    if (elapsed is! int || elapsed < 0 ||
        shots is! List || shots.length >= board.budget ||
        shots.any((n) => n is! int || n < 0 || n >= size * size) ||
        shots.toSet().length != shots.length) {
      return;
    }
    final hitCells = board.sea.ships.values
        .expand((ship) => ship)
        .map((cell) => cell.$1 * size + cell.$2);
    if (shots.toSet().containsAll(hitCells)) return;
    for (final n in shots.cast<int>()) {
      board.sea.fire(n ~/ size, n % size);
    }
    _startedMs -= elapsed;
  }

  Future<void> _fire(int r, int c) async {
    final b = _board;
    if (b == null || _over || b.sea.shots.containsKey((r, c))) return;
    setState(() => b.sea.fire(r, c));
    // Попадание — щелчок; промах выстрелом не ошибка, а разведка: без толчка.
    if (b.sea.shots[(r, c)] == true) {
      unawaited(_answerFeedback.show('answer', 'answer'));
    }
    final used = b.sea.shots.length;
    if (b.sea.done || used >= b.budget) {
      await _finish();
    } else {
      saveAuthoredAttempt();
    }
  }

  Future<void> _finish() async {
    final b = _board!;
    final passed = b.sea.done && b.sea.shots.length <= b.budget;
    final seconds = (gameNow() - _startedMs) ~/ 1000;
    final misses = b.sea.shots.values.where((hit) => !hit).length;
    final details = <String, Object?>{
      'size': b.level.size,
      'fleet': [for (final s in b.level.fleet) s.length],
      'shots': b.sea.shots.length,
      'budget': b.budget,
      'bot': b.bot,
      'factor': b.level.factor,
      'sunk': b.sea.sunk.length,
    };
    final score = passed
        ? math.max(0, (b.budget - b.sea.shots.length) * 10 + 100)
        : b.sea.sunk.length * 20;
    setState(() => _over = true);
    clearAuthoredAttempt();
    unawaited(
      _answerFeedback.show('answer', passed ? 'answer' : null, right: passed),
    );
    var counted = false;
    if (passed) {
      counted = await _ladder.win(
        score: score,
        timeSeconds: seconds,
        errors: misses,
        details: details,
      );
    } else {
      await _ladder.fail(
        score: score,
        timeSeconds: seconds,
        errors: misses,
        details: details,
      );
    }
    if (!mounted || !identical(b, _board)) return;
    setState(() {
      _won = passed;
      _countedWin = counted;
      _settled = true;
    });
  }

  /// РАЗБОР — ТРИ ПРИЁМА, НЕ ОТВЕТ: шахматка (самый короткий корабль — две клетки, и шахматка
  /// его не пропустит), добивание по линии после попадания, и карта: где больше способов
  /// поставить живой корабль — туда и стрелять. Карта — мозг бота движка на ЭТИХ выстрелах.
  List<DemoTrial> _demoTrials() {
    final b = _board!;
    final heat = probMap(b.level.size, b.level.fleet, b.sea.shots, b.sea.sunk);
    return [
      DemoTrial(
        text: '',
        rule: L.t('teachSubParity'),
        art: _LessonGrid(size: b.level.size, mode: _Art.parity),
      ),
      DemoTrial(
        text: '',
        rule: L.t('teachSubFinish'),
        art: _LessonGrid(size: b.level.size, mode: _Art.finish),
      ),
      DemoTrial(
        text: '',
        rule: L.t('teachSubHeat'),
        art: _LessonGrid(
          size: b.level.size,
          mode: _Art.heat,
          heat: heat,
          shots: b.sea.shots,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    if (b == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final alive = b.level.fleet
        .where((s) => !b.sea.sunk.contains(s.name))
        .length;
    final shotDigits = '8' * b.budget.toString().length;
    return GameShell(
      title: L.t('submarines'),
      profilePlaySurface: true,
      onLesson: _over
          ? null
          : () => openDemoLesson(
              context,
              title: L.t('submarines'),
              trials: _demoTrials(),
            ),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_levelNo',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('subShots'),
          value: '${b.sea.shots.length}/${b.budget}',
          icon: Icons.gps_fixed,
          priority: HudPriority.essential,
          widthSample: '$shotDigits/$shotDigits',
        ),
        HudItem(
          label: L.t('subSunk'),
          value: '${b.level.fleet.length - alive}/${b.level.fleet.length}',
          icon: Icons.directions_boat_outlined,
          widthSample: '8/8',
        ),
      ],
      // Партия кончилась — итог на поле, раскрытый флот — в его подробностях.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _over && _settled
            ? SizedBox(height: h, child: _result(b, h))
            : _sea(b),
      ),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_newLevel),
        ),
      ],
    );
  }

  Widget _sea(SubBoard b) =>
      _SeaBoard(level: b.level, sea: b.sea, reveal: _over, fire: _fire);

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  /// Раскрытый флот остаётся виден — уменьшенной доской в подробностях итога.
  Widget _result(SubBoard b, double h) {
    final score = '${L.t('subShots')} ${b.sea.shots.length}/${b.budget}';
    final details = SizedBox(height: math.min(h * 0.42, 260), child: _sea(b));
    if (_won) {
      return LevelResult.recordedWin(
        counted: _countedWin,
        playedLevel: _levelNo,
        ladder: _ladder,
        score: score,
        details: details,
        next: () => setState(_newLevel),
      );
    }
    return LevelResult.adapt(LevelOutcomeAdapter(
      passed: false,
      playedLevel: _levelNo,
      advanceLadder: _ladder,
      score: score,
      details: details,
      playNext: () => setState(_newLevel),
    ));
  }
}

enum _Art { parity, finish, heat }

/// Рисунок шага разбора на поле той же стороны: шахматка, добивание, карта бота.
class _LessonGrid extends StatelessWidget {
  const _LessonGrid({
    required this.size,
    required this.mode,
    this.heat = const {},
    this.shots = const {},
  });
  final int size;
  final _Art mode;
  final Map<Cell, int> heat;
  final Map<Cell, bool> shots;

  @override
  Widget build(BuildContext context) {
    final colors = GameColors.of(context);
    final palette = _SeaPaletteSource.of(context);
    final top = heat.isEmpty ? 1 : heat.values.reduce(math.max);
    final mid = size ~/ 2;
    return FittedBox(
      child: SizedBox(
        width: 300,
        height: 300,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _SeaPainter(size, palette)),
            ),
            for (var r = 0; r < size; r++)
              for (var c = 0; c < size; c++)
                Positioned(
                  left: c * 300 / size,
                  top: r * 300 / size,
                  width: 300 / size,
                  height: 300 / size,
                  child:
                      shots.containsKey((r, c)) ||
                          (mode == _Art.finish && (r, c) == (mid, mid))
                      ? CustomPaint(
                          painter: _ShotPainter(
                            mode == _Art.finish || shots[(r, c)] == true,
                            palette,
                          ),
                        )
                      : Container(
                          margin: const EdgeInsets.all(1),
                          color: switch (mode) {
                            _Art.parity => palette.foam.withValues(
                              alpha: (r + c).isEven ? 0.30 : 0,
                            ),
                            _Art.finish => colors.reward.withValues(
                              alpha: (r - mid).abs() + (c - mid).abs() == 1
                                  ? 0.65
                                  : 0,
                            ),
                            _Art.heat => colors.wrong.withValues(
                              alpha:
                                  0.85 * (heat[(r, c)] ?? 0) / math.max(1, top),
                            ),
                          },
                        ),
                ),
          ],
        ),
      ),
    );
  }
}

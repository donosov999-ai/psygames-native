import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/trail/seeded_random.dart';
import 'model.dart';

/// ЭКРАН «НАЙДИ ДРУГУЮ» — развилка «Поиск глазами», движок MindLab `kids/find.py`.
///
/// Пять досок на ступень, на каждой одна фигура не как все — нажать её. Промах не
/// заканчивает доску: фигура вздрагивает красным, ошибка считается, ищем дальше.
/// Ступень взята, если ошибок не больше одной. С L16 у доски есть время; не успел —
/// доска засчитана ошибкой и сменяется следующей.
class KidsFindScreen extends StatefulWidget {
  const KidsFindScreen({super.key, required this.state, this.seed});

  final SharedState state;

  /// Зерно раздачи для проб; без него — случайная.
  final int? seed;

  @override
  State<KidsFindScreen> createState() => _KidsFindScreenState();
}

enum _Phase { playing, right, settling, result }

class _KidsFindScreenState extends State<KidsFindScreen>
    with WidgetsBindingObserver, AuthoredAttempt<KidsFindScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late final LevelLadder _ladder;
  late final math.Random _rnd;
  FindBoard? _board;
  _Phase _phase = _Phase.playing;
  int _levelNo = 1;
  int _boardNo = 0; // с нуля
  int _errors = 0;
  int? _wrongAt; // клетка, по которой только что промахнулись
  bool _won = false;
  bool _ready = false;
  bool _countedWin = false;
  int _attempt = 0;
  double? _left;
  // Часы партии (lib/shell/game_clock.dart): стоят под паузой, разбором и в фоне.
  GameTimer? _tick, _next;
  int _startedMs = 0;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rnd = math.Random(widget.seed);
    _ladder = LevelLadder(gameId: 'kids_find', store: SharedLevelStore(widget.state));
    _boot();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _ready = true;
      if (!showPersonalGameHome(true)) _newLevel(restoreTrail: true);
    });
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _tick?.cancel();
    _next?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  void _newLevel({bool restoreTrail = false}) {
    _attempt += 1;
    _answerFeedback.clear();
    _ladder.startIndependentAttempt();
    _levelNo = _ladder.level;
    _boardNo = 0;
    _errors = 0;
    _won = false;
    _countedWin = false;
    _startedMs = gameNow();
    if (restoreTrail && _restoreTrail()) {
      saveAuthoredAttempt();
    } else {
      _deal();
    }
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      if (play || GamePreset.isWarmup || GamePreset.isTransit) {
        _newLevel();
      } else {
        _attempt += 1;
        _tick?.cancel();
        _next?.cancel();
        _answerFeedback.clear();
        _board = null;
      }
    });
  }

  void _finishAction() {
    final openedNext = _countedWin && _ladder.lastUnlock?.from == _levelNo;
    _restart(play: true, level: openedNext ? null : _levelNo);
  }

  void _deal() {
    _tick?.cancel();
    _next?.cancel();
    _board = _boardAt(_boardNo);
    _phase = _Phase.playing;
    _wrongAt = null;
    final seconds = findLevelFor(_levelNo).seconds;
    _left = seconds;
    if (seconds != null) _armTick(100);
    saveAuthoredAttempt();
  }

  FindBoard _boardAt(int index) {
    final task = authoredTaskId;
    return FindBoard.deal(
      _levelNo,
      task == null ? _rnd : TrailSeededRandom('$task/board/$index'),
    );
  }

  void _armTick(int delayMs) {
    void tick() {
      if (!mounted || _phase != _Phase.playing) return;
      final left = (_left! - 0.1).clamp(0.0, 999.0);
      setState(() => _left = left);
      if (left <= 1e-9) {
        unawaited(_answerFeedback.show('answer', null, right: false));
        _errors += 1;
        _advance();
      }
    }
    const period = Duration(milliseconds: 100);
    if (delayMs == 100) {
      _tick = gameInterval(period, tick);
    } else {
      _tick = gameTimeout(Duration(milliseconds: delayMs), () {
        if (!mounted || _phase != _Phase.playing) return;
        final board = _board;
        tick();
        if (_phase == _Phase.playing && identical(board, _board)) {
          _tick = gameInterval(period, tick);
        }
      });
    }
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    if (_board == null || (_phase != _Phase.playing && _phase != _Phase.right)) {
      return null;
    }
    return {
      'v': 1,
      'level': _levelNo,
      'board': _boardNo,
      'errors': _errors,
      'phase': _phase.name,
      'elapsedMs': gameNow() - _startedMs,
      'left': _left,
      'delayMs': (_phase == _Phase.right ? _next : _tick)?.remainingMs,
    };
  }

  bool _restoreTrail() {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 1 || saved?['level'] != _levelNo) return false;
    final board = saved?['board'];
    final errors = saved?['errors'];
    final elapsed = saved?['elapsedMs'];
    final phase = _Phase.values.asNameMap()[saved?['phase']];
    final left = saved?['left'];
    final delay = saved?['delayMs'];
    final seconds = findLevelFor(_levelNo).seconds;
    if (board is! int || board < 0 || board >= findBoards ||
        errors is! int || errors < 0 ||
        elapsed is! int || elapsed < 0 ||
        (phase != _Phase.playing && phase != _Phase.right) ||
        (seconds == null && left != null) ||
        (seconds != null && (left is! num || !left.isFinite || left <= 0 || left > seconds)) ||
        (delay != null && (delay is! int || delay < 0 || delay > (phase == _Phase.right ? 450 : 100)))) {
      return false;
    }
    _tick?.cancel();
    _next?.cancel();
    _boardNo = board;
    _board = _boardAt(board);
    _errors = errors;
    _startedMs -= elapsed;
    _wrongAt = null;
    _left = (left as num?)?.toDouble();
    _phase = phase!;
    if (_phase == _Phase.right) {
      _next = gameTimeout(Duration(milliseconds: delay as int? ?? 450), _advance);
    } else if (seconds != null) {
      _armTick(delay as int? ?? 100);
    }
    return true;
  }

  void _tap(int i) {
    final b = _board;
    if (b == null || _phase != _Phase.playing || isGameHeld()) return;
    if (i == b.target) {
      unawaited(_answerFeedback.show('answer', 'answer'));
      setState(() => _phase = _Phase.right);
      _tick?.cancel();
      _next = gameTimeout(const Duration(milliseconds: 450), _advance);
    } else {
      unawaited(_answerFeedback.show('answer', null, right: false));
      setState(() {
        _errors += 1;
        _wrongAt = i;
      });
      _next?.cancel();
      _next = gameTimeout(const Duration(milliseconds: 350), () {
        if (mounted && _phase == _Phase.playing) setState(() => _wrongAt = null);
      });
    }
    saveAuthoredAttempt();
  }

  Future<void> _advance() async {
    if (!mounted || _phase == _Phase.settling || _phase == _Phase.result) return;
    _tick?.cancel();
    if (_boardNo + 1 < findBoards) {
      setState(() {
        _boardNo += 1;
        _deal();
      });
      return;
    }
    final passed = _errors <= findErrorsAllowed;
    final seconds = (gameNow() - _startedMs) ~/ 1000;
    final lv = findLevelFor(_levelNo);
    final details = <String, Object?>{
      'side': lv.side,
      'axis': lv.axis.name,
      'mixed': lv.mixed,
      if (lv.seconds != null) 'seconds': lv.seconds,
      'boards': findBoards,
    };
    final score = math.max(0, (findBoards - _errors) * 100);
    final attempt = _attempt;
    setState(() => _phase = _Phase.settling);
    clearAuthoredAttempt();
    var counted = false;
    if (passed) {
      counted = await _ladder.win(score: score, timeSeconds: seconds, errors: _errors, details: details);
    } else {
      await _ladder.fail(score: score, timeSeconds: seconds, errors: _errors, details: details);
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _won = passed;
      _countedWin = counted;
      _phase = _Phase.result;
    });
  }

  Widget _setup() {
    final level = _ladder.level;
    final params = findLevelFor(level);
    // This game saves the player's level, not unfinished rounds. Draw a
    // repeatable, unmarked example from the same rules without using play RNG.
    final preview = FindBoard.deal(level, math.Random(1709 + level));
    return GameShell(
      title: L.t('kidsFind'),
      allowPause: false,
      startAction: GameStartAction(onTap: () => setState(_newLevel)),
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'kids-find',
            icon: Icons.search,
            preview: _BoardArt(key: ValueKey('kf-preview-$level'), board: preview),
            ladder: _ladder,
            onPick: (level) => setState(() => _ladder.selectForSetup(level)),
          ),
          Text(L.t('kidsFindDesc'), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text('${L.t('gridSize')}: ${params.side} × ${params.side}'),
          if (params.seconds case final seconds?)
            Text('${L.t('time')}: ${seconds.toStringAsFixed(seconds == seconds.round() ? 0 : 1)} ${L.t('secShort')}'),
        ],
      ),
    );
  }

  /// РАЗБОР — ПРИЁМ ПО ОСИ ДОСКИ: цвет выскакивает сам, если окинуть поле целиком;
  /// форму и размер сравнивают по одному признаку; сочетание — назвать виды помех.
  List<DemoTrial> _demoTrials() {
    final b = _board!;
    final rule = switch (b.axis) {
      FindAxis.color => L.t('teachFindPopout'),
      FindAxis.shape || FindAxis.size => L.t('teachFindOneTrait'),
      FindAxis.conjunction => L.t('teachFindConjunction'),
    };
    return [
      DemoTrial(text: '', rule: rule, art: _BoardArt(board: b, mark: b.target)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final b = _board;
    if (b == null) return _setup();
    return GameShell(
      title: L.t('kidsFind'),
      allowPause: _phase != _Phase.result || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      onLesson: _phase == _Phase.playing
          ? () => openDemoLesson(context, title: L.t('kidsFind'), trials: _demoTrials())
          : null,
      hud: [
        HudItem(label: L.t('level'), value: '$_levelNo', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${math.min(_boardNo + 1, findBoards)}/$findBoards', icon: Icons.grid_view),
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.error_outline),
        if (_left != null && _phase != _Phase.result)
          HudItem(label: L.t('time'), value: _left!.toStringAsFixed(1), icon: Icons.timer_outlined),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: LayoutBuilder(builder: (context, c) {
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход — новая ступень (после победы
        // лестница уже на следующей), после провала — та же.
        if (_phase == _Phase.result) {
          return SizedBox(
            height: h,
            child: LevelResult.rankedRound(
              passed: _won,
              countedWin: _countedWin,
              playedLevel: _levelNo,
              ladder: _ladder,
              score: '${L.t('errors')} $_errors',
              next: _finishAction,
              settings: _restart,
            ),
          );
        }
        final side = math.min(c.maxWidth, c.maxHeight) - 16;
        final cell = side / b.side;
        return Center(
          child: SizedBox(
            key: const ValueKey('kf-board'),
            width: side,
            height: side,
            child: Stack(children: [
              for (var i = 0; i < b.items.length; i++)
                Positioned(
                  left: (i % b.side) * cell,
                  top: (i ~/ b.side) * cell,
                  width: cell,
                  height: cell,
                  child: Semantics(
                    button: true,
                    label: _label(b.items[i]),
                    child: GestureDetector(
                      key: ValueKey('kf-item-$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tap(i),
                      child: Container(
                        margin: EdgeInsets.all(cell * 0.06),
                        decoration: BoxDecoration(
                          color: _phase == _Phase.right && i == b.target
                              ? GameColors.of(context).correct.withValues(alpha: 0.2)
                              : _wrongAt == i
                                  ? _auroraOr(context, GameColors.of(context).wrongFill, const Color(0x33EF4444))
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(cell * 0.18),
                        ),
                        child: CustomPaint(painter: FindItemPainter(b.items[i])),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        );
      }),
        ),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart(play: true, level: _levelNo)),
      ],
    );
  }

  /// Подпись для диктора — то же, что видит глаз: цвет, форма, размер.
  String _label(FindItem m) => '${m.color.name} ${m.shape.name} ${m.size.name}';
}

/// Нативное превью игроку; только разбор может выделять ответ.
class _BoardArt extends StatelessWidget {
  const _BoardArt({super.key, required this.board, this.mark});
  final FindBoard board;
  final int? mark;

  @override
  Widget build(BuildContext context) => FittedBox(
        child: SizedBox(
          width: 300,
          height: 300,
          child: Stack(children: [
            for (var i = 0; i < board.items.length; i++)
              Positioned(
                left: (i % board.side) * 300 / board.side,
                top: (i ~/ board.side) * 300 / board.side,
                width: 300 / board.side,
                height: 300 / board.side,
                child: Container(
                  margin: const EdgeInsets.all(3),
                  decoration: i == mark
                      ? BoxDecoration(
                          border: Border.all(color: _auroraOr(context, GameColors.of(context).highlight, const Color(0xFF22C55E)), width: 3),
                          borderRadius: BorderRadius.circular(8),
                        )
                      : null,
                  child: CustomPaint(painter: FindItemPainter(board.items[i])),
                ),
              ),
          ]),
        ),
      );
}

const Map<FindColor, Color> findColors = {
  FindColor.vermillion: Color(0xFFD55E00),
  FindColor.blue: Color(0xFF0072B2),
  FindColor.yellow: Color(0xFFE6C619),
  FindColor.purple: Color(0xFFCC79A7),
};

/// Фигура: круг, квадрат, треугольник или звезда; маленькая — 55 % большой.
class FindItemPainter extends CustomPainter {
  const FindItemPainter(this.m);
  final FindItem m;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) * (m.size == FindSize.big ? 0.84 : 0.46);
    final c = Offset(size.width / 2, size.height / 2);
    final fill = Paint()..color = findColors[m.color]!;
    final edge = Paint()
      ..color = Colors.black54
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, s * 0.04);
    final path = switch (m.shape) {
      FindShape.circle => Path()..addOval(Rect.fromCircle(center: c, radius: s / 2)),
      FindShape.square => Path()
        ..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s * 0.9, height: s * 0.9),
            Radius.circular(s * 0.08))),
      FindShape.triangle => Path()
        ..moveTo(c.dx, c.dy - s / 2)
        ..lineTo(c.dx + s / 2, c.dy + s / 2 * 0.86)
        ..lineTo(c.dx - s / 2, c.dy + s / 2 * 0.86)
        ..close(),
      FindShape.star => _star(c, s / 2, s / 4.6),
    };
    canvas.drawPath(path, fill);
    canvas.drawPath(path, edge);
  }

  Path _star(Offset c, double r, double inner) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final a = -math.pi / 2 + k * math.pi / 5;
      final rr = k.isEven ? r : inner;
      final pt = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(FindItemPainter old) => old.m != m;
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/board_puzzle.dart';
import '../../shell/board_solver.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'model.dart';
import 'parking_art.dart';

/// ЭКРАН «ОСВОБОДИ ПУТЬ» — развилка «Пространство», движок MindLab (решение Дениса
/// 30.09.2026: «добавляем нативно, дорабатываем потом»). Веб-двойника нет: игра
/// заведена сразу на Flutter (`NATIVE_ONLY_GAMES`).
///
/// Машину тянут пальцем вдоль её оси; отпустил — встала на ближайшую клетку. Ход —
/// проезд одной машины на любое число клеток (так же считает банк досок).
///
/// 🔴 ПАРТИЯ ПИШЕТСЯ В МОМЕНТ РЕШЕНИЯ, а не по кнопке «дальше»: ушёл человек с экрана
/// сразу после победы — партия всё равно в статистике. Незаконченная доска партией
/// не считается (так записано в плане каталога: перезапуск — не победа и не провал).
class TrafficJamScreen extends StatefulWidget {
  const TrafficJamScreen({super.key, required this.state, this.levels});

  final SharedState state;

  /// Банк для проб; без него — из `assets/levels/traffic_jam.json`.
  final List<TjLevel>? levels;

  @override
  State<TrafficJamScreen> createState() => _TrafficJamScreenState();
}

/// Банк досок из ассета (60 ступеней, минимум ходов растёт от 2 до 27).
///
/// ⚠️ БАЙТАМИ, А НЕ `loadString`. `loadString` кэширует будущее и у больших файлов
/// уходит в `compute`; замер 30.09.2026 (проба mindlab_small_screens): во второй пробе
/// подряд кэшированное будущее из зоны первой не завершалось, экран висел на спиннере.
/// Тот же приём уже стоит в `L.load` (словарь больше 50 КБ вешал пробы на 10 минут).
Future<List<TjLevel>> loadTrafficJamBank() async {
  final bytes = await rootBundle.load('assets/levels/traffic_jam.json');
  final raw = utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
  final data = jsonDecode(raw) as Map<String, dynamic>;
  return [for (final l in data['levels'] as List) TjLevel.fromJson(l as Map<String, dynamic>)];
}

/// Договор доски для общего решателя разбора.
class TrafficJamPuzzle extends BoardPuzzle<TjBoard, TjMove> {
  const TrafficJamPuzzle();
  @override
  String keyOf(TjBoard state) => state.key;
  @override
  bool solved(TjBoard state) => state.solved;
  @override
  List<TjMove> movesFrom(TjBoard state) => state.moves();
  @override
  TjBoard? apply(TjBoard state, TjMove move) => state.apply(move);
}

class _TrafficJamScreenState extends State<TrafficJamScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  LevelLadder? _ladder;
  List<TjLevel> _bank = const [];
  TjLevel? _level;

  /// Номер ступени ЭТОЙ доски: после победы лестница уже шагнула вперёд, а на
  /// экране ещё решённая доска — шапка обязана говорить о ней.
  int _levelNo = 1;
  TjBoard? _board;
  final List<TjBoard> _history = [];
  int _moves = 0;
  bool _won = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final bank = widget.levels ?? await loadTrafficJamBank();
    // Потолок лестницы — длина банка: на несуществующую доску лестница не шагнёт.
    final ladder = LevelLadder(
      gameId: 'traffic_jam',
      store: SharedLevelStore(widget.state),
      maxLevel: bank.length,
    );
    await ladder.load();
    if (!mounted) return;
    setState(() {
      _bank = bank;
      _ladder = ladder;
      _deal();
    });
  }

  void _deal() {
    final level = _ladder!.level.clamp(1, _bank.length);
    _levelNo = level;
    _level = _bank[level - 1];
    _board = _level!.board;
    _history.clear();
    _moves = 0;
    _won = false;
  }

  Future<void> _move(int car, int to) async {
    final board = _board;
    if (board == null || _won) return;
    final next = board.apply(TjMove(car, to));
    if (next == null) {
      unawaited(_answerFeedback.show('answer', null, right: false));
      return;
    }
    unawaited(_answerFeedback.show('answer', 'answer'));
    setState(() {
      _history.add(board);
      _board = next;
      _moves += 1;
      _won = next.solved;
    });
    if (next.solved) await _report();
  }

  Future<void> _report() async {
    final level = _level!;
    final extra = math.max(0, _moves - level.minMoves);
    await _ladder!.win(
      errors: extra,
      // Счёт — доля минимума в сделанных ходах: 100 — решено кратчайшим путём.
      score: (100 * level.minMoves / math.max(_moves, 1)).round(),
      details: {
        'board_id': level.id,
        'moves': _moves,
        'min_moves': level.minMoves,
        'completed': true,
      },
    );
    if (mounted) setState(() {});
  }

  void _undo() {
    if (_history.isEmpty || _won) return;
    setState(() {
      _board = _history.removeLast();
      _moves += 1; // откат — тоже ход: иначе «минимум» обходился бы откатами
    });
  }

  void _restart() => setState(() {
        _board = _level!.board;
        _history.clear();
        _moves = 0;
        _won = false;
      });

  void _next() => setState(_deal);

  int get _stars {
    final min = _level!.minMoves;
    if (_moves <= min) return 3;
    if (_moves <= min + math.max(2, min ~/ 4)) return 2;
    return 1;
  }

  /*
   * РАЗБОР — общим решателем каркаса (поиск в ширину даёт КРАТЧАЙШЕЕ решение), и у
   * каждого шага названный приём: первым ходом — «найди, что держит выезд, и
   * распутывай цепочку с конца», дальше — «освободи клетку тому, кто держит».
   * Без имени приёма разбор был бы показом ответа.
   */
  Future<void> _openLesson() async {
    final from = _board;
    if (from == null) return;
    final raw = await BoardLesson(const TrafficJamPuzzle(), from, maxStates: 250000).steps();
    if (!mounted || raw.isEmpty) return;
    final steps = [
      for (var i = 0; i < raw.length; i += 1)
        LessonStep(
          payload: raw[i].payload,
          techniqueKey: i == 0 ? 'teachTrafficFirst' : 'teachTrafficNext',
          text: i == 0 ? L.t('teachTrafficFirst') : L.t('teachTrafficNext'),
        ),
    ];
    LessonUsed.mark();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('trafficJam'),
        steps: steps,
        board: (context, side, shown) {
          if (shown == 0) return _TrafficBoard(board: from, side: side);
          final p = steps[(shown - 1).clamp(0, steps.length - 1)].payload as ({TjMove move, TjBoard after});
          return _TrafficBoard(board: p.after, side: side, highlight: p.move.car);
        },
      ),
    ));
  }

  @override
  void dispose() {
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final ladder = _ladder;
    if (board == null || ladder == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return GameShell(
      title: L.t('trafficJam'),
      profilePlaySurface: true,
      onLesson: _won ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '$_levelNo', icon: Icons.flag_outlined),
        // Ходы ПРОТИВ МИНИМУМА: без этого числа человек не знает, хорошо ли решил.
        HudItem(label: L.t('trafficJamMoves'), value: '$_moves/${_level!.minMoves}', icon: Icons.swap_horiz),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _won
          ? SizedBox(height: h, child: _result())
          : LayoutBuilder(
              builder: (context, c) {
                final side = math.max(0.0, math.min(
                  560.0,
                  math.min(c.maxWidth - 18, (h - 20) * ParkingGeometry.aspectRatio),
                ));
                return Center(
                  child: _TrafficBoard(
                    key: const ValueKey('tj-board'),
                    board: board,
                    side: side,
                    onMove: _won ? null : _move,
                  ),
                );
              },
            ),
        ),
      auxRow: AuxBar(children: [
        AuxAction(icon: Icons.undo, label: L.t('btn_undo'), onPressed: _history.isEmpty || _won ? null : _undo),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _restart),
      ]),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _restart),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующую доску.
  /// Проигрыша нет — итог только у решённой доски. Свои звёзды игры (ходы против минимума) — в счёте.
  Widget _result() => LevelResult(
        passed: true,
        level: _levelNo,
        score: '${'★' * _stars} · ${L.t('trafficJamMoves')}: $_moves/${_level!.minMoves}',
        onNext: _next,
      );
}

/// Парковка и машины используют одни координаты для рисунка и жестов.
/// Одна и та же сцена в партии и в разборе.
class _TrafficBoard extends StatefulWidget {
  const _TrafficBoard({super.key, required this.board, required this.side, this.onMove, this.highlight});

  final TjBoard board;
  final double side;

  /// `null` — доска только показывается (разбор, партия уже решена).
  final Future<void> Function(int car, int to)? onMove;

  /// Машина, которой только что ходили (разбор).
  final int? highlight;

  @override
  State<_TrafficBoard> createState() => _TrafficBoardState();
}

class _TrafficBoardState extends State<_TrafficBoard> {
  int? _drag;
  double _offset = 0;
  (int, int)? _range;

  @override
  Widget build(BuildContext context) {
    if (widget.side <= 0) return const SizedBox.shrink();
    final geometry = ParkingGeometry(widget.side);
    final colors = GameColors.of(context);
    final b = widget.board;
    final dragging = _drag;
    final range = _range;
    final Rect? slideRange = dragging == null || range == null || range.$1 == range.$2
        ? null
        : geometry.carRect(b.cars[dragging], range.$1).expandToInclude(
            geometry.carRect(b.cars[dragging], range.$2),
          );
    return SizedBox(
      width: geometry.width,
      height: geometry.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                key: const Key('tj-parking'),
                painter: ParkingLotPainter(
                  dark: Theme.of(context).brightness == Brightness.dark,
                  colors: colors,
                  exitClear: b.range(0).$2 + b.cars.first.length == tjSize,
                  slideRange: slideRange,
                ),
              ),
            ),
          ),
          for (var i = 0; i < b.cars.length; i++)
            if (i != dragging) _car(i, geometry, colors),
          if (dragging != null) _car(dragging, geometry, colors),
        ],
      ),
    );
  }

  Widget _car(int i, ParkingGeometry geometry, GameColors colors) {
    final car = widget.board.cars[i];
    final pos = widget.board.positions[i];
    final shift = _drag == i ? _offset : 0.0;
    final cell = geometry.cell;
    final body = CustomPaint(
      painter: ParkingCarPainter(
        index: i,
        horizontal: car.horizontal,
        long: car.length > 2,
        highlight: widget.highlight == i || _drag == i,
        accent: colors.reward,
      ),
    );
    final onMove = widget.onMove;
    return Positioned.fromRect(
      key: ValueKey('tj-slot-$i'),
      rect: geometry.carRect(car, pos, shift),
      child: Semantics(
        button: onMove != null,
        label: i == 0 ? L.t('trafficJam') : null,
        child: onMove == null
            ? body
            : Listener(
                // Flutter can finish an already accepted drag on pointer
                // cancellation. Clear it before the recognizer can snap it.
                onPointerCancel: (_) => _cancel(i),
                child: GestureDetector(
                  key: ValueKey('tj-car-$i'),
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: car.horizontal ? (_) => _start(i) : null,
                  onHorizontalDragUpdate: car.horizontal ? (d) => _update(i, d.delta.dx, cell) : null,
                  onHorizontalDragEnd: car.horizontal ? (_) => _end(i, cell) : null,
                  onHorizontalDragCancel: car.horizontal ? () => _cancel(i) : null,
                  onVerticalDragStart: car.horizontal ? null : (_) => _start(i),
                  onVerticalDragUpdate: car.horizontal ? null : (d) => _update(i, d.delta.dy, cell),
                  onVerticalDragEnd: car.horizontal ? null : (_) => _end(i, cell),
                  onVerticalDragCancel: car.horizontal ? null : () => _cancel(i),
                  child: body,
                ),
              ),
      ),
    );
  }

  void _start(int i) {
    if (_drag != null) return;
    setState(() {
      _drag = i;
      _offset = 0;
      _range = widget.board.range(i);
    });
  }

  void _update(int i, double delta, double cell) {
    final range = _range;
    if (_drag != i || range == null) return;
    final pos = widget.board.positions[i];
    setState(() {
      _offset = (_offset + delta).clamp((range.$1 - pos) * cell, (range.$2 - pos) * cell);
    });
  }

  void _end(int i, double cell) {
    final range = _range;
    if (_drag != i || range == null) return;
    final offset = _offset;
    _cancel(i);
    final pos = widget.board.positions[i];
    final to = (pos + (offset / cell).round()).clamp(range.$1, range.$2);
    if (to != pos) widget.onMove?.call(i, to);
  }

  void _cancel(int i) {
    if (_drag != i) return;
    setState(() {
      _drag = null;
      _range = null;
      _offset = 0;
    });
  }
}

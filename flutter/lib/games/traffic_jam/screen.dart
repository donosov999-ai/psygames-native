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
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import 'model.dart';
import '../spatial_hub/trail_checkpoint.dart';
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
  SpatialTrailCheckpoint? _trailCheckpoint;
  LevelLadder? _ladder;
  List<TjLevel> _bank = const [];
  TjLevel? _level;

  /// Номер ступени ЭТОЙ доски: после победы лестница уже шагнула вперёд, а на
  /// экране ещё решённая доска — шапка обязана говорить о ней.
  int _levelNo = 1;
  TjBoard? _board;
  final List<TjBoard> _history = [];
  final List<TjMove> _trailMoves = [];
  int _moves = 0;
  bool _won = false;
  bool _setupOpen = false;
  bool _settled = false;
  bool _countedWin = false;
  int _attempt = 0;

  int get _selectedLevel => _ladder!.level.clamp(1, _bank.length);

  @override
  void initState() {
    super.initState();
    _trailCheckpoint = SpatialTrailCheckpoint.capture(widget.state);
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
      _setupOpen = showPersonalGameHome(true);
      if (!_setupOpen) {
        _dealAt(GamePreset.num('level', _selectedLevel).clamp(1, _bank.length),
            restore: true);
      }
    });
  }

  void _dealAt(int level, {bool restore = false}) {
    _attempt += 1;
    _ladder!.restoreAttemptLevel(level);
    _ladder!.startIndependentAttempt();
    LessonUsed.reset();
    _answerFeedback.clear();
    _levelNo = level;
    _level = _bank[level - 1];
    _board = _level!.board;
    _history.clear();
    _trailMoves.clear();
    _moves = 0;
    _won = false;
    _setupOpen = false;
    _settled = false;
    _countedWin = false;
    if (!restore || !_restoreTrail()) _trailCheckpoint?.clear();
  }

  bool _restoreTrail() {
    final snapshot = _trailCheckpoint?.read();
    final moves = snapshot?['moves'];
    final replay = snapshot?['replay'];
    if (snapshot?['board'] != _level!.id || moves is! int ||
        replay is! List || moves < replay.length ||
        (moves - replay.length).isOdd) {
      return false;
    }
    final history = <TjBoard>[];
    final played = <TjMove>[];
    var board = _level!.board;
    for (final entry in replay) {
      if (entry case [final int car, final int position]) {
        final move = TjMove(car, position);
        final after = board.apply(move);
        if (after == null || after.solved) return false;
        history.add(board);
        played.add(move);
        board = after;
      } else {
        return false;
      }
    }
    _board = board;
    _history.addAll(history);
    _trailMoves.addAll(played);
    _moves = moves;
    if (snapshot?['lesson'] == true) LessonUsed.mark();
    return true;
  }

  void _saveTrail() {
    _trailCheckpoint?.write({
      'board': _level!.id,
      'moves': _moves,
      'replay': [for (final move in _trailMoves) [move.car, move.to]],
    });
  }

  Future<void> _move(int car, int to) async {
    final board = _board;
    if (board == null || _won) return;
    final move = TjMove(car, to);
    final next = board.apply(move);
    if (next == null) {
      unawaited(_answerFeedback.show('answer', null, right: false));
      return;
    }
    unawaited(_answerFeedback.show('answer', 'answer'));
    setState(() {
      _history.add(board);
      if (_trailCheckpoint != null) _trailMoves.add(move);
      _board = next;
      _moves += 1;
      _won = next.solved;
    });
    if (next.solved) {
      _trailCheckpoint?.clear();
      await _report();
    } else {
      _saveTrail();
    }
  }

  Future<void> _report() async {
    final level = _level!;
    final attempt = _attempt;
    final extra = math.max(0, _moves - level.minMoves);
    final counted = await _ladder!.win(
      errors: extra,
      stars: _stars,
      // Счёт — доля минимума в сделанных ходах: 100 — решено кратчайшим путём.
      score: (100 * level.minMoves / math.max(_moves, 1)).round(),
      details: {
        'board_id': level.id,
        'moves': _moves,
        'min_moves': level.minMoves,
        'completed': true,
      },
    );
    if (mounted && attempt == _attempt) {
      setState(() {
        _countedWin = counted;
        _settled = true;
      });
    }
  }

  void _undo() {
    if (_history.isEmpty || _won) return;
    setState(() {
      _board = _history.removeLast();
      if (_trailMoves.isNotEmpty) _trailMoves.removeLast();
      _moves += 1; // откат — тоже ход: иначе «минимум» обходился бы откатами
    });
    _saveTrail();
  }

  void _restart() => setState(() => _dealAt(_levelNo));

  void _next() {
    final unlocked = _countedWin && _ladder!.lastUnlock?.from == _levelNo;
    setState(() => _dealAt(unlocked ? _ladder!.lastUnlock!.to : _levelNo));
  }

  void _showSetup() => setState(() {
    _setupOpen = true;
    if (_won) _board = null;
  });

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
    if (!mounted || raw.isEmpty || !identical(from, _board) || _won || _setupOpen) return;
    final steps = [
      for (var i = 0; i < raw.length; i += 1)
        LessonStep(
          payload: raw[i].payload,
          techniqueKey: i == 0 ? 'teachTrafficFirst' : 'teachTrafficNext',
          text: i == 0 ? L.t('teachTrafficFirst') : L.t('teachTrafficNext'),
        ),
    ];
    LessonUsed.mark();
    _saveTrail();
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

  Widget _setup(LevelLadder ladder) {
    final level = _selectedLevel;
    final task = _bank[level - 1];
    final active = _levelNo == level && !_won ? _board : null;
    return GameShell(
      title: L.t('trafficJam'),
      profilePlaySurface: true,
      allowPause: false,
      startAction: GameStartAction(onTap: () => setState(() {
        if (active == null) {
          _dealAt(level);
        } else {
          _setupOpen = false;
        }
      })),
      field: (context, h) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          GameSetupLead.ranked(
            slug: 'traffic-jam', icon: Icons.directions_car_outlined, ladder: ladder,
            preview: Padding(
              key: ValueKey('traffic-jam-preview-$level'),
              padding: const EdgeInsets.all(6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _TrafficBoard(board: active ?? task.board, side: 254),
              ),
            ),
            onPick: (level) => setState(() => ladder.selectForSetup(level)),
          ),
          Text(L.t('trafficJamDesc')),
          const SizedBox(height: 8),
          Text('${L.t('trafficJamMoves')}: ${active != null ? _moves : 0}/${task.minMoves}'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final ladder = _ladder;
    if (ladder == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_setupOpen || board == null) return _setup(ladder);
    return GameShell(
      title: L.t('trafficJam'),
      allowPause: !_won || GamePreset.isWarmup,
      playLevel: (level) async => setState(() => _dealAt(level)),
      profilePlaySurface: true,
      onLesson: _won ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '$_levelNo', icon: Icons.flag_outlined),
        // Ходы ПРОТИВ МИНИМУМА: без этого числа человек не знает, хорошо ли решил.
        HudItem(label: L.t('trafficJamMoves'), value: '$_moves/${_level!.minMoves}',
          widthSample: '888/${_level!.minMoves}', icon: Icons.swap_horiz),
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
        if (showPersonalGameHome(true))
          PauseAction(label: L.t('settings'), icon: Icons.tune, onPressed: _showSetup),
      ],
    );
  }

  /// The app's outcome owns the stars; use the game's move-based award when
  /// recording the win so the map and result cannot disagree.
  Widget _result() => LevelResult.rankedRound(
        passed: true,
        countedWin: _countedWin,
        settled: _settled,
        playedLevel: _levelNo,
        ladder: _ladder!,
        score: '${L.t('trafficJamMoves')}: $_moves/${_level!.minMoves}',
        next: _next,
        settings: _showSetup,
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

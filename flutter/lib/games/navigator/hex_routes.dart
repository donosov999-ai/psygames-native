import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/hex_playfield.dart';
import '../spatial_hub/native_lesson.dart';

const hexCycleRoute = '/games/navigator-hex-cycle';
const hexRallyRoute = '/games/navigator-hex-rally';
const hexCycleLevelKey = 'navigator_hex_cycle';
const hexRallyLevelKey = 'navigator_hex_rally';

enum HexRouteMode { cycle, rally }

typedef HexBoard = ({
  int width,
  int height,
  int target,
  Set<int> walls,
  int start,
  int end,
  List<int> gates,
});

const hexCycleBoards = <HexBoard>[
  (width: 3, height: 3, target: 4, walls: {}, start: -1, end: -1, gates: []),
  (width: 4, height: 3, target: 8, walls: {5}, start: -1, end: -1, gates: []),
  (
    width: 4,
    height: 4,
    target: 10,
    walls: {6, 8},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 5,
    height: 4,
    target: 14,
    walls: {4, 7, 14},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 5,
    height: 5,
    target: 16,
    walls: {2, 9, 11, 21},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 5,
    height: 5,
    target: 16,
    walls: {5, 8, 9, 19},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 5,
    height: 5,
    target: 16,
    walls: {4, 13, 15, 18, 20, 24},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 5,
    height: 5,
    target: 16,
    walls: {7, 18, 19, 21},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 5,
    target: 22,
    walls: {4, 5, 21, 22, 24},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 5,
    target: 22,
    walls: {8, 14, 16, 22},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 5,
    target: 22,
    walls: {8, 9, 22, 24},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 5,
    target: 22,
    walls: {4, 8, 25, 26, 27},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 6,
    target: 22,
    walls: {1, 5, 14, 19, 32},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 6,
    target: 22,
    walls: {5, 8, 11, 12, 16, 30, 31},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 6,
    target: 22,
    walls: {1, 3, 5, 20, 21, 31, 35},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 6,
    height: 6,
    target: 25,
    walls: {8, 13, 17, 24, 27},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 7,
    height: 6,
    target: 26,
    walls: {0, 8, 10, 11, 17, 26, 27, 34},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 7,
    height: 6,
    target: 26,
    walls: {6, 7, 13, 14, 18, 19, 26, 36},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 7,
    height: 6,
    target: 28,
    walls: {2, 17, 23, 30, 31, 35},
    start: -1,
    end: -1,
    gates: [],
  ),
  (
    width: 7,
    height: 6,
    target: 28,
    walls: {11, 12, 17, 20, 26, 29, 36},
    start: -1,
    end: -1,
    gates: [],
  ),
];

const hexRallyBoards = <HexBoard>[
  (width: 4, height: 3, target: 2, walls: {}, start: 0, end: 11, gates: [2]),
  (
    width: 4,
    height: 4,
    target: 5,
    walls: {},
    start: 0,
    end: 15,
    gates: [4, 10],
  ),
  (
    width: 5,
    height: 4,
    target: 5,
    walls: {},
    start: 0,
    end: 19,
    gates: [3, 11],
  ),
  (
    width: 5,
    height: 5,
    target: 8,
    walls: {},
    start: 20,
    end: 4,
    gates: [21, 6, 17],
  ),
  (
    width: 5,
    height: 5,
    target: 9,
    walls: {},
    start: 0,
    end: 24,
    gates: [2, 9, 16],
  ),
  (
    width: 5,
    height: 5,
    target: 9,
    walls: {},
    start: 16,
    end: 11,
    gates: [14, 15, 0],
  ),
  (
    width: 5,
    height: 5,
    target: 9,
    walls: {},
    start: 12,
    end: 2,
    gates: [21, 18, 11],
  ),
  (
    width: 5,
    height: 5,
    target: 10,
    walls: {},
    start: 14,
    end: 15,
    gates: [3, 13, 5],
  ),
  (
    width: 6,
    height: 5,
    target: 11,
    walls: {},
    start: 0,
    end: 6,
    gates: [28, 2, 19, 12],
  ),
  (
    width: 6,
    height: 5,
    target: 12,
    walls: {},
    start: 9,
    end: 3,
    gates: [2, 20, 27, 18],
  ),
  (
    width: 6,
    height: 5,
    target: 12,
    walls: {},
    start: 7,
    end: 21,
    gates: [2, 5, 12, 18],
  ),
  (
    width: 6,
    height: 5,
    target: 13,
    walls: {},
    start: 9,
    end: 7,
    gates: [24, 19, 17, 13],
  ),
  (
    width: 6,
    height: 6,
    target: 12,
    walls: {},
    start: 21,
    end: 11,
    gates: [27, 6, 2, 3, 8],
  ),
  (
    width: 6,
    height: 6,
    target: 13,
    walls: {},
    start: 27,
    end: 14,
    gates: [29, 34, 5, 16, 10],
  ),
  (
    width: 6,
    height: 6,
    target: 14,
    walls: {},
    start: 23,
    end: 7,
    gates: [11, 6, 17, 27, 0],
  ),
  (
    width: 6,
    height: 6,
    target: 15,
    walls: {},
    start: 6,
    end: 23,
    gates: [27, 18, 0, 9, 10],
  ),
  (
    width: 7,
    height: 6,
    target: 15,
    walls: {},
    start: 3,
    end: 25,
    gates: [6, 23, 22, 31, 8, 7],
  ),
  (
    width: 7,
    height: 6,
    target: 17,
    walls: {},
    start: 26,
    end: 13,
    gates: [2, 16, 24, 32, 3, 35],
  ),
  (
    width: 7,
    height: 6,
    target: 18,
    walls: {},
    start: 36,
    end: 29,
    gates: [19, 18, 11, 25, 15, 34],
  ),
  (
    width: 7,
    height: 6,
    target: 18,
    walls: {},
    start: 37,
    end: 13,
    gates: [11, 7, 19, 33, 41, 26],
  ),
];

typedef HexStep = ({
  int cell,
  Set<int> visited,
  int moves,
  int direction,
  int speed,
  int gates,
});

const _directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)];

class HexRoutePuzzle {
  const HexRoutePuzzle(this.mode, this.board);
  final HexRouteMode mode;
  final HexBoard board;

  bool get isRally => mode == HexRouteMode.rally;

  HexStep start(int cell) => (
    cell: cell,
    visited: {cell},
    moves: 0,
    direction: -1,
    speed: 0,
    gates: 0,
  );

  bool finished(HexStep step) =>
      step.cell == board.end && step.gates == board.gates.length;

  bool won(HexStep step) => isRally
      ? finished(step) && step.moves == board.target
      : step.visited.length == board.target;

  /// Recover traversed cells (not just new visits) from consecutive moves.
  /// The accepted end cell stops a rally leg that reaches the finish early.
  List<int> trace(List<HexStep> steps) => [
    if (steps.isNotEmpty) steps.first.cell,
    for (var i = 1; i < steps.length; i++) ..._leg(steps[i - 1].cell, steps[i]),
  ];

  Iterable<int> _leg(int from, HexStep step) sync* {
    final (dx, dy) = _directions[step.direction];
    var cell = from;
    for (var i = 0; i < step.speed && cell != step.cell; i++) {
      cell += dy * board.width + dx;
      yield cell;
    }
  }

  Iterable<HexStep> options(HexStep step) sync* {
    if (isRally && finished(step)) return;
    for (var direction = 0; direction < _directions.length; direction++) {
      final delta = (direction - step.direction).abs();
      final turn = math.min(delta, 6 - delta);
      final lengths = !isRally
          ? [step.moves % 3 + 1]
          : step.direction == -1
          ? [1, 2, 3, 4]
          : turn < 3
          ? [step.speed + 1 - turn]
          : const <int>[];
      for (final length in lengths) {
        if (length < 1) continue;
        final next = _segment(step, direction, length);
        if (next != null) yield next;
      }
    }
  }

  HexStep? _segment(HexStep step, int direction, int length) {
    final (dx, dy) = _directions[direction];
    var x = step.cell % board.width;
    var y = step.cell ~/ board.width;
    var gates = step.gates;
    final visited = {...step.visited};
    var cell = step.cell;
    for (var i = 0; i < length; i++) {
      x += dx;
      y += dy;
      if (x < 0 || y < 0 || x >= board.width || y >= board.height) return null;
      cell = y * board.width + x;
      if (board.walls.contains(cell) || (!isRally && visited.contains(cell))) {
        return null;
      }
      visited.add(cell);
      if (gates < board.gates.length && cell == board.gates[gates]) gates++;
      if (isRally && cell == board.end && gates == board.gates.length) break;
    }
    return (
      cell: cell,
      visited: visited,
      moves: step.moves + 1,
      direction: direction,
      speed: length,
      gates: gates,
    );
  }
}

Widget _hexRouteField(
  BuildContext context,
  HexBoard board,
  double unit,
  HexStep? step,
  Map<int, HexStep> options,
  bool rally, {
  required List<int> trail,
  ValueChanged<HexStep>? onPlay,
}) {
  final colors = GamePlaySurface.boardOf(context);
  final grid = SpatialHexGrid(board.width, board.height, unit);
  final count = board.width * board.height;
  return SizedBox(
    width: grid.size.width,
    height: grid.size.height,
    child: Stack(
      children: [
        for (var cell = 0; cell < count; cell++)
          Positioned.fromRect(
            rect: grid.at(cell),
            child: _hexRouteTile(
              colors,
              board,
              step,
              cell,
              options[cell],
              onPlay,
            ),
          ),
        if (trail.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('navigator-hex-trace'),
                painter: _RouteTrace(
                  [for (final cell in trail) grid.at(cell).center],
                  colors.link,
                  colors.cell,
                  unit,
                ),
              ),
            ),
          ),
        for (var cell = 0; cell < count; cell++)
          if (cell == step?.cell ||
              board.gates.contains(cell) ||
              cell == board.end)
            Positioned.fromRect(
              rect: grid.at(cell),
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Center(
                    child: _RouteMark(colors, board, step, cell, unit, rally),
                  ),
                ),
              ),
            ),
      ],
    ),
  );
}

Widget _hexRouteTile(
  GameColors colors,
  HexBoard board,
  HexStep? step,
  int cell,
  HexStep? option,
  ValueChanged<HexStep>? onPlay,
) {
  final here = cell == step?.cell;
  final wall = board.walls.contains(cell);
  final gate = board.gates.indexOf(cell);
  final visited = step?.visited.contains(cell) ?? false;
  return Semantics(
    label: gate >= 0
        ? '${gate + 1}'
        : cell == board.end
        ? L.t('rbGoal')
        : null,
    selected: here,
    child: SpatialHexTile(
      tapKey: ValueKey('hex-route-$cell'),
      fill: here
          ? Color.alphaBlend(colors.link.withValues(alpha: .22), colors.cell)
          : wall
          ? colors.notesInk
          : option != null
          ? Color.alphaBlend(
              colors.selected.withValues(alpha: .16),
              colors.cell,
            )
          : visited
          ? Color.alphaBlend(colors.link.withValues(alpha: .10), colors.cell)
          : colors.cellAlt,
      edge: option == null || step == null ? colors.boardLine : colors.selected,
      highlighted: option != null && step != null,
      onTap: option == null || onPlay == null ? null : () => onPlay(option),
    ),
  );
}

class _RouteMark extends StatelessWidget {
  const _RouteMark(
    this.colors,
    this.board,
    this.step,
    this.cell,
    this.unit,
    this.rally,
  );
  final GameColors colors;
  final HexBoard board;
  final HexStep? step;
  final int cell;
  final double unit;
  final bool rally;

  @override
  Widget build(BuildContext context) {
    final here = cell == step?.cell;
    final gate = board.gates.indexOf(cell);
    final passed = gate >= 0 && (step?.gates ?? 0) > gate;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: here ? colors.link : colors.cell,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: EdgeInsets.all(unit * .06),
        child: here || cell == board.end || passed
            ? Icon(
                here
                    ? (rally ? Icons.directions_car : Icons.place)
                    : cell == board.end
                    ? Icons.flag_rounded
                    : Icons.check,
                size: (unit * .5).clamp(12.0, 24.0),
                color: here
                    ? colors.onStrong
                    : cell == board.end
                    ? colors.highlight
                    : colors.correct,
              )
            : Text(
                '${gate + 1}',
                style: TextStyle(
                  color: colors.onCell,
                  fontWeight: FontWeight.w800,
                  fontSize: (unit * .34).clamp(10.0, 18.0),
                ),
              ),
      ),
    );
  }
}

class _RouteTrace extends CustomPainter {
  const _RouteTrace(this.points, this.ink, this.paper, this.unit);
  final List<Offset> points;
  final Color ink, paper;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = unit * .13
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      canvas.drawLine(points[i - 1], points[i], stroke);
    }
    canvas.drawCircle(points.first, unit * .12, stroke);
    canvas.drawCircle(points.first, unit * .055, Paint()..color = paper);
  }

  @override
  bool shouldRepaint(_RouteTrace oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.ink != ink ||
      oldDelegate.paper != paper ||
      oldDelegate.unit != unit;
}

NativeSpatialLesson _hexRouteLesson(HexRouteMode mode) {
  const cycle = (
    width: 5,
    height: 3,
    target: 8,
    walls: <int>{},
    start: -1,
    end: -1,
    gates: <int>[],
  );
  const race = (
    width: 6,
    height: 5,
    target: 5,
    walls: <int>{},
    start: 0,
    end: 29,
    gates: [4, 23],
  );
  final rally = mode == HexRouteMode.rally;
  final board = rally ? race : cycle;
  final puzzle = HexRoutePuzzle(mode, board);
  HexStep go(HexStep step, int cell) =>
      puzzle.options(step).firstWhere((next) => next.cell == cell);
  final start = puzzle.start(0);
  final first = go(start, rally ? 2 : 1);
  final second = go(first, rally ? 5 : 11);
  SpatialLessonFrame frame(String explanation, List<HexStep> history) => (
    explanation: explanation,
    field: (context, side) {
      final step = history.last;
      final unit = (side - 10) / (board.width + (board.height - 1) / 2);
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (rally) Text('${L.t('petSkillSpeed')} ${step.speed}'),
            _hexRouteField(
              context,
              board,
              unit,
              step,
              {},
              rally,
              trail: puzzle.trace(history),
            ),
          ],
        ),
      );
    },
  );
  return NativeSpatialLesson(
    rally
        ? [
            frame(L.t('spatialHexRallyLessonStraight'), [start, first, second]),
            frame(L.t('spatialHexRallyLessonTurn'), [
              start,
              first,
              second,
              go(second, 23),
            ]),
          ]
        : [
            frame(L.t('spatialHexCycleLessonOne'), [start, first]),
            frame(L.t('spatialHexCycleLessonTwo'), [start, first, second]),
          ],
  );
}

class HexRouteScreen extends StatefulWidget {
  const HexRouteScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final HexRouteMode mode;

  @override
  State<HexRouteScreen> createState() => _HexRouteScreenState();
}

class _HexRouteScreenState extends State<HexRouteScreen> {
  bool get _rally => widget.mode == HexRouteMode.rally;
  String get _title => L.t(_rally ? 'navigatorHexRally' : 'navigatorHexCycle');
  String get _ruleKey =>
      _rally ? 'navigatorHexRallyRules' : 'navigatorHexCycleRules';
  List<HexBoard> get _boards => _rally ? hexRallyBoards : hexCycleBoards;
  late final _ladder = LevelLadder(
    gameId: _rally ? hexRallyLevelKey : hexCycleLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _steps = <HexStep>[];
  int? _index;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  HexRoutePuzzle get _puzzle => HexRoutePuzzle(widget.mode, _boards[_index!]);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _steps.clear();
      if (_rally) _steps.add(_puzzle.start(_puzzle.board.start));
      _settled = false;
    });
  }

  Future<void> _play(HexStep step) async {
    if (_steps.isNotEmpty && _puzzle.won(_steps.last)) return;
    setState(() => _steps.add(step));
    if (!_puzzle.won(step)) {
      if (_rally && _puzzle.finished(step)) {
        await _completion.rejectBoard();
      } else {
        _completion.editAccepted();
      }
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t(_ruleKey),
    prepare: (level) => _start(level - 1),
    nativeLesson: () => _hexRouteLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final step = _steps.lastOrNull;
    final won = step != null && _puzzle.won(step);
    return GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleKey: _ruleKey),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (!ready) return const Center(child: CircularProgressIndicator());
        final puzzle = _puzzle;
        final board = puzzle.board;

        final options = <int, HexStep>{};
        if (step == null) {
          for (var cell = 0; cell < board.width * board.height; cell++) {
            if (!board.walls.contains(cell)) options[cell] = puzzle.start(cell);
          }
        } else if (!won) {
          for (final next in puzzle.options(step)) {
            options.putIfAbsent(next.cell, () => next);
          }
        }
        final score = _rally ? step?.moves ?? 0 : step?.visited.length ?? 0;
        return LayoutBuilder(
          builder: (context, constraints) {
            const rowSpacing = .87;
            final columns = board.width + (board.height - 1) / 2;
            final rows = 1 + (board.height - 1) * rowSpacing;
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / columns,
                (height - 205) / rows,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(L.t(_ruleKey), textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_rally ? L.t('trafficJamMoves') : L.t('navigatorHexCells')} '
                    '$score/${board.target} · ${L.t('level')} ${_index! + 1}/${_boards.length}',
                  ),
                  Visibility(
                    visible: step != null && !won,
                    maintainState: true,
                    maintainAnimation: true,
                    maintainSize: true,
                    child: Text(
                      step == null
                          ? ' '
                          : _rally && puzzle.finished(step)
                          ? L.t('navigatorHexRallyTooSlow')
                          : options.isEmpty
                          ? L.t('navigatorJumpSumsDeadEnd')
                          : _rally
                          ? '${L.t('petSkillSpeed')} ${step.speed} · ${step.gates}/${board.gates.length}'
                          : '${L.t('navigatorJumpSumsNext')} ${step.moves % 3 + 1}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _hexRouteField(
                    context,
                    board,
                    unit,
                    step,
                    options,
                    _rally,
                    trail: puzzle.trace(_steps),
                    onPlay: _play,
                  ),
                ],
              ),
            );
          },
        );
      },
      auxRow: ready
          ? AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _steps.length <= (_rally ? 1 : 0) || won
                      ? null
                      : () => setState(() => _steps.removeLast()),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(_index!),
                ),
              ],
            )
          : null,
    );
  }
}

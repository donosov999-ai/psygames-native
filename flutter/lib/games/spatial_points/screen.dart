import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../diogen/board_completion.dart';

const distancesRoute = '/games/spatial-distances';
const trianglesRoute = '/games/spatial-triangle-labels';
const distancesLevelKey = 'spatial_distances';
const trianglesLevelKey = 'spatial_triangle_labels';

enum PointPuzzleMode { distances, triangles }

typedef PointPuzzleBoard = ({
  int width,
  int height,
  List<int> points,
  Map<int, int> givens,
});

const distanceBoards = <PointPuzzleBoard>[
  (width: 4, height: 4, points: [1, 2, 7, 14], givens: {}),
  (width: 4, height: 4, points: [1, 6, 9, 10], givens: {}),
  (width: 5, height: 5, points: [0, 10, 14, 15, 24], givens: {}),
  (width: 5, height: 5, points: [2, 3, 6, 13, 24], givens: {}),
  (width: 6, height: 6, points: [3, 5, 9, 19, 20, 24], givens: {}),
  (width: 6, height: 6, points: [0, 3, 12, 19, 26, 31], givens: {}),
  (width: 7, height: 7, points: [15, 20, 25, 31, 34, 43, 44], givens: {}),
  (width: 7, height: 7, points: [0, 6, 8, 9, 25, 29, 32], givens: {}),
  (width: 8, height: 8, points: [15, 17, 21, 23, 29, 44, 51, 54], givens: {}),
  (
    width: 8,
    height: 8,
    points: [7, 16, 18, 23, 39, 43, 46, 51, 54],
    givens: {},
  ),
];

const triangleBoards = <PointPuzzleBoard>[
  (width: 3, height: 3, points: [0, 2, 3, 5, 6, 7], givens: {0: 1, 3: 2}),
  (width: 3, height: 3, points: [0, 4, 5, 6, 7, 8], givens: {0: 1, 4: 2}),
  (
    width: 4,
    height: 4,
    points: [1, 3, 5, 6, 7, 8, 10, 13, 14],
    givens: {3: 1, 5: 2, 1: 3},
  ),
  (
    width: 4,
    height: 4,
    points: [2, 3, 5, 6, 9, 10, 11, 13, 15],
    givens: {2: 1, 5: 2, 3: 3},
  ),
  (
    width: 4,
    height: 4,
    points: [1, 3, 5, 6, 9, 10, 12, 13, 15],
    givens: {3: 1, 1: 2, 9: 3},
  ),
  (
    width: 5,
    height: 5,
    points: [2, 3, 4, 7, 8, 11, 13, 16, 17, 19, 21, 24],
    givens: {2: 1, 11: 2, 4: 3, 8: 4},
  ),
  (
    width: 5,
    height: 5,
    points: [1, 3, 6, 7, 8, 9, 11, 12, 15, 16, 18, 22],
    givens: {11: 1, 3: 2, 1: 3, 12: 4},
  ),
  (
    width: 5,
    height: 5,
    points: [0, 2, 4, 5, 6, 11, 12, 14, 16, 17, 19, 21],
    givens: {4: 1, 0: 2, 11: 3, 5: 4},
  ),
  (
    width: 6,
    height: 6,
    points: [2, 4, 11, 12, 13, 16, 18, 19, 20, 22, 24, 25, 26, 33, 34],
    givens: {2: 1, 11: 2, 12: 3, 4: 4, 13: 5},
  ),
  (
    width: 6,
    height: 6,
    points: [2, 5, 6, 7, 8, 9, 12, 13, 15, 16, 19, 20, 25, 26, 31],
    givens: {2: 1, 9: 2, 5: 3, 6: 4, 20: 5},
  ),
];

int pointDistanceSquared(int width, int a, int b) {
  final dx = a % width - b % width;
  final dy = a ~/ width - b ~/ width;
  return dx * dx + dy * dy;
}

bool increasingPointRoute(PointPuzzleBoard board, List<int> route) {
  if (route.toSet().length != route.length ||
      !route.every(board.points.contains)) {
    return false;
  }
  var previous = 0;
  for (var i = 1; i < route.length; i++) {
    final current = pointDistanceSquared(board.width, route[i - 1], route[i]);
    if (current <= previous) return false;
    previous = current;
  }
  return true;
}

bool rightIsosceles(int width, List<int> points) {
  if (points.length != 3 || points.toSet().length != 3) return false;
  final distances = [
    pointDistanceSquared(width, points[0], points[1]),
    pointDistanceSquared(width, points[0], points[2]),
    pointDistanceSquared(width, points[1], points[2]),
  ]..sort();
  return distances[0] == distances[1] && distances[2] == 2 * distances[0];
}

bool correctTriangles(PointPuzzleBoard board, Map<int, int> labels) {
  if (labels.length != board.points.length ||
      !board.points.every(labels.containsKey)) {
    return false;
  }
  if (board.givens.entries.any((e) => labels[e.key] != e.value)) return false;
  for (var group = 1; group <= board.points.length ~/ 3; group++) {
    final points = [
      for (final label in labels.entries)
        if (label.value == group) label.key,
    ];
    if (!rightIsosceles(board.width, points)) return false;
  }
  return true;
}

class PointPuzzleScreen extends StatefulWidget {
  const PointPuzzleScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final PointPuzzleMode mode;

  @override
  State<PointPuzzleScreen> createState() => _PointPuzzleScreenState();
}

class _PointPuzzleScreenState extends State<PointPuzzleScreen> {
  bool get _triangle => widget.mode == PointPuzzleMode.triangles;
  List<PointPuzzleBoard> get _boards =>
      _triangle ? triangleBoards : distanceBoards;
  late final _ladder = LevelLadder(
    gameId: _triangle ? trianglesLevelKey : distancesLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _route = <int>[];
  final _history = <(int, int?)>[];
  late Map<int, int> _labels;
  int? _index;
  int _mark = 1;
  PointPuzzleBoard get _board => _boards[_index!];
  bool get _won => _triangle
      ? correctTriangles(_board, _labels)
      : _route.length == _board.points.length &&
            increasingPointRoute(_board, _route);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = level;
      _route.clear();
      _history.clear();
      _labels = Map.of(_board.givens);
      _mark = 1;
    });
  }

  bool _canPick(int cell) =>
      !_won &&
      (_triangle
          ? !_board.givens.containsKey(cell)
          : increasingPointRoute(_board, [..._route, cell]));

  Future<void> _pick(int cell) async {
    if (!_canPick(cell)) return;
    setState(() {
      if (_triangle) {
        _history.add((cell, _labels[cell]));
        if (_labels[cell] == _mark) {
          _labels.remove(cell);
        } else {
          _labels[cell] = _mark;
        }
      } else {
        _route.add(cell);
      }
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_ladder.level - 1);
    } else {
      setState(() {});
    }
  }

  void _undo() {
    setState(() {
      if (!_triangle) {
        _route.removeLast();
        return;
      }
      final (cell, previous) = _history.removeLast();
      if (previous == null) {
        _labels.remove(cell);
      } else {
        _labels[cell] = previous;
      }
    });
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _triangle
        ? L.t('spatialPointTrianglesRules')
        : L.t('spatialPointDistancesRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _triangle ? _triangleLesson : _distanceLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final won = index != null && _won;
    return GameShell(
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      title: _triangle
          ? L.t('spatialPointTriangles')
          : L.t('spatialPointDistances'),
      toolbar: won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        return LayoutBuilder(
          builder: (context, constraints) {
            final step = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 155) / board.height,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      _triangle
                          ? L.t('spatialPointTrianglesRules')
                          : L.t('spatialPointDistancesRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  PointPuzzleField(
                    board: board,
                    cellSize: step,
                    triangle: _triangle,
                    route: _route,
                    labels: _labels,
                    canPick: _canPick,
                    onPick: _pick,
                  ),
                  if (_triangle)
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 3,
                      children: [
                        for (
                          var group = 1;
                          group <= board.points.length ~/ 3;
                          group++
                        )
                          ChoiceChip(
                            key: ValueKey('spatial-point-label-$group'),
                            label: Text('$group'),
                            selected: _mark == group,
                            onSelected: won
                                ? null
                                : (_) => setState(() => _mark = group),
                          ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${index + 1}/${_boards.length} · '
                    '${_triangle ? _labels.length : _route.length}/${board.points.length}',
                  ),
                ],
              ),
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed:
                      won || (_triangle ? _history.isEmpty : _route.isEmpty)
                      ? null
                      : _undo,
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class PointPuzzleField extends StatelessWidget {
  const PointPuzzleField({
    super.key,
    required this.board,
    required this.cellSize,
    required this.triangle,
    this.route = const [],
    this.labels = const {},
    this.outline = const [],
    this.focus = const {},
    this.canPick,
    this.onPick,
  });

  final PointPuzzleBoard board;
  final double cellSize;
  final bool triangle;
  final List<int> route, outline;
  final Map<int, int> labels;
  final Set<int> focus;
  final bool Function(int)? canPick;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final line = triangle ? outline : route;
    return SizedBox(
      width: cellSize * board.width,
      height: cellSize * board.height,
      child: CustomPaint(
        foregroundPainter: line.length < 2
            ? null
            : _RouteLines(
                List.of(line),
                board.width,
                cellSize,
                theme.primary.withValues(alpha: .55),
              ),
        child: GridView.builder(
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: board.width,
          ),
          itemCount: board.width * board.height,
          itemBuilder: (context, cell) {
            if (!board.points.contains(cell)) return const SizedBox.shrink();
            final order = route.indexOf(cell);
            final label = triangle
                ? labels[cell]
                : order < 0
                ? null
                : order + 1;
            final picked = focus.contains(cell);
            final enabled = canPick?.call(cell) ?? false;
            return Padding(
              padding: const EdgeInsets.all(2),
              child: OutlinedButton(
                key: ValueKey('spatial-point-$cell'),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  side: picked
                      ? BorderSide(width: 3, color: theme.tertiary)
                      : null,
                  backgroundColor: theme.surface,
                  disabledBackgroundColor: label != null
                      ? theme.primaryContainer
                      : theme.surfaceContainerHighest,
                  disabledForegroundColor: theme.onPrimaryContainer,
                  shape: const CircleBorder(),
                ),
                onPressed: enabled && onPick != null
                    ? () => onPick!(cell)
                    : null,
                child: Text(label?.toString() ?? '·'),
              ),
            );
          },
        ),
      ),
    );
  }
}

NativeSpatialLesson _distanceLesson() {
  const board = (
    width: 4,
    height: 4,
    points: [0, 1, 3, 15],
    givens: <int, int>{},
  );
  SpatialLessonFrame frame(
    String explanation,
    List<int> route,
    Set<int> focus,
  ) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: PointPuzzleField(
        board: board,
        cellSize: side / 4,
        triangle: false,
        route: route,
        focus: focus,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialDistanceLessonStart'), [0, 1], {0, 1}),
    frame(L.t('spatialDistanceLessonExtend'), [0, 1, 3], {1, 3}),
    frame(L.t('spatialDistanceLessonFinish'), [0, 1, 3, 15], {3, 15}),
  ]);
}

NativeSpatialLesson _triangleLesson() {
  const board = (width: 3, height: 3, points: [0, 2, 6], givens: {0: 1, 2: 1});
  return NativeSpatialLesson([
    (
      explanation: L.t('spatialTriangleLessonCorner'),
      field: (_, side) => Center(
        child: PointPuzzleField(
          board: board,
          cellSize: side / 3,
          triangle: true,
          labels: board.givens,
          focus: const {0, 6},
        ),
      ),
    ),
    (
      explanation: L.t('spatialTriangleLessonGroup'),
      field: (_, side) => Center(
        child: PointPuzzleField(
          board: board,
          cellSize: side / 3,
          triangle: true,
          labels: const {0: 1, 2: 1, 6: 1},
          outline: const [0, 2, 6, 0],
          focus: const {0, 2, 6},
        ),
      ),
    ),
  ]);
}

class _RouteLines extends CustomPainter {
  const _RouteLines(this.cells, this.width, this.step, this.color);
  final List<int> cells;
  final int width;
  final double step;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var i = 1; i < cells.length; i++) {
      Offset point(int cell) =>
          Offset((cell % width + .5) * step, (cell ~/ width + .5) * step);
      final a = point(cells[i - 1]), b = point(cells[i]);
      final fraction = .3 * step / (b - a).distance;
      canvas.drawLine(
        Offset.lerp(a, b, fraction)!,
        Offset.lerp(b, a, fraction)!,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RouteLines old) =>
      old.cells != cells || old.step != step || old.color != color;
}

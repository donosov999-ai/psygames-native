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
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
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
  bool _settled = false;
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
      _settled = false;
    });
  }

  bool _canPick(int cell) =>
      !_won &&
      (_triangle
          ? !_board.givens.containsKey(cell)
          : increasingPointRoute(_board, [..._route, cell]));

  String get _ruleKey =>
      _triangle ? 'spatialPointTrianglesRules' : 'spatialPointDistancesRules';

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
      _start(_completion.playingLevel - 1);
    } else {
      setState(() => _settled = true);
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
    _completion.editAccepted();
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
    route: _triangle ? trianglesRoute : distancesRoute,
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _triangle ? _triangleLesson : _distanceLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final won = index != null && _won;
    final title = _triangle
        ? L.t('spatialPointTriangles')
        : L.t('spatialPointDistances');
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
      title: title,
      onRules: () => showGameRules(context, title: title, ruleKey: _ruleKey),
      toolbar: won ? _completion.guestResult(context) : null,
      hud: [
        if (index != null) ...[
          spatialLevelHud(index, _boards.length),
          HudItem(
            label: L.t('spatialPointMarked'),
            value:
                '${_triangle ? _labels.length : _route.length}/${_board.points.length}',
            widthSample: '${_board.points.length}/${_board.points.length}',
            icon: Icons.adjust_rounded,
          ),
        ],
      ],
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final roles = GamePlaySurface.boardOf(context);
        final available = board.points.where(_canPick).toSet();
        final hasWrongGroup =
            _triangle &&
            {for (final tag in _labels.values) tag}.any((tag) {
              final marked = _labels.entries
                  .where((e) => e.value == tag)
                  .map((e) => e.key)
                  .toList();
              return marked.length >= 3 && !rightIsosceles(board.width, marked);
            });
        final hint = _triangle
            ? hasWrongGroup
                  ? L.t('spatialTriangleAdjust')
                  : L.t('spatialTrianglePlace')
            : _route.isEmpty
            ? L.t('spatialDistanceStart')
            : available.isEmpty && !won
            ? L.t('spatialPointDeadEnd')
            : L.t('spatialDistanceNext');
        return LayoutBuilder(
          builder: (context, constraints) {
            final step = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 20) / board.width,
                (height - (_triangle ? 156 : 64)) / board.height,
              ),
            );
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PointPuzzleField(
                      board: board,
                      cellSize: step,
                      triangle: _triangle,
                      route: _route,
                      labels: _labels,
                      activeGroup: _triangle ? _mark : null,
                      canPick: available.contains,
                      onPick: _pick,
                    ),
                    if (_triangle) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 3,
                        children: [
                          for (
                            var group = 1;
                            group <= board.points.length ~/ 3;
                            group++
                          )
                            _tagChoice(board, roles, group, won),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(hint, textAlign: TextAlign.center),
                    ),
                  ],
                ),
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
                  key: const Key('spatial-point-undo'),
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
                  onPressed: won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }

  Widget _tagChoice(
    PointPuzzleBoard board,
    GameColors roles,
    int group,
    bool won,
  ) {
    final points = _labels.entries
        .where((e) => e.value == group)
        .map((e) => e.key)
        .toList();
    final wrong = points.length >= 3 && !rightIsosceles(board.width, points);
    final ink = wrong ? roles.wrong : _tagInk(roles, group);
    return ChoiceChip(
      key: ValueKey('spatial-point-label-$group'),
      label: Text(
        '$group · ${points.length}/3',
        style: TextStyle(color: roles.onCell),
      ),
      selected: _mark == group,
      selectedColor: Color.alphaBlend(ink.withValues(alpha: .24), roles.cell),
      backgroundColor: roles.cell,
      side: BorderSide(
        color: _mark == group || wrong ? ink : roles.boardLine,
        width: _mark == group ? 1.8 : 1,
      ),
      onSelected: won ? null : (_) => setState(() => _mark = group),
    );
  }
}

Color _tagInk(GameColors roles, int tag) => [
  roles.link,
  roles.highlight,
  roles.correct,
  roles.notesInk,
  roles.warning,
][(tag - 1) % 5];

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
    this.activeGroup,
    this.canPick,
    this.onPick,
  });

  final PointPuzzleBoard board;
  final double cellSize;
  final bool triangle;
  final List<int> route, outline;
  final Map<int, int> labels;
  final Set<int> focus;
  final int? activeGroup;
  final bool Function(int)? canPick;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    if (cellSize <= 0) return const SizedBox.shrink();
    final roles = GamePlaySurface.boardOf(context);
    return SizedBox(
      width: cellSize * board.width,
      height: cellSize * board.height,
      child: CustomPaint(
        painter: _PointDiagram(
          board,
          cellSize,
          roles,
          triangle,
          List.of(route),
          Map.of(labels),
          List.of(outline),
          activeGroup,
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
            final last = !triangle && order >= 0 && order == route.length - 1;
            final locked = triangle && board.givens.containsKey(cell);
            final active = triangle && label != null && label == activeGroup;
            final accent = triangle && label != null
                ? _tagInk(roles, label)
                : roles.link;
            final edge = picked
                ? roles.hint
                : label != null
                ? accent
                : enabled
                ? roles.link
                : roles.boardLine;
            final fill = last
                ? roles.link
                : active || label != null
                ? Color.alphaBlend(
                    accent.withValues(alpha: active ? .25 : .14),
                    roles.cell,
                  )
                : roles.cell;
            final ink = last ? roles.onStrong : roles.onCell;
            final diameter = (cellSize * .73).clamp(0.0, 67.0);
            return Center(
              child: SizedBox.square(
                dimension: diameter,
                child: OutlinedButton(
                  key: ValueKey('spatial-point-$cell'),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    side: BorderSide(
                      width: picked || active || enabled ? 2 : 1,
                      color: edge,
                    ),
                    backgroundColor: fill,
                    disabledBackgroundColor: fill,
                    foregroundColor: ink,
                    disabledForegroundColor: ink,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const CircleBorder(),
                  ),
                  onPressed: enabled && onPick != null
                      ? () => onPick!(cell)
                      : null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: label == null
                            ? Icon(
                                Icons.circle,
                                size: diameter * (enabled ? .20 : .13),
                                color: enabled ? roles.link : roles.notesInk,
                              )
                            : Text(
                                '$label',
                                style: TextStyle(
                                  fontSize: diameter * .43,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                      if (locked)
                        PositionedDirectional(
                          top: diameter * .12,
                          end: diameter * .14,
                          child: Icon(
                            Icons.lock_rounded,
                            size: diameter * .19,
                            semanticLabel: L.t('spatialPointFixed'),
                          ),
                        ),
                    ],
                  ),
                ),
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

class _PointDiagram extends CustomPainter {
  const _PointDiagram(
    this.board,
    this.step,
    this.roles,
    this.triangle,
    this.route,
    this.labels,
    this.outline,
    this.active,
  );
  final PointPuzzleBoard board;
  final double step;
  final GameColors roles;
  final bool triangle;
  final List<int> route, outline;
  final Map<int, int> labels;
  final int? active;

  Offset _point(int cell) => Offset(
    (cell % board.width + .5) * step,
    (cell ~/ board.width + .5) * step,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final panel = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(.7),
      const Radius.circular(14),
    );
    canvas.drawRRect(panel, Paint()..color = roles.cell);
    canvas.drawRRect(
      panel,
      Paint()
        ..color = roles.boardLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    final grid = Paint()..color = roles.boardLineStrong.withValues(alpha: .28);
    for (var c = 0; c < board.width * board.height; c++) {
      canvas.drawCircle(_point(c), (step * .023).clamp(1, 2), grid);
    }
    if (!triangle) {
      for (var i = 1; i < route.length; i++) {
        final a = _point(route[i - 1]), b = _point(route[i]);
        final latest = i == route.length - 1;
        final pen = Paint()
          ..color = roles.link.withValues(alpha: latest ? 1 : .58)
          ..strokeWidth = (step * (latest ? .054 : .034)).clamp(1.5, 4.5)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(a, b, pen);
        final d = (b - a) / (b - a).distance, center = (a + b) / 2;
        final perpendicular = Offset(-d.dy, d.dx);
        final back = center - d * (step * .10);
        for (final sign in [-1, 1]) {
          canvas.drawLine(
            center + d * (step * .055),
            back + perpendicular * (step * .083 * sign),
            pen,
          );
        }
      }
      return;
    }

    final groups = <int, List<int>>{};
    for (final entry in labels.entries) {
      groups.putIfAbsent(entry.value, () => []).add(entry.key);
    }
    for (final entry in groups.entries) {
      final group = entry.key, cells = entry.value;
      if (cells.length < 2) continue;
      final points = cells.map(_point).toList();
      final valid = rightIsosceles(board.width, cells);
      final wrong = cells.length >= 3 && !valid;
      final ink = wrong ? roles.wrong : _tagInk(roles, group);
      final path = Path()..addPolygon(points, cells.length >= 3);
      final stroke = Paint()
        ..color = ink.withValues(alpha: group == active || wrong ? .95 : .62)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (step * .036).clamp(1.6, 3.6);
      if (valid) {
        canvas.drawPath(path, Paint()..color = ink.withValues(alpha: .10));
        canvas.drawPath(path, stroke);
        _rightAngle(canvas, points, stroke);
      } else {
        for (final metric in path.computeMetrics()) {
          final interval = (step * .17).clamp(4.5, 13);
          for (var x = 0.0; x < metric.length; x += interval) {
            canvas.drawPath(
              metric.extractPath(
                x,
                math.min(x + interval * .62, metric.length),
              ),
              stroke,
            );
          }
        }
      }
    }
    if (outline.isNotEmpty && groups.isEmpty) {
      canvas.drawPath(
        Path()..addPolygon(outline.map(_point).toList(), false),
        Paint()
          ..color = roles.link
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _rightAngle(Canvas canvas, List<Offset> points, Paint stroke) {
    for (var i = 0; i < points.length; i++) {
      final o = points[i],
          u = points[(i + 1) % 3] - o,
          v = points[(i + 2) % 3] - o;
      if ((u.dx * v.dx + u.dy * v.dy).abs() > .01) continue;
      final d = math.min(step * .43, math.min(u.distance, v.distance) * .46);
      final a = u / u.distance * d, b = v / v.distance * d;
      canvas.drawLine(o + a, o + a + b, stroke);
      canvas.drawLine(o + a + b, o + b, stroke);
      break;
    }
  }

  @override
  bool shouldRepaint(_PointDiagram old) =>
      old.board != board ||
      old.step != step ||
      old.roles != roles ||
      old.route != route ||
      old.labels != labels ||
      old.outline != outline ||
      old.active != active ||
      old.triangle != triangle;
}

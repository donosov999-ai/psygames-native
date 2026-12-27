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

const pyramidRoute = '/games/spatial-pyramid';
const pyramidLevelKey = 'spatial_pyramid';
typedef Bead = (int, int, int);
typedef Rod = (int, int);
typedef PyramidBoard = ({List<Bead> beads, List<int> degrees, List<int> sums});

const pyramidBoards = <PyramidBoard>[
  (
    beads: [(-4, -2, 0), (4, -2, 0), (0, 4, 0), (0, 0, 1)],
    degrees: [3, -1, -1, 2],
    sums: [10],
  ),
  (
    beads: [(-4, -2, 0), (4, -2, 0), (0, 4, 0), (1, -1, 1)],
    degrees: [-1, 3, 2, 2],
    sums: [10],
  ),
  (
    beads: [
      (-8, -4, 0),
      (8, -4, 0),
      (0, 8, 0),
      (-4, -2, 1),
      (4, -2, 1),
      (0, 4, 1),
      (0, 0, 2),
    ],
    degrees: [3, 4, 3, -1, 4, 5, 2],
    sums: [24, 16],
  ),
  (
    beads: [
      (-8, -4, 0),
      (8, -4, 0),
      (0, 8, 0),
      (-3, -3, 1),
      (5, -3, 1),
      (1, 3, 1),
      (2, -2, 2),
    ],
    degrees: [-1, 2, 5, 3, 5, -1, 3],
    sums: [21, 15],
  ),
  (
    beads: [
      (-8, -4, 0),
      (8, -4, 0),
      (0, 8, 0),
      (-4, -2, 1),
      (4, -2, 1),
      (0, 4, 1),
      (0, 0, 2),
    ],
    degrees: [-1, -1, 3, 4, 5, -1, -1],
    sums: [21, 17],
  ),
  (
    beads: [
      (-12, -6, 0),
      (12, -6, 0),
      (0, 12, 0),
      (-7, -5, 1),
      (9, -5, 1),
      (1, 7, 1),
      (-2, -4, 2),
      (6, -4, 2),
      (2, 2, 2),
      (3, -3, 3),
    ],
    degrees: [2, 4, 4, 5, 4, -1, 6, -1, 4, 2],
    sums: [26, 30, 16],
  ),
  (
    beads: [
      (-12, -6, 0),
      (12, -6, 0),
      (0, 12, 0),
      (-8, -4, 1),
      (8, -4, 1),
      (0, 8, 1),
      (-4, -2, 2),
      (4, -2, 2),
      (0, 4, 2),
      (0, 0, 3),
    ],
    degrees: [-1, 2, 5, 6, 3, 5, 3, 6, 5, 2],
    sums: [22, 28, 16],
  ),
  (
    beads: [
      (-12, -6, 0),
      (12, -6, 0),
      (0, 12, 0),
      (-7, -5, 1),
      (9, -5, 1),
      (1, 7, 1),
      (-2, -4, 2),
      (6, -4, 2),
      (2, 2, 2),
      (3, -3, 3),
    ],
    degrees: [2, 3, 4, -1, 5, 5, 4, 4, 3, 2],
    sums: [25, 27, 13],
  ),
  (
    beads: [
      (-12, -6, 0),
      (12, -6, 0),
      (0, 12, 0),
      (-8, -4, 1),
      (8, -4, 1),
      (0, 8, 1),
      (-4, -2, 2),
      (4, -2, 2),
      (0, 4, 2),
      (0, 0, 3),
    ],
    degrees: [2, 2, 4, 8, 4, 3, 3, 5, 4, 3],
    sums: [23, 27, 15],
  ),
  (
    beads: [
      (-12, -6, 0),
      (12, -6, 0),
      (0, 12, 0),
      (-7, -5, 1),
      (9, -5, 1),
      (1, 7, 1),
      (-2, -4, 2),
      (6, -4, 2),
      (2, 2, 2),
      (3, -3, 3),
    ],
    degrees: [2, 3, -1, 5, 5, 5, -1, 4, 4, -1],
    sums: [24, 29, 16],
  ),
];

Bead _subtract(Bead a, Bead b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
int _dot(Bead a, Bead b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
Bead _cross(Bead a, Bead b) => (
  a.$2 * b.$3 - a.$3 * b.$2,
  a.$3 * b.$1 - a.$1 * b.$3,
  a.$1 * b.$2 - a.$2 * b.$1,
);

bool rodsCross(Bead a, Bead b, Bead c, Bead d) {
  final u = _subtract(b, a), v = _subtract(d, c), offset = _subtract(c, a);
  final normal = _cross(u, v);
  final square = _dot(normal, normal);
  if (square == 0) {
    if (_cross(u, offset) != (0, 0, 0)) return false;
    int axis(Bead p) => u.$1 != 0
        ? p.$1
        : u.$2 != 0
        ? p.$2
        : p.$3;
    final low = math.max(
      math.min(axis(a), axis(b)),
      math.min(axis(c), axis(d)),
    );
    final high = math.min(
      math.max(axis(a), axis(b)),
      math.max(axis(c), axis(d)),
    );
    return low < high || low == high && !{a, b}.any({c, d}.contains);
  }
  if (_dot(offset, normal) != 0) return false;
  final t = _dot(_cross(offset, v), normal),
      s = _dot(_cross(offset, u), normal);
  return t >= 0 &&
      t <= square &&
      s >= 0 &&
      s <= square &&
      !((t == 0 || t == square) && (s == 0 || s == square));
}

Rod pyramidRod(int a, int b) => (math.min(a, b), math.max(a, b));

bool allowedRod(PyramidBoard board, Set<Rod> rods, Rod rod) {
  final (a, b) = rod;
  if (a < 0 || b >= board.beads.length || a >= b || rods.contains(rod)) {
    return false;
  }
  final start = board.beads[a], end = board.beads[b];
  if ((start.$3 - end.$3).abs() > 1) return false;
  for (final point in board.beads) {
    if (point == start || point == end) continue;
    if (_cross(_subtract(point, start), _subtract(end, start)) == (0, 0, 0) &&
        _dot(_subtract(point, start), _subtract(point, end)) < 0) {
      return false;
    }
  }
  return !rods.any(
    (old) => rodsCross(start, end, board.beads[old.$1], board.beads[old.$2]),
  );
}

List<int> rodDegrees(PyramidBoard board, Set<Rod> rods) {
  final degrees = List<int>.filled(board.beads.length, 0);
  for (final (a, b) in rods) {
    degrees[a]++;
    degrees[b]++;
  }
  return degrees;
}

int pairDegrees(PyramidBoard board, List<int> degrees, int layer) => [
  for (final (i, bean) in board.beads.indexed)
    if (bean.$3 == layer || bean.$3 == layer + 1) degrees[i],
].fold(0, (a, b) => a + b);

bool pyramidSolved(PyramidBoard board, Set<Rod> rods) {
  final seen = <Rod>{};
  for (final rod in rods) {
    if (!allowedRod(board, seen, rod)) return false;
    seen.add(rod);
  }
  final degrees = rodDegrees(board, rods);
  for (final (i, clue) in board.degrees.indexed) {
    if (clue >= 0 && degrees[i] != clue) return false;
  }
  for (final (i, clue) in board.sums.indexed) {
    if (pairDegrees(board, degrees, i) != clue) return false;
  }
  return true;
}

class PyramidScreen extends StatefulWidget {
  const PyramidScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<PyramidScreen> createState() => _PyramidScreenState();
}

class _PyramidScreenState extends State<PyramidScreen> {
  late final _ladder = LevelLadder(
    gameId: pyramidLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: pyramidBoards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _rods = <Rod>{};
  final _history = <Rod>[];
  int? _index;
  int? _point;
  bool _side = false;
  bool _wrong = false;
  bool _won = false;
  PyramidBoard get _board => pyramidBoards[_index!];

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
      _point = null;
      _rods.clear();
      _history.clear();
      _side = false;
      _wrong = false;
      _won = false;
    });
  }

  void _pick(int bead) {
    final point = _point;
    setState(() {
      _point = point == bead ? null : bead;
      _wrong = false;
      if (point == null || point == bead) return;
      final edge = pyramidRod(point, bead);
      if (_rods.remove(edge)) {
        _history.add(edge);
        return;
      }
      if (allowedRod(_board, _rods, edge)) {
        _rods.add(edge);
        _history.add(edge);
      } else {
        _wrong = true;
      }
    });
    if (point != null && point != bead && !_wrong) {
      _completion.editAccepted();
    }
  }

  Future<void> _check() async {
    if (_won || _completion.checking) return;
    setState(() {
      _won = pyramidSolved(_board, _rods);
      _wrong = !_won;
    });
    if (!_won) {
      await _completion.rejectBoard();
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

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialPyramidRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _pyramidLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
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
      title: L.t('spatialPyramid'),
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final degrees = rodDegrees(board, _rods);
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - 8;
            final canvasHeight = math.max(0.0, height - 205);
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        L.t('spatialPyramidRules'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (layer, goal) in board.sums.indexed)
                          Text(
                            '${layer + 1}+${layer + 2}: ${pairDegrees(board, degrees, layer)}/$goal',
                          ),
                      ],
                    ),
                    PyramidField(
                      board: board,
                      rods: _rods,
                      sideView: _side,
                      width: width,
                      height: canvasHeight,
                      selected: _point,
                      onTap: _won ? null : _pick,
                    ),
                    Text(
                      '${L.t('level')} ${index + 1}/${pyramidBoards.length}',
                    ),
                    if (_wrong) Text(L.t('spatialPyramidInvalid')),
                    if (!_won)
                      FilledButton(
                        key: const ValueKey('pyramid-check'),
                        onPressed: _check,
                        child: Text(L.t('spatialPuzzleCheck')),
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
                  icon: Icons.threed_rotation,
                  label: L.t('spatialPyramidView'),
                  onPressed: () => setState(() => _side = !_side),
                ),
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty
                      ? null
                      : () => setState(() {
                          final edge = _history.removeLast();
                          if (!_rods.remove(edge)) _rods.add(edge);
                          _point = null;
                          _wrong = false;
                        }),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class PyramidField extends StatelessWidget {
  const PyramidField({
    super.key,
    required this.board,
    required this.rods,
    required this.width,
    required this.height,
    this.sideView = false,
    this.selected,
    this.onTap,
  });

  final PyramidBoard board;
  final Set<Rod> rods;
  final double width, height;
  final bool sideView;
  final int? selected;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final coords = [
      for (final (x, y, z) in board.beads)
        Offset(
          (sideView ? y + x * .27 : x + y * .27).toDouble(),
          -z * 6 + (sideView ? x : y) * .42,
        ),
    ];
    final minX = coords.map((p) => p.dx).reduce(math.min);
    final maxX = coords.map((p) => p.dx).reduce(math.max);
    final minY = coords.map((p) => p.dy).reduce(math.min);
    final maxY = coords.map((p) => p.dy).reduce(math.max);
    final node = math.max(0.0, math.min(42.0, math.min(width, height)));
    final positions = [
      for (final p in coords)
        Offset(
          node / 2 +
              (p.dx - minX) * (width - node) / math.max(.001, maxX - minX),
          node / 2 +
              (p.dy - minY) * (height - node) / math.max(.001, maxY - minY),
        ),
    ];
    final degrees = rodDegrees(board, rods);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _RodPainter(positions, Set.of(rods), theme),
        child: Stack(
          children: [
            for (final (i, p) in positions.indexed)
              Positioned(
                left: p.dx - node / 2,
                top: p.dy - node / 2,
                width: node,
                height: node,
                child: OutlinedButton(
                  key: ValueKey('pyramid-bead-$i'),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    backgroundColor: selected == i
                        ? theme.primaryContainer
                        : theme.surface,
                    disabledBackgroundColor: selected == i
                        ? theme.tertiaryContainer
                        : theme.surface,
                    disabledForegroundColor: theme.onSurface,
                    side: selected == i
                        ? BorderSide(color: theme.tertiary, width: 2)
                        : null,
                  ),
                  onPressed: onTap == null ? null : () => onTap!(i),
                  child: Text(
                    '${degrees[i]}/${board.degrees[i] < 0 ? '?' : board.degrees[i]}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

NativeSpatialLesson _pyramidLesson() {
  const board = (
    beads: [(-4, -2, 0), (4, -2, 0), (0, 1, 1)],
    degrees: [1, 1, 2],
    sums: [4],
  );
  SpatialLessonFrame frame(String explanation, Set<Rod> rods) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: PyramidField(
        board: board,
        rods: rods,
        width: side * .85,
        height: side * .64,
        selected: 2,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialPyramidLessonFirst'), const {(0, 2)}),
    frame(L.t('spatialPyramidLessonSecond'), const {(0, 2), (1, 2)}),
  ]);
}

class _RodPainter extends CustomPainter {
  const _RodPainter(this.points, this.rods, this.theme);
  final List<Offset> points;
  final Set<Rod> rods;
  final ColorScheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = theme.primary
      ..strokeWidth = 3;
    for (final (a, b) in rods) {
      canvas.drawLine(points[a], points[b], paint);
    }
  }

  @override
  bool shouldRepaint(_RodPainter old) =>
      old.points != points || old.rods != rods || old.theme != theme;
}

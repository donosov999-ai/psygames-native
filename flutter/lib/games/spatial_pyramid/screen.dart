import 'dart:async';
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
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  final _rods = <Rod>{};
  final _history = <Rod>[];
  int? _index;
  int? _point;
  bool _side = false;
  Rod? _blocked;
  bool _won = false;
  bool _settled = false;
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
      _blocked = null;
      _won = _settled = false;
    });
  }

  void _pick(int bead) {
    if (_won) return;
    final point = _point;
    if (point == null || point == bead) {
      setState(() {
        _point = point == bead ? null : bead;
        _blocked = null;
      });
      return;
    }
    final edge = pyramidRod(point, bead);
    final removing = _rods.contains(edge);
    if (!removing && !allowedRod(_board, _rods, edge)) {
      setState(() => _blocked = edge);
      unawaited(_completion.rejectBoard());
      return;
    }
    setState(() {
      _blocked = null;
      _point = bead;
      if (removing) {
        _rods.remove(edge);
      } else {
        _rods.add(edge);
      }
      _history.add(edge);
    });
    _completion.editAccepted();
    if (pyramidSolved(_board, _rods)) unawaited(_finish());
  }

  void _undo() {
    if (_won || _history.isEmpty) return;
    setState(() {
      final edge = _history.removeLast();
      if (!_rods.remove(edge)) _rods.add(edge);
      _point = null;
      _blocked = null;
    });
    _completion.editAccepted();
  }

  Future<void> _finish() async {
    if (_won) return;
    setState(() => _won = true);
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_completion.playingLevel - 1);
    } else {
      setState(() => _settled = true);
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
    route: pyramidRoute,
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
      onRules: () => showGameRules(
        context,
        title: L.t('spatialPyramid'),
        ruleKey: 'spatialPyramidRules',
      ),
      hud: [
        if (index != null) ...[
          spatialLevelHud(index, pyramidBoards.length),
          HudItem(
            label: L.t('spatialPyramidRods'),
            value: '${_rods.length}',
            icon: Icons.polyline_outlined,
            widthSample: '88',
          ),
        ],
      ],
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final degrees = rodDegrees(board, _rods);
        final roles = GamePlaySurface.boardOf(context);
        final selected = _point;
        final options = <int>{
          if (selected != null && !_won)
            for (var i = 0; i < board.beads.length; i++)
              if (i != selected &&
                  (_rods.contains(pyramidRod(selected, i)) ||
                      allowedRod(board, _rods, pyramidRod(selected, i))))
                i,
        };
        final blocked = _blocked;
        final cue = blocked != null
            ? (board.beads[blocked.$1].$3 - board.beads[blocked.$2].$3).abs() >
                      1
                  ? L.t('spatialPyramidTierBlocked')
                  : L.t('spatialPyramidRodBlocked')
            : L.t('spatialPyramidConnect');
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = math.max(0.0, constraints.maxWidth - 20);
            final canvasHeight = math.max(
              0.0,
              math.min(width * .88, height - 105),
            );
            return CenteredGameField.list(
              children: [
                Text(L.t('spatialPyramidPairs')),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (layer, goal) in board.sums.indexed)
                      _sumChip(
                        roles,
                        layer,
                        pairDegrees(board, degrees, layer),
                        goal,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                PyramidField(
                  board: board,
                  rods: _rods,
                  sideView: _side,
                  width: width,
                  height: canvasHeight,
                  selected: _point,
                  available: options,
                  blocked: blocked,
                  onTap: _won ? null : _pick,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Text(
                    cue,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: blocked == null ? roles.onCell : roles.wrong,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('pyramid-view'),
                  icon: Icons.threed_rotation,
                  label: L.t('spatialPyramidView'),
                  onPressed: () => setState(() => _side = !_side),
                ),
                AuxAction(
                  key: const Key('pyramid-undo'),
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty ? null : _undo,
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }

  Widget _sumChip(GameColors roles, int layer, int count, int goal) {
    final ink = count == goal
        ? roles.correct
        : count > goal
        ? roles.wrong
        : roles.notesInk;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: roles.cellAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: count >= goal ? ink : roles.boardLine),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          '${layer + 1}+${layer + 2} · $count/$goal',
          key: ValueKey('pyramid-pair-$layer'),
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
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
    this.available = const {},
    this.blocked,
    this.onTap,
  });

  final PyramidBoard board;
  final Set<Rod> rods;
  final double width, height;
  final bool sideView;
  final int? selected;
  final Set<int> available;
  final Rod? blocked;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    if (width < 32 || height < 32) return const SizedBox.shrink();
    final roles = GamePlaySurface.boardOf(context);
    final levels = board.beads.map((p) => p.$3).reduce(math.max) + 1;
    final band = (height - 12) / levels;
    final node = math.min(46.0, math.min(width * .18, band * .70));
    final planeX = [for (final (x, y, _) in board.beads) x + y * .36];
    final minX = planeX.reduce(math.min), maxX = planeX.reduce(math.max);
    final zToRow = List.generate(levels, (z) => 6 + (levels - z - .5) * band);
    final columns = {
      for (var z = 0; z < levels; z++)
        z:
            ([
              for (final (i, p) in board.beads.indexed)
                if (p.$3 == z) i,
            ]..sort(
              (a, b) => board.beads[a].$2.compareTo(board.beads[b].$2) != 0
                  ? board.beads[a].$2.compareTo(board.beads[b].$2)
                  : board.beads[a].$1.compareTo(board.beads[b].$1),
            )),
    };
    final left = node / 2 + 29, usable = width - left - node / 2 - 12;
    final points = [
      for (final (i, bead) in board.beads.indexed)
        Offset(
          sideView
              ? left +
                    (columns[bead.$3]!.indexOf(i) + .5) *
                        usable /
                        columns[bead.$3]!.length
              : left +
                    (planeX[i] - minX) / math.max(.001, maxX - minX) * usable,
          zToRow[bead.$3] + (sideView ? 0 : bead.$2 / 12 * band * .44),
        ),
    ];
    final degrees = rodDegrees(board, rods);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _RodPainter(
          points,
          Set.of(rods),
          roles,
          columns,
          zToRow,
          sideView,
          blocked,
          selected,
          band,
        ),
        child: Stack(
          children: [
            for (var z = 0; z < levels; z++)
              PositionedDirectional(
                start: 8,
                top: zToRow[z] - 10,
                width: 20,
                height: 20,
                child: Center(
                  child: Text(
                    '${z + 1}',
                    style: TextStyle(
                      color: roles.notesInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            for (final (i, p) in points.indexed)
              Positioned(
                left: p.dx - node / 2,
                top: p.dy - node / 2,
                width: node,
                height: node,
                child: _bead(i, node, degrees[i], roles),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bead(int i, double node, int have, GameColors roles) {
    final goal = board.degrees[i], picked = selected == i;
    final possible = available.contains(i), extra = goal >= 0 && have > goal;
    final complete = goal >= 0 && have == goal;
    final edge = picked
        ? roles.hint
        : extra
        ? roles.wrong
        : possible
        ? roles.link
        : complete
        ? roles.correct
        : roles.boardLineStrong;
    final fill = Color.alphaBlend(
      edge.withValues(
        alpha: picked || complete || extra
            ? .22
            : possible
            ? .12
            : 0,
      ),
      roles.cell,
    );
    return OutlinedButton(
      key: ValueKey('pyramid-bead-$i'),
      onPressed: onTap == null ? null : () => onTap!(i),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const CircleBorder(),
        backgroundColor: fill,
        disabledBackgroundColor: fill,
        foregroundColor: roles.onCell,
        disabledForegroundColor: roles.onCell,
        side: BorderSide(
          color: edge,
          width: picked || extra || possible ? 2 : 1.3,
        ),
      ),
      child: DecoratedBox(
        key: ValueKey('pyramid-bead-face-$i'),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-.36, -.38),
            radius: .84,
            colors: [
              roles.cell,
              Color.lerp(
                fill,
                picked || possible ? roles.link : roles.reward,
                .26,
              )!,
              fill,
            ],
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$have/${goal < 0 ? '?' : goal}',
              style: TextStyle(
                fontSize: node * .34,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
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
  const _RodPainter(
    this.points,
    this.rods,
    this.roles,
    this.layers,
    this.rows,
    this.side,
    this.blocked,
    this.selected,
    this.band,
  );
  final List<Offset> points;
  final Set<Rod> rods;
  final GameColors roles;
  final Map<int, List<int>> layers;
  final List<double> rows;
  final bool side;
  final Rod? blocked;
  final int? selected;
  final double band;

  @override
  void paint(Canvas canvas, Size size) {
    final surface = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(.8),
      const Radius.circular(14),
    );
    canvas.drawRRect(surface, Paint()..color = roles.cell);
    canvas.drawRRect(
      surface,
      Paint()
        ..color = roles.boardLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
    if (!side && rows.length > 1) {
      final ground = rows.first + band * .33;
      final rise = math.min(band * .20, size.width * .09);
      final center = (size.width + 28) / 2;
      final apex = Offset(center, rows.last - band * .38);
      final left = Offset(31, ground);
      final tip = Offset(center, ground + rise);
      final right = Offset(size.width - 9, ground);
      final back = Offset(center, ground - rise * 1.55);
      // A display volume, not candidate rods or a proposed solution.
      for (final (corners, alpha) in [
        ([left, back, right, tip], .28),
        ([apex, left, tip], .11),
        ([apex, tip, right], .29),
      ]) {
        final face = Path()..addPolygon(corners, true);
        canvas.drawPath(
          face,
          Paint()..color = Color.lerp(roles.cell, roles.link, alpha)!,
        );
        canvas.drawPath(
          face,
          Paint()
            ..color = roles.link.withValues(alpha: .37)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
    for (final (z, y) in rows.indexed) {
      final ring = RRect.fromRectAndRadius(
        Rect.fromLTRB(30, y - band * .37, size.width - 8, y + band * .37),
        const Radius.circular(10),
      );
      final ids = layers[z]!;
      if (side) {
        canvas.drawRRect(
          ring,
          Paint()
            ..color = selected != null && ids.contains(selected)
                ? Color.alphaBlend(
                    roles.link.withValues(alpha: .09),
                    roles.cellAlt,
                  )
                : roles.cellAlt.withValues(alpha: z.isEven ? .72 : .42),
        );
      }
      if (!side && ids.length == 3) {
        final plane = Path()
          ..addPolygon(ids.map((i) => points[i]).toList(), true);
        canvas.drawPath(
          plane,
          Paint()
            ..color = roles.boardLineStrong.withValues(alpha: .46)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final (a, b) in rods) {
      paint
        ..color = roles.cell
        ..strokeWidth = 7;
      canvas.drawLine(points[a], points[b], paint);
      paint
        ..color = roles.link.withValues(
          alpha: selected == null || a == selected || b == selected ? 1 : .57,
        )
        ..strokeWidth = 3.6;
      canvas.drawLine(points[a], points[b], paint);
    }
    if (blocked case (final a, final b)) {
      final from = points[a], to = points[b], length = (to - from).distance;
      if (length == 0) return;
      final d = (to - from) / length;
      paint
        ..color = roles.wrong
        ..strokeWidth = 2.6;
      for (var x = 0.0; x < length; x += 10) {
        canvas.drawLine(
          from + d * x,
          from + d * math.min(length, x + 5),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RodPainter old) =>
      old.points != points ||
      old.rods != rods ||
      old.roles != roles ||
      old.side != side ||
      old.rows != rows ||
      old.blocked != blocked ||
      old.selected != selected;
}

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
import '../spatial_hub/native_lesson.dart';

const cuboidSnakesRoute = '/games/spatial-cuboid-snakes';
const cuboidSnakesKey = 'spatial_cuboid_snakes';

typedef CuboidBoard = ({
  int w,
  int h,
  int d,
  int length,
  List<int> x,
  List<int> y,
  List<int> z,
});
typedef Corner = (int, int, int);
typedef FaceSquare = ({List<Corner> corners, List<(int, int)> slices});

const cuboidSnakeBoards = <CuboidBoard>[
  (w: 4, h: 4, d: 2, length: 3, x: [2, 4, 0, 1], y: [2, 3, 1, 2], z: [2, 1]),
  (w: 4, h: 4, d: 3, length: 3, x: [1, 2, 2, 2], y: [0, 2, 3, 1], z: [2, 2, 1]),
  (w: 5, h: 4, d: 2, length: 4, x: [0, 1, 2, 2, 4], y: [1, 3, 1, 3], z: [1, 6]),
  (w: 4, h: 5, d: 2, length: 4, x: [6, 1, 2, 2], y: [0, 3, 3, 1, 1], z: [2, 3]),
  (
    w: 5,
    h: 4,
    d: 3,
    length: 4,
    x: [0, 1, 4, 4, 3],
    y: [3, 0, 2, 2],
    z: [1, 2, 2],
  ),
  (
    w: 4,
    h: 5,
    d: 3,
    length: 5,
    x: [4, 3, 2, 2],
    y: [1, 3, 3, 2, 3],
    z: [5, 1, 1],
  ),
  (
    w: 5,
    h: 5,
    d: 2,
    length: 5,
    x: [2, 2, 6, 0, 1],
    y: [3, 2, 3, 2, 3],
    z: [3, 3],
  ),
  (
    w: 5,
    h: 5,
    d: 3,
    length: 6,
    x: [5, 4, 2, 1, 1],
    y: [1, 3, 5, 1, 2],
    z: [5, 3, 3],
  ),
  (
    w: 6,
    h: 5,
    d: 3,
    length: 7,
    x: [0, 2, 4, 5, 2, 3],
    y: [2, 1, 4, 6, 1],
    z: [1, 6, 5],
  ),
  (
    w: 6,
    h: 6,
    d: 3,
    length: 8,
    x: [4, 2, 3, 3, 4, 4],
    y: [3, 1, 5, 1, 4, 7],
    z: [4, 1, 2],
  ),
];

List<FaceSquare> cuboidSquares(CuboidBoard board) => [
  for (var z = 0; z < board.d; z++)
    for (var x = 0; x < board.w; x++)
      (
        corners: [(x, 0, z), (x + 1, 0, z), (x + 1, 0, z + 1), (x, 0, z + 1)],
        slices: [(0, x), (2, z)],
      ),
  for (var y = 0; y < board.h; y++)
    for (var x = 0; x < board.w; x++)
      (
        corners: [(x, y, 0), (x + 1, y, 0), (x + 1, y + 1, 0), (x, y + 1, 0)],
        slices: [(0, x), (1, y)],
      ),
  for (var y = 0; y < board.h; y++)
    for (var z = 0; z < board.d; z++)
      (
        corners: [
          (board.w, y, z),
          (board.w, y, z + 1),
          (board.w, y + 1, z + 1),
          (board.w, y + 1, z),
        ],
        slices: [(1, y), (2, z)],
      ),
];

int _commonCorners(FaceSquare a, FaceSquare b) =>
    a.corners.where(b.corners.contains).length;

List<List<int>> cuboidTotals(CuboidBoard board, Set<int> marked) {
  final faces = cuboidSquares(board);
  final counts = [
    List<int>.filled(board.w, 0),
    List<int>.filled(board.h, 0),
    List<int>.filled(board.d, 0),
  ];
  for (final cell in marked) {
    for (final (axis, slice) in faces[cell].slices) {
      counts[axis][slice]++;
    }
  }
  return counts;
}

bool cuboidSnakesSolved(CuboidBoard board, Set<int> marked) {
  final faces = cuboidSquares(board);
  if (marked.length != 3 * board.length ||
      marked.any((index) => index < 0 || index >= faces.length)) {
    return false;
  }
  final neighbors = {
    for (final a in marked)
      a: marked
          .where((b) => a != b && _commonCorners(faces[a], faces[b]) == 2)
          .toList(),
  };
  if (neighbors.values.any((row) => row.isEmpty || row.length > 2)) {
    return false;
  }
  final remaining = {...marked};
  final paths = <List<int>>[];
  for (final end in marked.where((a) => neighbors[a]!.length == 1)) {
    if (!remaining.remove(end)) continue;
    final path = [end];
    while (true) {
      final next = neighbors[path.last]!.where(remaining.contains).firstOrNull;
      if (next == null) break;
      path.add(next);
      remaining.remove(next);
    }
    if (path.length != board.length) return false;
    paths.add(path);
  }
  if (remaining.isNotEmpty || paths.length != 3) return false;
  for (final (i, path) in paths.indexed) {
    for (final (position, a) in path.indexed) {
      for (final b in path.skip(position + 3)) {
        if (_commonCorners(faces[a], faces[b]) > 0) return false;
      }
      for (final b in paths.skip(i + 1).expand((other) => other)) {
        if (_commonCorners(faces[a], faces[b]) > 0) return false;
      }
    }
  }
  final totals = cuboidTotals(board, marked);
  return [board.x, board.y, board.z].indexed.every(
    (pair) =>
        pair.$2.indexed.every((cell) => cell.$2 == totals[pair.$1][cell.$1]),
  );
}

Widget _cuboidField(
  BuildContext context,
  _CuboidLayout picture,
  Set<int> marked,
) => CustomPaint(
  size: picture.size,
  painter: _CuboidPainter(
    picture,
    marked,
    GamePlaySurface.boardOf(context),
    GameColors.snakeTrail(Theme.of(context).brightness),
    DefaultTextStyle.of(context).style,
  ),
);

NativeSpatialLesson cuboidLesson() {
  const board = (
    w: 4,
    h: 4,
    d: 2,
    length: 3,
    x: [0, 3, 0, 5],
    y: [2, 2, 1, 1],
    z: [2, 2],
  );
  SpatialLessonFrame frame(String explanation, Set<int> cells) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: _cuboidField(
        context,
        _CuboidLayout(board, (side - 12) / 6.2),
        cells,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialCuboidLessonEdge'), {1, 9}),
    frame(L.t('spatialCuboidLessonSlice'), {1, 9, 13}),
  ]);
}

class CuboidSnakesScreen extends StatefulWidget {
  const CuboidSnakesScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<CuboidSnakesScreen> createState() => _CuboidSnakesScreenState();
}

class _CuboidSnakesScreenState extends State<CuboidSnakesScreen> {
  late final _ladder = LevelLadder(
    gameId: cuboidSnakesKey,
    store: SharedLevelStore(widget.state),
    maxLevel: cuboidSnakeBoards.length,
  );
  final _marked = <int>{};
  int? _index;
  bool _won = false;
  bool _wrong = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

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
      _marked.clear();
      _won = _wrong = _settled = false;
    });
  }

  Future<void> _toggle(CuboidBoard board, int square) async {
    if (_won) return;
    setState(() {
      if (!_marked.add(square)) _marked.remove(square);
      final full = _marked.length >= 3 * board.length;
      _won = full && cuboidSnakesSolved(board, _marked);
      _wrong = full && !_won;
    });
    if (!_won) {
      if (_wrong) {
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
    rule: L.t('spatialCuboidSnakesRules'),
    nativeLesson: cuboidLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) => GameShell(
    title: L.t('spatialCuboidSnakes'),
    onRules: () => showGameRules(
      context,
      title: L.t('spatialCuboidSnakes'),
      ruleKey: 'spatialCuboidSnakesRules',
    ),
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
      final index = _index;
      if (index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final board = cuboidSnakeBoards[index];
      final colors = GamePlaySurface.boardOf(context);
      return LayoutBuilder(
        builder: (context, constraints) {
          final unit = math.max(
            1.0,
            math.min(
              (constraints.maxWidth - 12) / (board.w + .58 * board.d + 1),
              (height - 144) / (board.h + .52 * board.d + 1),
            ),
          );
          final picture = _CuboidLayout(board, unit);
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    L.t('spatialCuboidSnakesRules'),
                    textAlign: TextAlign.center,
                  ),
                  GestureDetector(
                    key: const ValueKey('cuboid-snakes-board'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: _won
                        ? null
                        : (tap) {
                            final square = picture.polygons.indexWhere(
                              (p) => p.contains(tap.localPosition),
                            );
                            if (square >= 0) _toggle(board, square);
                          },
                    child: _cuboidField(context, picture, {..._marked}),
                  ),
                  Text(
                    '3 × ${board.length} · ${_marked.length}/${3 * board.length}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.onCell,
                    ),
                  ),
                  if (_wrong)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        L.t('spatialPuzzleIncorrect'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.wrong),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
    auxRow: _index == null
        ? null
        : AuxBar(
            children: [
              AuxAction(
                inPause: true,
                icon: Icons.refresh,
                label: L.t('restart'),
                onPressed: _won && !_settled ? null : () => _start(_index!),
              ),
            ],
          ),
  );
}

class _CuboidLayout {
  _CuboidLayout(this.board, this.unit) {
    polygons = [
      for (final square in cuboidSquares(board))
        Path()..addPolygon([
          for (final (x, y, z) in square.corners)
            at(x.toDouble(), y.toDouble(), z.toDouble()),
        ], true),
    ];
  }

  final CuboidBoard board;
  final double unit;
  late final List<Path> polygons;

  Size get size => Size(
    (board.w + .58 * board.d + 1) * unit,
    (board.h + .52 * board.d + 1) * unit,
  );

  Offset at(double x, double y, double z) => Offset(
    (x + .58 * z + .65) * unit,
    (y + .52 * (board.d - z) + .58) * unit,
  );
}

class _CuboidPainter extends CustomPainter {
  const _CuboidPainter(
    this.picture,
    this.marked,
    this.theme,
    this.trail,
    this.clueStyle,
  );
  final _CuboidLayout picture;
  final Set<int> marked;
  final GameColors theme;
  final Color trail;
  final TextStyle clueStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final board = picture.board;
    final fill = Paint();
    final outline = Paint()
      ..color = theme.boardLineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final (i, polygon) in picture.polygons.indexed) {
      final face = i < board.w * board.d
          ? Color.alphaBlend(theme.highlight.withValues(alpha: .11), theme.cell)
          : i < board.w * (board.d + board.h)
          ? theme.cell
          : theme.cellAlt;
      fill.color = marked.contains(i)
          ? Color.alphaBlend(trail.withValues(alpha: .26), face)
          : face;
      canvas.drawPath(polygon, fill);
      canvas.drawPath(polygon, outline);
    }
    final squares = cuboidSquares(board);
    Offset vertex(Corner p) =>
        picture.at(p.$1.toDouble(), p.$2.toDouble(), p.$3.toDouble());
    Offset center(FaceSquare square) =>
        square.corners.map(vertex).reduce((a, b) => a + b) / 4;
    final stroke = Paint()
      ..color = trail
      ..strokeWidth = picture.unit * .17
      ..strokeCap = StrokeCap.round;
    for (final i in marked) {
      final from = center(squares[i]);
      for (final j in marked.where((j) => j > i)) {
        final seam = squares[i].corners
            .where(squares[j].corners.contains)
            .map(vertex)
            .toList();
        if (seam.length != 2) continue;
        final fold = (seam.first + seam.last) / 2;
        canvas.drawLine(from, fold, stroke);
        canvas.drawLine(fold, center(squares[j]), stroke);
      }
      canvas.drawCircle(from, picture.unit * .10, stroke);
    }
    void clue(int value, Offset center) {
      final text = TextPainter(
        text: TextSpan(
          text: '$value',
          style: clueStyle.copyWith(
            fontSize: math.min(17.0, picture.unit * .41),
            color: theme.onCell,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }

    for (final (i, n) in board.x.indexed) {
      clue(n, picture.at(i + .5, -.31, board.d.toDouble()));
    }
    for (final (i, n) in board.y.indexed) {
      clue(n, picture.at(-.32, i + .5, 0));
    }
    for (final (i, n) in board.z.indexed) {
      clue(n, picture.at(-.30, 0, i + .5));
    }
  }

  @override
  bool shouldRepaint(_CuboidPainter oldDelegate) => true;
}

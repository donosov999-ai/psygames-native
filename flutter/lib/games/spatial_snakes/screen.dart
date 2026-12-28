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

const hiddenSnakeRoute = '/games/spatial-hidden-snake';
const stripedSnakeRoute = '/games/spatial-striped-snake';
const countedLoopRoute = '/games/spatial-counted-loop';
const hiddenSnakeKey = 'spatial_hidden_snake';
const stripedSnakeKey = 'spatial_striped_snake';
const countedLoopKey = 'spatial_counted_loop';

enum SnakeMode {
  hidden,
  striped,
  loop;

  String get title => switch (this) {
    hidden => L.t('spatialHiddenSnake'),
    striped => L.t('spatialStripedSnake'),
    loop => L.t('spatialCountedLoop'),
  };

  String get ruleKey => switch (this) {
    hidden => 'spatialHiddenSnakeRules',
    striped => 'spatialStripedSnakeRules',
    loop => 'spatialCountedLoopRules',
  };
  String get rules => L.t(ruleKey);

  String get levelKey => switch (this) {
    hidden => hiddenSnakeKey,
    striped => stripedSnakeKey,
    loop => countedLoopKey,
  };
}

typedef SnakeBoard = ({
  int width,
  int height,
  int length,
  int start,
  int end,
  int middle,
  Map<int, int> neighbors,
  List<int> rows,
  List<int> columns,
});

const hiddenSnakeBoards = <SnakeBoard>[
  (
    width: 4,
    height: 4,
    length: 5,
    start: 15,
    end: 5,
    middle: 10,
    neighbors: {12: 0, 2: 2, 4: 1, 0: 1, 3: 1, 13: 2, 7: 2, 8: 1, 9: 4},
    rows: [],
    columns: [],
  ),
  (
    width: 4,
    height: 4,
    length: 6,
    start: 6,
    end: 13,
    middle: 15,
    neighbors: {4: 0, 5: 1, 0: 0, 2: 2, 12: 1, 1: 1, 8: 1, 9: 3},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    length: 7,
    start: 2,
    end: 18,
    middle: 9,
    neighbors: {
      8: 5,
      15: 0,
      16: 0,
      7: 2,
      13: 4,
      10: 0,
      5: 0,
      0: 0,
      1: 1,
      17: 1,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 4,
    length: 8,
    start: 19,
    end: 6,
    middle: 3,
    neighbors: {16: 0, 15: 0, 0: 2, 4: 3, 13: 4, 10: 1, 18: 2, 17: 0, 5: 2},
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 5,
    length: 9,
    start: 20,
    end: 2,
    middle: 10,
    neighbors: {
      13: 0,
      24: 0,
      4: 0,
      8: 1,
      17: 3,
      7: 3,
      12: 2,
      9: 0,
      22: 2,
      3: 1,
      14: 0,
      18: 0,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 5,
    height: 5,
    length: 10,
    start: 10,
    end: 19,
    middle: 3,
    neighbors: {
      24: 1,
      7: 7,
      20: 0,
      5: 4,
      22: 0,
      21: 0,
      4: 2,
      18: 3,
      12: 4,
      9: 4,
      16: 2,
      0: 2,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 5,
    length: 11,
    start: 7,
    end: 19,
    middle: 10,
    neighbors: {
      29: 1,
      8: 5,
      17: 3,
      27: 3,
      23: 2,
      14: 5,
      28: 2,
      13: 3,
      11: 2,
      18: 1,
      6: 2,
      4: 3,
      0: 2,
      5: 1,
      15: 6,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 5,
    length: 12,
    start: 13,
    end: 23,
    middle: 27,
    neighbors: {
      7: 2,
      8: 2,
      11: 2,
      9: 2,
      10: 3,
      2: 0,
      6: 2,
      28: 3,
      0: 0,
      19: 6,
      3: 0,
      20: 6,
      4: 0,
      29: 1,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    length: 13,
    start: 3,
    end: 27,
    middle: 18,
    neighbors: {
      16: 2,
      28: 1,
      35: 0,
      8: 5,
      19: 6,
      34: 1,
      23: 0,
      21: 4,
      7: 3,
      17: 0,
      20: 5,
      22: 2,
      6: 2,
      11: 0,
      2: 2,
      4: 2,
      29: 0,
      33: 3,
    },
    rows: [],
    columns: [],
  ),
  (
    width: 6,
    height: 6,
    length: 14,
    start: 18,
    end: 35,
    middle: 9,
    neighbors: {
      34: 2,
      28: 4,
      6: 3,
      14: 5,
      10: 4,
      17: 3,
      21: 3,
      11: 1,
      33: 0,
      8: 7,
      5: 0,
      24: 2,
      12: 4,
      27: 1,
      31: 0,
      20: 3,
      25: 2,
    },
    rows: [],
    columns: [],
  ),
];
const stripedSnakeBoards = <SnakeBoard>[
  (
    width: 4,
    height: 4,
    length: 5,
    start: 8,
    end: 15,
    middle: -1,
    neighbors: {},
    rows: [0, 0, 0, 2],
    columns: [1, 1, 0, 1],
  ),
  (
    width: 4,
    height: 4,
    length: 7,
    start: 3,
    end: 12,
    middle: -1,
    neighbors: {},
    rows: [1, 1, 1, 0],
    columns: [1, 1, 1, 1],
  ),
  (
    width: 5,
    height: 4,
    length: 7,
    start: 3,
    end: 17,
    middle: -1,
    neighbors: {},
    rows: [1, 0, 1, 1],
    columns: [0, 0, 1, 1, 2],
  ),
  (
    width: 5,
    height: 4,
    length: 9,
    start: 1,
    end: 19,
    middle: -1,
    neighbors: {},
    rows: [1, 0, 1, 2],
    columns: [1, 2, 1, 0, 1],
  ),
  (
    width: 5,
    height: 5,
    length: 9,
    start: 18,
    end: 6,
    middle: -1,
    neighbors: {},
    rows: [1, 2, 0, 1, 0],
    columns: [0, 1, 1, 1, 2],
  ),
  (
    width: 5,
    height: 5,
    length: 11,
    start: 20,
    end: 2,
    middle: -1,
    neighbors: {},
    rows: [1, 1, 1, 1, 1],
    columns: [3, 0, 3, 0, 0],
  ),
  (
    width: 6,
    height: 5,
    length: 11,
    start: 16,
    end: 19,
    middle: -1,
    neighbors: {},
    rows: [2, 2, 0, 1, 0],
    columns: [1, 2, 1, 0, 2, 0],
  ),
  (
    width: 6,
    height: 5,
    length: 13,
    start: 7,
    end: 21,
    middle: -1,
    neighbors: {},
    rows: [2, 1, 1, 0, 2],
    columns: [0, 1, 1, 1, 2, 2],
  ),
  (
    width: 6,
    height: 6,
    length: 13,
    start: 28,
    end: 26,
    middle: -1,
    neighbors: {},
    rows: [2, 0, 2, 1, 1, 0],
    columns: [0, 0, 2, 1, 2, 2],
  ),
  (
    width: 6,
    height: 6,
    length: 15,
    start: 1,
    end: 29,
    middle: -1,
    neighbors: {},
    rows: [1, 1, 1, 1, 1, 2],
    columns: [0, 3, 1, 2, 1, 1],
  ),
];
const countedLoopBoards = <SnakeBoard>[
  (
    width: 4,
    height: 4,
    length: 8,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 2, 3, 0],
    columns: [3, 2, 3, 0],
  ),
  (
    width: 4,
    height: 4,
    length: 10,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 2, 2, 3],
    columns: [0, 4, 2, 4],
  ),
  (
    width: 5,
    height: 4,
    length: 10,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 2, 2, 3],
    columns: [0, 0, 4, 2, 4],
  ),
  (
    width: 5,
    height: 4,
    length: 12,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 3, 2, 4],
    columns: [4, 2, 3, 3, 0],
  ),
  (
    width: 5,
    height: 5,
    length: 12,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 2, 2, 2, 3],
    columns: [5, 2, 5, 0, 0],
  ),
  (
    width: 5,
    height: 5,
    length: 14,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 3, 2, 3, 3],
    columns: [0, 5, 2, 4, 3],
  ),
  (
    width: 6,
    height: 5,
    length: 14,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [0, 4, 3, 3, 4],
    columns: [0, 3, 3, 2, 3, 3],
  ),
  (
    width: 6,
    height: 5,
    length: 16,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [3, 3, 3, 2, 5],
    columns: [5, 2, 3, 3, 3, 0],
  ),
  (
    width: 6,
    height: 6,
    length: 16,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [4, 2, 2, 2, 3, 3],
    columns: [6, 2, 3, 5, 0, 0],
  ),
  (
    width: 6,
    height: 6,
    length: 18,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: {},
    rows: [4, 3, 3, 3, 2, 3],
    columns: [3, 5, 2, 5, 3, 0],
  ),
];

class SnakePuzzle {
  const SnakePuzzle(this.mode, this.board);
  final SnakeMode mode;
  final SnakeBoard board;

  bool get closed => mode == SnakeMode.loop;
  bool get hidden => mode == SnakeMode.hidden;

  bool adjacent(int a, int b) =>
      (a % board.width - b % board.width).abs() +
          (a ~/ board.width - b ~/ board.width).abs() ==
      1;

  bool near(int a, int b) =>
      (a % board.width - b % board.width).abs() <= 1 &&
      (a ~/ board.width - b ~/ board.width).abs() <= 1;

  bool countsOnRow(int index) => closed || index.isOdd;
  bool countsOnColumn(int index) => closed || index.isEven;

  int rowCount(List<int> path, int row) => [
    for (final (i, cell) in path.indexed)
      if (cell ~/ board.width == row && countsOnRow(i)) cell,
  ].length;

  int columnCount(List<int> path, int column) => [
    for (final (i, cell) in path.indexed)
      if (cell % board.width == column && countsOnColumn(i)) cell,
  ].length;

  bool canExtend(List<int> path, int cell) {
    final i = path.length;
    if (i >= board.length ||
        cell < 0 ||
        cell >= board.width * board.height ||
        path.contains(cell) ||
        board.neighbors.containsKey(cell)) {
      return false;
    }
    if (i == 0) return closed || cell == board.start;
    if (!adjacent(path.last, cell)) return false;
    if (closed) {
      if (i == board.length - 1 && !adjacent(path.first, cell)) return false;
    } else {
      if ((i == board.length - 1) != (cell == board.end)) return false;
      if (hidden && (i == board.length ~/ 2) != (cell == board.middle)) {
        return false;
      }
    }
    for (var j = 0; j < i; j++) {
      final distance = closed ? math.min(i - j, board.length - i + j) : i - j;
      if (distance > 2 && near(path[j], cell)) return false;
    }
    if (hidden) {
      return board.neighbors.entries.every(
        (entry) =>
            !near(entry.key, cell) ||
            path.where((other) => near(entry.key, other)).length < entry.value,
      );
    }
    final row = cell ~/ board.width;
    final column = cell % board.width;
    return (!countsOnRow(i) || rowCount(path, row) < board.rows[row]) &&
        (!countsOnColumn(i) ||
            columnCount(path, column) < board.columns[column]);
  }

  bool solved(List<int> path) {
    if (path.length != board.length) return false;
    for (var i = 0; i < path.length; i++) {
      if (!canExtend(path.sublist(0, i), path[i])) return false;
    }
    if (hidden) {
      return board.neighbors.entries.every(
        (e) => path.where((c) => near(c, e.key)).length == e.value,
      );
    }
    for (var row = 0; row < board.height; row++) {
      if (rowCount(path, row) != board.rows[row]) return false;
    }
    for (var column = 0; column < board.width; column++) {
      if (columnCount(path, column) != board.columns[column]) return false;
    }
    return true;
  }
}

class SnakeScreen extends StatefulWidget {
  const SnakeScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final SnakeMode mode;

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

class SnakeField extends StatelessWidget {
  const SnakeField({
    super.key,
    required this.puzzle,
    required this.path,
    required this.side,
    this.focus = const {},
    this.closable = false,
    this.finished = false,
    this.onTap,
  });
  final SnakePuzzle puzzle;
  final List<int> path;
  final double side;
  final Set<int> focus;
  final bool closable;
  final bool finished;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final board = puzzle.board;
    final colors = GamePlaySurface.boardOf(context);
    final trail = GameColors.snakeTrail(Theme.of(context).brightness);
    final stripe = Color.lerp(trail, colors.onCell, .38)!;
    final striped = puzzle.mode == SnakeMode.striped;
    final boardSize = Size(side * board.width, side * board.height);
    Offset center(int cell) => Offset(
      (cell % board.width + .5) * side,
      (cell ~/ board.width + .5) * side,
    );
    const gap = 3.0;
    if (side <= gap) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!puzzle.hidden)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var col = 0; col < board.width; col++)
                SizedBox(
                  width: side,
                  child: Text(
                    '${puzzle.columnCount(path, col)}/${board.columns[col]}',
                    textAlign: TextAlign.center,
                  ),
                ),
              SizedBox(width: side * .8),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: boardSize.width,
              height: boardSize.height,
              child: Stack(
                children: [
                  for (var cell = 0; cell < board.width * board.height; cell++)
                    Builder(
                      builder: (_) {
                        final order = path.indexOf(cell),
                            clue = board.neighbors[cell];
                        final active =
                            closable && cell == path.firstOrNull ||
                            puzzle.canExtend(path, cell);
                        final color = order < 0
                            ? (clue != null || !active
                                  ? colors.cellAlt
                                  : colors.cell)
                            : Color.alphaBlend(
                                (striped && order.isOdd ? stripe : trail)
                                    .withValues(alpha: .25),
                                colors.cell,
                              );
                        return Positioned.fromRect(
                          rect: Rect.fromCenter(
                            center: center(cell),
                            width: side - gap,
                            height: side - gap,
                          ),
                          child: Semantics(
                            label: [
                              if (order >= 0) '${order + 1}',
                              '${cell ~/ board.width + 1}, ${cell % board.width + 1}',
                            ].join(', '),
                            child: OutlinedButton(
                              key: ValueKey('spatial-snake-$cell'),
                              onPressed: active && onTap != null
                                  ? () => onTap!(cell)
                                  : null,
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                backgroundColor: color,
                                disabledBackgroundColor: color,
                                foregroundColor: colors.onCell,
                                disabledForegroundColor: colors.onCell,
                                side: BorderSide(
                                  width:
                                      focus.contains(cell) ||
                                          (closable && cell == path.firstOrNull)
                                      ? 2
                                      : 1,
                                  color:
                                      focus.contains(cell) ||
                                          (closable && cell == path.firstOrNull)
                                      ? colors.highlight
                                      : active
                                      ? colors.selected
                                      : colors.boardLine,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: cell == board.end && order == -1
                                  ? Icon(
                                      Icons.flag_rounded,
                                      size: side * .43,
                                      color: colors.highlight,
                                    )
                                  : Text(
                                      clue != null
                                          ? '$clue'
                                          : order < 0 && cell == board.middle
                                          ? '${board.length ~/ 2 + 1}'
                                          : '',
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  if (path.isNotEmpty)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: const ValueKey('spatial-snake-track'),
                          painter: _SnakeTrack(
                            [for (final cell in path) center(cell)],
                            side,
                            trail,
                            striped ? stripe : trail,
                            finished && puzzle.closed,
                            colors.onStrong,
                          ),
                        ),
                      ),
                    ),
                  for (final (i, cell) in path.indexed)
                    Positioned.fromRect(
                      rect: Rect.fromCenter(
                        center: center(cell),
                        width: side - gap,
                        height: side - gap,
                      ),
                      child: ExcludeSemantics(
                        child: IgnorePointer(
                          child: Center(
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: colors.onStrong,
                                fontSize: (side * .21).clamp(8.0, 17.0),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (!puzzle.hidden)
              Column(
                children: [
                  for (var row = 0; row < board.height; row++)
                    SizedBox(
                      height: side,
                      width: side * .8,
                      child: Center(
                        child: Text(
                          '${puzzle.rowCount(path, row)}/${board.rows[row]}',
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _SnakeTrack extends CustomPainter {
  const _SnakeTrack(
    this.points,
    this.side,
    this.odd,
    this.even,
    this.closed,
    this.ink,
  );
  final List<Offset> points;
  final double side;
  final Color odd, even, ink;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..strokeWidth = side * .26
      ..strokeCap = StrokeCap.round;
    final segments = closed ? points.length : points.length - 1;
    for (var i = 0; i < segments; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      final mid = (a + b) / 2;
      canvas.drawLine(a, mid, stroke..color = i.isEven ? odd : even);
      canvas.drawLine(mid, b, stroke..color = i.isEven ? even : odd);
      if (odd != even) {
        final direction = (b - a) / side;
        final bar = Offset(-direction.dy, direction.dx) * (side * .095);
        canvas.drawLine(
          mid - bar,
          mid + bar,
          Paint()
            ..color = ink.withValues(alpha: .72)
            ..strokeWidth = side * .034
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(p, side * .17, stroke..color = i.isEven ? odd : even);
    }
    if (closed || points.length < 2) return;
    final head = points.last;
    final advance = (head - points[points.length - 2]) / side;
    final across = Offset(-advance.dy, advance.dx);
    canvas.drawCircle(head + advance * (side * .10), side * .18, stroke);
    for (final eye in [-1.0, 1.0]) {
      canvas.drawCircle(
        head + advance * (side * .19) + across * (side * .073 * eye),
        side * .031,
        Paint()..color = ink,
      );
    }
  }

  @override
  bool shouldRepaint(_SnakeTrack oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.side != side ||
      oldDelegate.closed != closed ||
      oldDelegate.odd != odd ||
      oldDelegate.even != even ||
      oldDelegate.ink != ink;
}

NativeSpatialLesson snakeLesson(SnakeMode mode) {
  const hidden = (
    width: 3,
    height: 3,
    length: 5,
    start: 0,
    end: 8,
    middle: 2,
    neighbors: {4: 5},
    rows: <int>[],
    columns: <int>[],
  );
  const striped = (
    width: 3,
    height: 3,
    length: 5,
    start: 0,
    end: 8,
    middle: -1,
    neighbors: <int, int>{},
    rows: [1, 1, 0],
    columns: [1, 0, 2],
  );
  const loop = (
    width: 3,
    height: 3,
    length: 8,
    start: -1,
    end: -1,
    middle: -1,
    neighbors: <int, int>{},
    rows: [3, 2, 3],
    columns: [3, 2, 3],
  );
  final puzzle = SnakePuzzle(mode, switch (mode) {
    SnakeMode.hidden => hidden,
    SnakeMode.striped => striped,
    SnakeMode.loop => loop,
  });
  SpatialLessonFrame frame(
    String explanation,
    List<int> path,
    Set<int> focus,
  ) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: SnakeField(
        puzzle: puzzle,
        path: path,
        focus: focus,
        side: side / (puzzle.hidden ? 3 : 4.25),
      ),
    ),
  );
  return NativeSpatialLesson(switch (mode) {
    SnakeMode.hidden => [
      frame(L.t('spatialHiddenSnakeLessonMiddle'), [0, 1, 2], {2}),
      frame(L.t('spatialHiddenSnakeLessonCount'), [0, 1, 2, 5, 8], {4}),
    ],
    SnakeMode.striped => [
      frame(L.t('spatialStripedSnakeLessonOdd'), [0, 1, 2], {0, 2}),
      frame(L.t('spatialStripedSnakeLessonEven'), [0, 1, 2, 5, 8], {1, 5}),
    ],
    SnakeMode.loop => [
      frame(L.t('spatialCountedLoopLessonRows'), [0, 1, 2, 5], {0, 1, 2}),
      frame(
        L.t('spatialCountedLoopLessonClose'),
        [0, 1, 2, 5, 8, 7, 6, 3],
        {0, 3},
      ),
    ],
  });
}

class _SnakeScreenState extends State<SnakeScreen> {
  List<SnakeBoard> get _boards => switch (widget.mode) {
    SnakeMode.hidden => hiddenSnakeBoards,
    SnakeMode.striped => stripedSnakeBoards,
    SnakeMode.loop => countedLoopBoards,
  };
  late final _ladder = LevelLadder(
    gameId: widget.mode.levelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _path = <int>[];
  int? _index;
  bool _won = false;
  bool _wrong = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  SnakePuzzle get _puzzle => SnakePuzzle(widget.mode, _boards[_index!]);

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
      _path.clear();
      if (!_puzzle.closed) _path.add(_puzzle.board.start);
      _won = false;
      _wrong = false;
      _settled = false;
    });
  }

  Future<void> _step(int cell) async {
    final puzzle = _puzzle;
    if (_won) return;
    if (puzzle.closed &&
        _path.isNotEmpty &&
        cell == _path.first &&
        puzzle.solved(_path)) {
      setState(() => _won = true);
    } else {
      if (!puzzle.canExtend(_path, cell)) return;
      setState(() {
        _path.add(cell);
        final complete = _path.length == puzzle.board.length;
        final solved = complete && puzzle.solved(_path);
        _wrong = complete && !solved;
        _won = !puzzle.closed && solved;
      });
    }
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
    rule: widget.mode.rules,
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: () => snakeLesson(widget.mode),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: widget.mode.title,
      onRules: () => showGameRules(
        context,
        title: widget.mode.title,
        ruleKey: widget.mode.ruleKey,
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
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final puzzle = _puzzle;
        final board = puzzle.board;
        final complete = puzzle.solved(_path);
        final closable = puzzle.closed && complete && !_won;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) /
                    (board.width + (puzzle.hidden ? 0 : .8)),
                (height - 160) / (board.height + (puzzle.hidden ? 0 : .6)),
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(widget.mode.rules, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 6),
                  SnakeField(
                    puzzle: puzzle,
                    path: _path,
                    side: side,
                    closable: closable,
                    finished: _won,
                    onTap: _won ? null : _step,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${index + 1}/${_boards.length} · ${_path.length}/${board.length}',
                  ),
                  if (closable) Text(L.t('spatialSnakeClose')),
                  if (_wrong)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        L.t('spatialPuzzleIncorrect'),
                        style: TextStyle(
                          color: GamePlaySurface.boardOf(context).wrong,
                        ),
                      ),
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
                  onPressed: _won || _path.length <= (_puzzle.closed ? 0 : 1)
                      ? null
                      : () => setState(() {
                          _path.removeLast();
                          _wrong = false;
                        }),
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
}

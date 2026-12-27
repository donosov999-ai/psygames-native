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

const sectionSnakeRoute = '/games/spatial-section-snake';
const sectionSnakeKey = 'spatial_section_snake';
const cityWallRoute = '/games/spatial-city-wall';
const robotLoopRoute = '/games/spatial-robot-loop';
const cubeNumberLoopRoute = '/games/spatial-cube-number-loop';
const cityWallKey = 'spatial_city_wall';
const robotLoopKey = 'spatial_robot_loop';
const cubeNumberLoopKey = 'spatial_cube_number_loop';

enum LoopEditorMode {
  sections,
  city,
  robots,
  cube;

  String get title => switch (this) {
    sections => L.t('spatialSectionSnake'),
    city => L.t('spatialCityWall'),
    robots => L.t('spatialRobotLoop'),
    cube => L.t('spatialCubeNumberLoop'),
  };
  String get description => switch (this) {
    sections => L.t('spatialSectionSnakeRules'),
    city => L.t('spatialCityWallRules'),
    robots => L.t('spatialRobotLoopRules'),
    cube => L.t('spatialCubeNumberLoopRules'),
  };
  String get levelKey => switch (this) {
    sections => sectionSnakeKey,
    city => cityWallKey,
    robots => robotLoopKey,
    cube => cubeNumberLoopKey,
  };
}

typedef LoopEditorBoard = ({
  int width,
  int height,
  int depth,
  int target,
  Set<int> guards,
  List<List<int>> snapshots,
  List<int> values,
  List<int> rows,
  List<int> columns,
});

const sectionSnakeBoards = <LoopEditorBoard>[
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 2, 2, 2, 3],
    columns: [3, 2, 2, 2, 4],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [3, 2, 2, 2, 4],
    columns: [4, 2, 2, 2, 3],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 2, 2, 2, 3],
    columns: [4, 2, 2, 2, 3],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [3, 2, 2, 2, 4],
    columns: [3, 2, 2, 2, 4],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [5, 2, 2, 2, 2, 3],
    columns: [3, 2, 2, 2, 2, 5],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 3, 2, 2, 2, 3],
    columns: [3, 3, 2, 2, 3, 3],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 3, 2, 2, 2, 3],
    columns: [3, 2, 3, 2, 2, 4],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 2, 2, 2, 2, 4],
    columns: [4, 2, 2, 2, 2, 4],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [4, 2, 2, 2, 2, 4],
    columns: [3, 3, 2, 2, 3, 3],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    guards: {},
    snapshots: [],
    values: [],
    rows: [3, 3, 2, 2, 3, 3],
    columns: [4, 3, 2, 2, 2, 3],
  ),
];

const cityWallBoards = <LoopEditorBoard>[
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 6, 7, 10, 13},
    snapshots: [],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 5, 7, 9, 10, 14},
    snapshots: [],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 1, 4, 6, 10, 11, 14},
    snapshots: [],
    values: [],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 7, 12, 14, 16, 23},
    snapshots: [],
    values: [],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {2, 5, 11, 12, 17, 19, 23},
    snapshots: [],
    values: [],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {1, 2, 5, 12, 14, 16, 21, 23},
    snapshots: [],
    values: [],
  ),
  (
    width: 5,
    height: 5,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 1, 5, 8, 14, 18, 20, 22, 24},
    snapshots: [],
    values: [],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {3, 7, 12, 21, 23, 28, 32},
    snapshots: [],
    values: [],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {1, 8, 9, 16, 18, 27, 29, 32},
    snapshots: [],
    values: [],
  ),
  (
    width: 6,
    height: 6,
    depth: 1,
    target: 0,
    rows: [],
    columns: [],
    guards: {0, 1, 10, 11, 16, 21, 24, 32, 34},
    snapshots: [],
    values: [],
  ),
];
const robotLoopBoards = <LoopEditorBoard>[
  (
    width: 4,
    height: 3,
    depth: 1,
    target: 12,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [1, 4, 11, 8, 6],
      [7, 2, 0, 6, 10],
      [4, 9, 3, 10, 1],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 3,
    depth: 1,
    target: 12,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [3, 1, 6, 0, 10],
      [8, 5, 2, 6, 1],
      [11, 3, 9, 2, 5],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 3,
    depth: 1,
    target: 12,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [5, 1, 7, 10, 11],
      [3, 5, 4, 1, 0],
      [8, 3, 10, 5, 6],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 16,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [5, 6, 2, 8, 15],
      [12, 0, 1, 11, 6],
      [7, 14, 13, 10, 0],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 16,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [2, 3, 13, 10, 9],
      [14, 13, 6, 1, 0],
      [10, 6, 2, 15, 11],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 16,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [15, 9, 4, 5, 8],
      [1, 15, 5, 11, 6],
      [13, 1, 11, 0, 7],
    ],
    values: [],
  ),
  (
    width: 4,
    height: 4,
    depth: 1,
    target: 16,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [5, 8, 13, 11, 9],
      [14, 3, 1, 8, 13],
      [0, 10, 5, 3, 1],
    ],
    values: [],
  ),
  (
    width: 5,
    height: 4,
    depth: 1,
    target: 20,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [11, 17, 18, 16, 9],
      [2, 6, 11, 5, 14],
      [7, 3, 2, 4, 15],
    ],
    values: [],
  ),
  (
    width: 5,
    height: 4,
    depth: 1,
    target: 20,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [17, 8, 11, 15, 7],
      [6, 15, 0, 2, 10],
      [5, 2, 9, 19, 3],
    ],
    values: [],
  ),
  (
    width: 5,
    height: 4,
    depth: 1,
    target: 20,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [
      [1, 8, 17, 9, 6],
      [16, 1, 8, 0, 19],
      [17, 16, 1, 11, 4],
    ],
    values: [],
  ),
];
const numberCubeBoards = <LoopEditorBoard>[
  (
    width: 2,
    height: 2,
    depth: 2,
    target: 4,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [11, 14, 4, 6, 18, 10, 7, 19],
  ),
  (
    width: 2,
    height: 2,
    depth: 2,
    target: 4,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [21, 3, 16, 19, 7, 2, 2, 5],
  ),
  (
    width: 3,
    height: 2,
    depth: 2,
    target: 6,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [17, 1, 6, 2, 8, 4, 19, 13, 14, 14, 20, 22],
  ),
  (
    width: 3,
    height: 2,
    depth: 2,
    target: 6,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [25, 25, 14, 14, 7, 12, 10, 3, 6, 24, 5, 17],
  ),
  (
    width: 3,
    height: 2,
    depth: 2,
    target: 4,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [5, 16, 11, 23, 22, 19, 3, 19, 19, 21, 8, 8],
  ),
  (
    width: 3,
    height: 3,
    depth: 2,
    target: 6,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [4, 9, 1, 19, 4, 1, 12, 13, 23, 13, 9, 23, 13, 14, 24, 2, 22, 13],
  ),
  (
    width: 3,
    height: 3,
    depth: 2,
    target: 4,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [8, 1, 2, 20, 4, 16, 16, 1, 23, 14, 16, 6, 25, 19, 2, 22, 17, 13],
  ),
  (
    width: 3,
    height: 3,
    depth: 2,
    target: 4,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [14, 18, 8, 22, 9, 5, 25, 15, 17, 25, 21, 11, 8, 21, 17, 7, 13, 13],
  ),
  (
    width: 3,
    height: 3,
    depth: 2,
    target: 8,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [8, 13, 8, 4, 1, 17, 11, 8, 21, 2, 22, 22, 12, 12, 4, 4, 23, 23],
  ),
  (
    width: 3,
    height: 3,
    depth: 2,
    target: 6,
    rows: [],
    columns: [],
    guards: {},
    snapshots: [],
    values: [21, 5, 5, 18, 16, 4, 19, 12, 2, 10, 8, 12, 15, 24, 21, 22, 24, 2],
  ),
];

(int, int, int) _coords(LoopEditorBoard board, int cell) => (
  cell % board.width,
  cell ~/ board.width % board.height,
  cell ~/ (board.width * board.height),
);

bool loopCellsAdjacent(LoopEditorBoard board, int a, int b) {
  final (x, y, z) = _coords(board, a);
  final (u, v, w) = _coords(board, b);
  return (x - u).abs() + (y - v).abs() + (z - w).abs() == 1;
}

bool canContinueLoop(
  LoopEditorMode mode,
  LoopEditorBoard board,
  List<int> path,
  int cell,
) {
  if (cell < 0 ||
      cell >= board.width * board.height * board.depth ||
      path.contains(cell)) {
    return false;
  }
  if (path.isEmpty) return true;
  if (!loopCellsAdjacent(board, path.last, cell)) return false;
  return mode != LoopEditorMode.cube ||
      ((board.values[path.last] - board.values[cell]).abs() >= 5 &&
          !path.any((used) => board.values[used] == board.values[cell]));
}

Iterable<int> nontrivialSections(Iterable<bool> selected) sync* {
  var count = 0;
  for (final filled in selected) {
    if (filled) {
      count++;
    } else {
      if (count >= 2) yield count;
      count = 0;
    }
  }
  if (count >= 2) yield count;
}

bool solvedLoopEditor(
  LoopEditorMode mode,
  LoopEditorBoard board,
  List<int> path,
) {
  if (path.length < 4 || !loopCellsAdjacent(board, path.first, path.last)) {
    return false;
  }
  for (var i = 0; i < path.length; i++) {
    if (!canContinueLoop(mode, board, path.sublist(0, i), path[i])) {
      return false;
    }
  }
  switch (mode) {
    case LoopEditorMode.sections:
      final selected = path.toSet();
      for (final (i, cell) in path.indexed) {
        final (x, y, _) = _coords(board, cell);
        for (var j = 0; j < i; j++) {
          final (u, v, _) = _coords(board, path[j]);
          final distance = math.min(i - j, path.length - i + j);
          if (distance > 2 && (x - u).abs() <= 1 && (y - v).abs() <= 1) {
            return false;
          }
        }
      }
      for (var row = 0; row < board.height; row++) {
        final values = [
          for (var col = 0; col < board.width; col++)
            selected.contains(row * board.width + col),
        ];
        if (nontrivialSections(values).singleOrNull != board.rows[row]) {
          return false;
        }
      }
      for (var col = 0; col < board.width; col++) {
        final values = [
          for (var row = 0; row < board.height; row++)
            selected.contains(row * board.width + col),
        ];
        if (nontrivialSections(values).singleOrNull != board.columns[col]) {
          return false;
        }
      }
      return true;
    case LoopEditorMode.city:
      final rows = List<int>.filled(board.height, 0),
          columns = List<int>.filled(board.width, 0);
      for (final (i, cell) in path.indexed) {
        final (x, y, _) = _coords(board, cell);
        if (board.guards.contains(cell)) {
          rows[y]++;
          columns[x]++;
        }
        for (var j = 0; j < i; j++) {
          final (u, v, _) = _coords(board, path[j]);
          final cyclic = math.min(i - j, path.length - i + j);
          if (cyclic > 2 && (x - u).abs() <= 1 && (y - v).abs() <= 1) {
            return false;
          }
        }
      }
      return rows.every((n) => n == 1) && columns.every((n) => n == 1);
    case LoopEditorMode.robots:
      if (path.length != board.width * board.height) return false;
      final indices = {for (final (i, cell) in path.indexed) cell: i};
      final robots = board.snapshots.first;
      // The player can trace the loop in either direction. Every robot still
      // has to use the same direction for both five-step intervals.
      for (final direction in [1, -1]) {
        var matches = true;
        for (var snapshot = 1; snapshot < board.snapshots.length; snapshot++) {
          for (var robot = 0; robot < robots.length; robot++) {
            final at =
                (indices[robots[robot]]! + snapshot * 5 * direction) %
                path.length;
            if (path[at] != board.snapshots[snapshot][robot]) matches = false;
          }
        }
        if (matches) return true;
      }
      return false;
    case LoopEditorMode.cube:
      return path.length == board.target &&
          (board.values[path.first] - board.values[path.last]).abs() >= 5 &&
          path.every(
            (cell) =>
                path
                    .where((other) => loopCellsAdjacent(board, cell, other))
                    .length ==
                2,
          );
  }
}

Widget _loopEditorField(
  BuildContext context,
  LoopEditorMode mode,
  LoopEditorBoard board,
  double unit,
  List<int> path,
  int view, {
  ValueChanged<int>? onTap,
}) {
  final theme = Theme.of(context).colorScheme;
  final hasSections = mode == LoopEditorMode.sections;
  final isCube = mode == LoopEditorMode.cube;
  final isRobot = mode == LoopEditorMode.robots;
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (hasSections)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final size in board.columns)
              SizedBox(
                width: unit,
                child: Text('$size', textAlign: TextAlign.center),
              ),
            SizedBox(width: unit * .65),
          ],
        ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: unit * board.width,
            height: unit * board.height,
            child: GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: board.width,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: board.width * board.height,
              itemBuilder: (context, tile) {
                final cell =
                    tile + (isCube ? view * board.width * board.height : 0);
                final order = path.indexOf(cell);
                final robot = isRobot
                    ? board.snapshots[view].indexOf(cell)
                    : -1;
                final label = isCube
                    ? '${board.values[cell]}'
                    : robot >= 0
                    ? 'ABCDE'[robot]
                    : board.guards.contains(cell)
                    ? '○'
                    : order >= 0
                    ? '${order + 1}'
                    : '';
                final active =
                    onTap != null &&
                    (cell == path.firstOrNull ||
                        canContinueLoop(mode, board, path, cell));
                return OutlinedButton(
                  key: ValueKey('loop-editor-cell-$cell'),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: order >= 0
                        ? theme.primaryContainer
                        : theme.surface,
                    disabledBackgroundColor: order >= 0
                        ? theme.secondaryContainer
                        : theme.surfaceContainerHighest,
                    disabledForegroundColor: theme.onSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(6)),
                    ),
                  ),
                  onPressed: active ? () => onTap(cell) : null,
                  child: Text(label),
                );
              },
            ),
          ),
          if (hasSections)
            Column(
              children: [
                for (final size in board.rows)
                  SizedBox(
                    width: unit * .65,
                    height: unit,
                    child: Center(child: Text('$size')),
                  ),
              ],
            ),
        ],
      ),
    ],
  );
}

NativeSpatialLesson _loopEditorLesson(LoopEditorMode mode) {
  const sections = (
    width: 4,
    height: 4,
    depth: 1,
    target: 0,
    guards: <int>{},
    snapshots: <List<int>>[],
    values: <int>[],
    rows: [4, 2, 2, 4],
    columns: [4, 2, 2, 4],
  );
  const city = (
    width: 4,
    height: 4,
    depth: 1,
    target: 0,
    guards: {1, 7, 8, 14},
    snapshots: <List<int>>[],
    values: <int>[],
    rows: <int>[],
    columns: <int>[],
  );
  const robots = (
    width: 4,
    height: 3,
    depth: 1,
    target: 0,
    guards: <int>{},
    snapshots: [
      [0, 1, 2, 3, 7],
      [11, 10, 6, 5, 9],
    ],
    values: <int>[],
    rows: <int>[],
    columns: <int>[],
  );
  const cube = (
    width: 2,
    height: 2,
    depth: 2,
    target: 4,
    guards: <int>{},
    snapshots: <List<int>>[],
    values: [2, 8, 6, 13, 12, 3, 19, 20],
    rows: <int>[],
    columns: <int>[],
  );
  final board = switch (mode) {
    LoopEditorMode.sections => sections,
    LoopEditorMode.city => city,
    LoopEditorMode.robots => robots,
    LoopEditorMode.cube => cube,
  };
  SpatialLessonFrame frame(
    String explanation,
    List<int> path, [
    int view = 0,
  ]) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mode == LoopEditorMode.robots) Text('${view * 5}'),
          if (mode == LoopEditorMode.cube)
            Text('${L.t('spatialCubeLayer')} ${view + 1}'),
          _loopEditorField(
            context,
            mode,
            board,
            (side - 36) / (board.width + .7),
            path,
            view,
          ),
        ],
      ),
    ),
  );
  return NativeSpatialLesson(switch (mode) {
    LoopEditorMode.sections => [
      frame(L.t('spatialSectionsLessonRow'), [0, 1, 2, 3]),
      frame(L.t('spatialSectionsLessonCorner'), [0, 1, 2, 3, 7, 11, 15]),
    ],
    LoopEditorMode.city => [
      frame(L.t('spatialCityLessonFirst'), [0, 1, 2, 3]),
      frame(L.t('spatialCityLessonSecond'), [0, 1, 2, 3, 7]),
    ],
    LoopEditorMode.robots => [
      frame(L.t('spatialRobotLoopLessonStart'), [0, 1, 2, 3, 7, 11]),
      frame(L.t('spatialRobotLoopLessonFive'), [0, 1, 2, 3, 7, 11], 1),
    ],
    LoopEditorMode.cube => [
      frame(L.t('spatialCubeLoopLessonNeighbor'), [0, 1]),
      frame(L.t('spatialCubeLoopLessonLayer'), [0, 1, 5], 1),
    ],
  });
}

class LoopEditorScreen extends StatefulWidget {
  const LoopEditorScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final LoopEditorMode mode;

  @override
  State<LoopEditorScreen> createState() => _LoopEditorScreenState();
}

class _LoopEditorScreenState extends State<LoopEditorScreen> {
  List<LoopEditorBoard> get _boards => switch (widget.mode) {
    LoopEditorMode.sections => sectionSnakeBoards,
    LoopEditorMode.city => cityWallBoards,
    LoopEditorMode.robots => robotLoopBoards,
    LoopEditorMode.cube => numberCubeBoards,
  };
  late final _ladder = LevelLadder(
    gameId: widget.mode.levelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _path = <int>[];
  int? _index;
  int _view = 0;
  bool _wrong = false;
  bool _won = false;
  bool _settled = false;
  LoopEditorBoard get _board => _boards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _restart(_ladder.level - 1);
  }

  void _restart(int i) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
    setState(() {
      _index = i;
      _view = 0;
      _path.clear();
      _wrong = false;
      _won = false;
      _settled = false;
    });
  }

  Future<void> _tap(int cell) async {
    if (_won) return;
    if (_path.isNotEmpty && cell == _path.first) {
      setState(() {
        _won = solvedLoopEditor(widget.mode, _board, _path);
        _wrong = !_won;
      });
      if (_won) {
        await _ladder.win(stars: 3);
        if (mounted) setState(() => _settled = true);
      }
    } else if (canContinueLoop(widget.mode, _board, _path, cell)) {
      setState(() {
        _path.add(cell);
        _wrong = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: widget.mode.description,
    prepare: (level) => _restart(level - 1),
    nativeLesson: () => _loopEditorLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final hasSections = widget.mode == LoopEditorMode.sections;
    final isCube = widget.mode == LoopEditorMode.cube;
    final isRobot = widget.mode == LoopEditorMode.robots;
    return GameShell(
      title: widget.mode.title,
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _restart(level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) /
                    (board.width + (hasSections ? .65 : 0)),
                (height - 173) / board.height,
              ),
            );
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        widget.mode.description,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (isCube || isRobot)
                      Wrap(
                        spacing: 4,
                        alignment: WrapAlignment.center,
                        children: [
                          for (
                            var i = 0;
                            i < (isCube ? board.depth : board.snapshots.length);
                            i++
                          )
                            ChoiceChip(
                              key: ValueKey('loop-editor-view-$i'),
                              label: Text(
                                isCube
                                    ? '${L.t('spatialCubeLayer')} ${i + 1}'
                                    : '${i * 5}',
                              ),
                              selected: _view == i,
                              onSelected: (_) => setState(() => _view = i),
                            ),
                        ],
                      ),
                    const SizedBox(height: 5),
                    _loopEditorField(
                      context,
                      widget.mode,
                      board,
                      unit,
                      _path,
                      _view,
                      onTap: _won ? null : _tap,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${L.t('level')} ${index + 1}/${_boards.length} · '
                      '${_path.length}${board.target > 0 ? '/${board.target}' : ''}',
                    ),
                    if (_path.length >= 4 && !_won && !_wrong)
                      Text(L.t('spatialSnakeClose')),
                    if (_wrong) Text(L.t('spatialCutCheckFailed')),
                    if (_settled)
                      TextButton(
                        onPressed: () => _restart(
                          index == _boards.length - 1 ? index : index + 1,
                        ),
                        child: Text(
                          L.t(
                            index == _boards.length - 1 ? 'retry' : 'nextLabel',
                          ),
                        ),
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
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _path.isEmpty
                      ? null
                      : () => setState(() {
                          _path.removeLast();
                          _wrong = false;
                        }),
                ),
                AuxAction(
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _restart(index),
                ),
              ],
            ),
    );
  }
}

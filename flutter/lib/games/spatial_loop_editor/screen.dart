import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/hinted_board.dart';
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
  String get ruleKey => switch (this) {
    sections => 'spatialSectionSnakeRules',
    city => 'spatialCityWallRules',
    robots => 'spatialRobotLoopRules',
    cube => 'spatialCubeNumberLoopRules',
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
  if (!canCloseLoopEditor(board, path)) {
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

bool canCloseLoopEditor(LoopEditorBoard board, List<int> path) =>
    path.length >= 4 && loopCellsAdjacent(board, path.first, path.last);

Widget _loopEditorField(
  BuildContext context,
  LoopEditorMode mode,
  LoopEditorBoard board,
  double unit,
  List<int> path,
  int view, {
  ValueChanged<int>? onTap,
  bool closed = false,
  bool wrong = false,
}) {
  final colors = GamePlaySurface.boardOf(context);
  final hasSections = mode == LoopEditorMode.sections;
  final isWall = mode == LoopEditorMode.city;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final trailColor = isWall
      ? Color.lerp(colors.onCell, StonePuzzlePalette.pitEdge, dark ? .35 : .72)!
      : hasSections
      ? GameColors.snakeTrail(Theme.of(context).brightness)
      : colors.link;
  final isCube = mode == LoopEditorMode.cube;
  final isRobot = mode == LoopEditorMode.robots;
  const gap = 3.0;
  final tileSide = math.max(0.0, unit - gap);
  if (tileSide == 0) return const SizedBox.shrink();
  final size = board.width * board.height;
  final layer = isCube ? view : 0;
  final layerTint = _cubeLayerColor(colors, layer);
  int cellAt(int tile) => tile + layer * size;
  Offset origin(int index) => Offset(
    (index % size % board.width) * unit,
    (index % size ~/ board.width) * unit,
  );
  Offset middle(int index) =>
      origin(index) + Offset(tileSide / 2, tileSide / 2);
  Rect rect(int index) => origin(index) & Size.square(tileSide);
  final links = <(int, int)>[
    for (var i = 1; i < path.length; i++) (path[i - 1], path[i]),
    if (closed && path.length >= 4) (path.last, path.first),
  ];
  final layerChanges = <int, Set<int>>{};
  for (final (a, b) in links) {
    if (a ~/ size == b ~/ size) continue;
    (layerChanges[a] ??= {}).add(b ~/ size);
    (layerChanges[b] ??= {}).add(a ~/ size);
  }
  final progressFill = Color.alphaBlend(
    trailColor.withValues(alpha: hasSections || isWall ? .23 : .39),
    colors.cell,
  );
  final textStyle = TextStyle(
    color: colors.onCell,
    fontSize: (tileSide * .28).clamp(11, 19).toDouble(),
    fontWeight: FontWeight.w700,
  );
  String figure(int cell) {
    if (isCube) return '${board.values[cell]}';
    final robot = isRobot ? board.snapshots[view].indexOf(cell) : -1;
    return robot >= 0 ? 'ABCDE'[robot] : '';
  }

  Widget card(int tile) {
    final cell = cellAt(tile);
    final selected = path.contains(cell);
    final start = cell == path.firstOrNull;
    final (column, row, _) = _coords(board, cell);
    final mark = figure(cell);
    final plaza = isWall && board.guards.contains(cell);
    final stone = Color.lerp(colors.cell, colors.reward, plaza ? .20 : .08)!;
    final active =
        onTap != null &&
        (start
            ? canCloseLoopEditor(board, path)
            : canContinueLoop(mode, board, path, cell));
    return Positioned.fromRect(
      rect: rect(tile),
      child: Semantics(
        label: [
          '${row + 1}, ${column + 1}',
          if (mark.isNotEmpty) mark,
          if (board.guards.contains(cell)) L.t('numberRunGuard'),
          if (start) L.t('spatialUniqueStart'),
        ].join(', '),
        selected: selected,
        child: OutlinedButton(
          key: ValueKey('loop-editor-cell-$cell'),
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: start
                ? progressFill
                : isWall
                ? stone
                : colors.cell,
            disabledBackgroundColor: selected
                ? progressFill
                : isWall
                ? stone
                : colors.cellAlt,
            side: BorderSide(
              color: start && wrong
                  ? colors.wrong
                  : start || (active && path.isNotEmpty)
                  ? colors.selected
                  : colors.boardLine,
              width: start ? 2.0 : 1.0,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          onPressed: active ? () => onTap(cell) : null,
          child: isCube
              ? CustomPaint(
                  key: ValueKey('loop-cube-face-$cell'),
                  painter: _CubeFace(colors, layerTint, selected),
                  child: const SizedBox.expand(),
                )
              : const SizedBox.expand(),
        ),
      ),
    );
  }

  Widget labelAt(int tile) {
    final cell = cellAt(tile);
    final selected = path.contains(cell);
    final guard = board.guards.contains(cell);
    final label = figure(cell);
    final changes = layerChanges[cell];
    return Positioned.fromRect(
      rect: rect(tile),
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: Stack(
            children: [
              if (label.isNotEmpty || guard)
                Align(
                  alignment: selected
                      ? const Alignment(.82, -.76)
                      : Alignment.center,
                  child: guard
                      ? Icon(
                          isWall ? Icons.castle_rounded : Icons.shield_outlined,
                          size: tileSide * (selected ? .26 : .48),
                          color: colors.onCell,
                        )
                      : isRobot
                      ? _RobotMarker(
                          label: label,
                          size: tileSide * (selected ? .31 : .63),
                          roles: colors,
                        )
                      : Text(
                          label,
                          style: selected
                              ? textStyle.copyWith(
                                  fontSize: textStyle.fontSize! * .81,
                                )
                              : textStyle,
                        ),
                ),
              if (changes != null)
                Align(
                  alignment: const Alignment(-.68, .68),
                  child: Icon(
                    changes.length > 1
                        ? Icons.layers_outlined
                        : changes.single > layer
                        ? Icons.arrow_upward
                        : Icons.arrow_downward,
                    color: colors.onCell,
                    size: tileSide * .30,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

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
                child: Text(
                  '$size',
                  style: textStyle,
                  textAlign: TextAlign.center,
                ),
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
            child: Stack(
              children: [
                for (var tile = 0; tile < size; tile++) card(tile),
                if (path.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        key: const ValueKey('loop-editor-trail'),
                        painter: _LoopTrailPainter(
                          [
                            for (final (a, b) in links)
                              if (a ~/ size == layer && b ~/ size == layer)
                                (middle(a), middle(b)),
                          ],
                          path.first ~/ size == layer
                              ? middle(path.first)
                              : null,
                          trailColor,
                          colors.onStrong,
                          tileSide * .23,
                          masonry: isWall,
                          head: hasSections && !closed && path.length > 1
                              ? (
                                  middle(path[path.length - 2]),
                                  middle(path.last),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                for (var tile = 0; tile < size; tile++) labelAt(tile),
              ],
            ),
          ),
          if (hasSections)
            Column(
              children: [
                for (final size in board.rows)
                  SizedBox(
                    width: unit * .65,
                    height: unit,
                    child: Center(child: Text('$size', style: textStyle)),
                  ),
              ],
            ),
        ],
      ),
    ],
  );
}

Color _cubeLayerColor(GameColors colors, int layer) =>
    [colors.link, colors.reward, colors.correct, colors.hint][layer % 4];

class _CubeFace extends CustomPainter {
  const _CubeFace(this.colors, this.tint, this.selected);

  final GameColors colors;
  final Color tint;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rim = (w * .13).clamp(2.0, 9.0);
    final front = Rect.fromLTRB(2, 2, w - rim, h - rim);
    final brush = Paint();
    canvas.drawPath(
      Path()
        ..moveTo(front.right, front.top)
        ..lineTo(w - 2, front.top + rim - 2)
        ..lineTo(w - 2, h - 2)
        ..lineTo(front.right, front.bottom)
        ..close(),
      brush..color = Color.lerp(colors.cellAlt, tint, selected ? .66 : .45)!,
    );
    canvas.drawPath(
      Path()
        ..moveTo(front.left, front.bottom)
        ..lineTo(front.right, front.bottom)
        ..lineTo(w - 2, h - 2)
        ..lineTo(front.left + rim, h - 2)
        ..close(),
      brush..color = Color.lerp(colors.cellAlt, tint, .55)!,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(front, const Radius.circular(4)),
      brush..color = Color.lerp(colors.cell, tint, selected ? .26 : .13)!,
    );
  }

  @override
  bool shouldRepaint(_CubeFace old) =>
      old.colors != colors || old.tint != tint || old.selected != selected;
}

/// A layer key shows the same stack of horizontal faces; it does not reveal
/// a solution or alter how the player moves across a seam.
class _CubeLayerIcon extends CustomPainter {
  const _CubeLayerIcon(this.colors, this.depth, this.active);

  final GameColors colors;
  final int depth, active;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.height * .48) / depth;
    for (var i = 0; i < depth; i++) {
      final y = size.height * .64 - step * i;
      final face = Path()
        ..moveTo(1, y)
        ..lineTo(size.width / 2, y - size.height * .18)
        ..lineTo(size.width - 1, y)
        ..lineTo(size.width / 2, y + size.height * .18)
        ..close();
      canvas.drawPath(
        face,
        Paint()
          ..color = Color.lerp(
            colors.cell,
            _cubeLayerColor(colors, i),
            i == active ? .75 : .25,
          )!,
      );
      canvas.drawPath(
        face,
        Paint()
          ..color = i == active ? colors.onCell : colors.boardLineStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == active ? 1.5 : .8,
      );
    }
  }

  @override
  bool shouldRepaint(_CubeLayerIcon old) =>
      old.colors != colors || old.depth != depth || old.active != active;
}

class _CubeRoutePreview extends CustomPainter {
  const _CubeRoutePreview(this.board, this.active, this.path, this.colors);

  final LoopEditorBoard board;
  final int active;
  final List<int> path;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = board.width, h = board.height, depth = board.depth;
    final top = (depth - 1) * .92;
    final spanX = (w + h) * .68, spanY = (w + h) * .34 + top;
    final scale = math.min(
      (size.width - 16) / spanX,
      (size.height - 14) / spanY,
    );
    final pad = Offset(
      (size.width - spanX * scale) / 2,
      (size.height - spanY * scale) / 2,
    );
    Offset p(double x, double y, int layer) =>
        pad +
        Offset(
          ((x - y + h) * .68) * scale,
          ((x + y) * .34 + top - layer * .92) * scale,
        );
    final ink = Paint()..strokeWidth = 1;
    for (final (x, y) in [
      (0.0, 0.0),
      (w.toDouble(), 0.0),
      (0.0, h.toDouble()),
      (w.toDouble(), h.toDouble()),
    ]) {
      canvas.drawLine(
        p(x, y, 0),
        p(x, y, depth - 1),
        ink..color = colors.boardLineStrong,
      );
    }
    for (var z = 0; z < depth; z++) {
      final corners = [
        p(0, 0, z),
        p(w.toDouble(), 0, z),
        p(w.toDouble(), h.toDouble(), z),
        p(0, h.toDouble(), z),
      ];
      final plane = Path()..addPolygon(corners, true);
      final tint = _cubeLayerColor(colors, z);
      canvas.drawPath(
        plane,
        ink
          ..style = PaintingStyle.fill
          ..color = Color.lerp(
            colors.cell,
            tint,
            z == active ? .42 : .16,
          )!.withValues(alpha: z == active ? .94 : .67),
      );
      canvas.drawPath(
        plane,
        ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = z == active ? 2 : 1
          ..color = z == active ? tint : colors.boardLineStrong,
      );
      ink
        ..color = colors.boardLineStrong.withValues(alpha: .53)
        ..strokeWidth = .75;
      for (var x = 1; x < w; x++) {
        canvas.drawLine(
          p(x.toDouble(), 0, z),
          p(x.toDouble(), h.toDouble(), z),
          ink,
        );
      }
      for (var y = 1; y < h; y++) {
        canvas.drawLine(
          p(0, y.toDouble(), z),
          p(w.toDouble(), y.toDouble(), z),
          ink,
        );
      }
    }
    Offset center(int index) {
      final (x, y, z) = _coords(board, index);
      return p(x + .5, y + .5, z);
    }

    for (var i = 1; i < path.length; i++) {
      final a = center(path[i - 1]), b = center(path[i]);
      canvas.drawLine(
        a,
        b,
        ink
          ..color = colors.cell
          ..strokeWidth = 5,
      );
      canvas.drawLine(
        a,
        b,
        ink
          ..color = colors.selected
          ..strokeWidth = 2.8,
      );
    }
    for (final index in path) {
      canvas.drawCircle(
        center(index),
        3.2,
        ink
          ..color = colors.selected
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(_CubeRoutePreview old) =>
      old.board != board ||
      old.active != active ||
      old.path != path ||
      old.colors != colors;
}

class _RobotMarker extends StatelessWidget {
  const _RobotMarker({
    required this.label,
    required this.size,
    required this.roles,
  });

  final String label;
  final double size;
  final GameColors roles;

  @override
  Widget build(BuildContext context) {
    final accents = [
      roles.link,
      roles.correct,
      roles.hint,
      roles.reward,
      roles.wrong,
    ];
    final accent = accents['ABCDE'.indexOf(label)];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .22),
        border: Border.all(color: accent),
        color: Color.lerp(roles.cell, accent, .23),
      ),
      // На крошечном превью строка текста выше клетки на пиксель: вид тот же, без ошибки раскладки.
      child: OverflowBox(
        alignment: Alignment.topCenter,
        maxHeight: double.infinity,
        child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.smart_toy_rounded, size: size * .48, color: roles.onCell),
          Text(
            label,
            style: TextStyle(
              color: roles.onCell,
              fontWeight: FontWeight.w900,
              fontSize: size * .29,
              height: 1,
            ),
          ),
        ],
      )),
    );
  }
}

class _LoopTrailPainter extends CustomPainter {
  const _LoopTrailPainter(
    this.segments,
    this.start,
    this.color,
    this.center,
    this.width, {
    this.head,
    this.masonry = false,
  });
  final List<(Offset, Offset)> segments;
  final Offset? start;
  final Color color, center;
  final double width;
  final (Offset, Offset)? head;
  final bool masonry;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..color = color
      ..strokeWidth = masonry ? width * 1.33 : width
      ..strokeCap = masonry ? StrokeCap.square : StrokeCap.round;
    for (final (from, to) in segments) {
      canvas.drawLine(from, to, brush);
    }
    if (masonry) {
      final mortar = Paint()
        ..color = center.withValues(alpha: .65)
        ..strokeWidth = width * .085;
      for (final (from, to) in segments) {
        final toward = (to - from) / (to - from).distance;
        final across = Offset(-toward.dy, toward.dx) * (width * .61);
        canvas.drawLine(from, to, mortar);
        for (final (along, side) in [(.22, 1), (.52, -1), (.82, 1)]) {
          final joint = Offset.lerp(from, to, along)!;
          canvas.drawLine(joint, joint + across * side.toDouble(), mortar);
        }
      }
    }
    if (start case final dot?) {
      if (masonry) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: dot,
              width: width * 1.6,
              height: width * 1.6,
            ),
            Radius.circular(width * .20),
          ),
          brush,
        );
      } else {
        canvas.drawCircle(dot, width * .86, brush);
      }
      canvas.drawCircle(dot, width * .32, Paint()..color = center);
    }
    if (head case (final previous, final tip)) {
      final look = (tip - previous) / (tip - previous).distance;
      final across = Offset(-look.dy, look.dx);
      canvas.drawOval(
        Rect.fromCenter(center: tip, width: width * 1.28, height: width * 1.28),
        brush,
      );
      final eye = Paint()..color = center;
      for (final side in [-1, 1]) {
        canvas.drawCircle(
          tip + look * (width * .19) + across * (side * width * .24),
          width * .12,
          eye,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LoopTrailPainter old) =>
      old.segments != segments ||
      old.start != start ||
      old.head != head ||
      old.masonry != masonry ||
      old.color != color ||
      old.center != center ||
      old.width != width;
}

NativeSpatialLesson loopEditorLesson(LoopEditorMode mode) {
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
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: widget.mode == LoopEditorMode.sections,
  );
  LoopEditorBoard get _board => _boards[_index!];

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
    if (mounted) _restart(_ladder.level - 1);
  }

  void _restart(int i) {
    LessonUsed.reset();
    _completion.reset();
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
      if (!canCloseLoopEditor(_board, _path)) return;
      setState(() {
        _won = solvedLoopEditor(widget.mode, _board, _path);
        _wrong = !_won;
      });
      if (_won) {
        await _completion.saveInlineWin(stars: 3);
        if (mounted) setState(() => _settled = true);
      } else {
        await _completion.rejectBoard();
      }
    } else if (canContinueLoop(widget.mode, _board, _path, cell)) {
      setState(() {
        _path.add(cell);
        _completion.editAccepted();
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
    nativeLesson: () => loopEditorLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final hasSections = widget.mode == LoopEditorMode.sections;
    final isWall = widget.mode == LoopEditorMode.city;
    final isCube = widget.mode == LoopEditorMode.cube;
    final isRobot = widget.mode == LoopEditorMode.robots;
    return GameShell(
      title: widget.mode.title,
      auroraTransparentField: true,
      onRules: () => showGameRules(
        context,
        title: widget.mode.title,
        ruleKey: widget.mode.ruleKey,
      ),
      hud: [
        if (index != null) ...[
          HudItem(
            label: L.t('level'),
            value: '${index + 1}/${_boards.length}',
            icon: Icons.stacked_bar_chart,
            meaning: HudMeaning.level,
          ),
          HudItem(
            label: L.t('navigatorHexCells'),
            value:
                '${_path.length}${_board.target > 0 ? '/${_board.target}' : ''}',
            widthSample: '88/88',
            icon: Icons.grid_on,
          ),
        ],
      ],
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _restart(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _restart(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.min(
              board.width <= 3 || isWall || isRobot || isCube ? 82.0 : 66.0,
              math.min(
                (constraints.maxWidth - 24) /
                    (board.width + (hasSections ? .65 : 0)),
                math.max(
                  40.0,
                  (height -
                          (isCube
                              ? 195
                              : isRobot
                              ? 96
                              : 60)) /
                      board.height,
                ),
              ),
            );
            final colors = GamePlaySurface.boardOf(context);
            final hint = _wrong
                ? L.t('spatialCutCheckFailed')
                : !_won && canCloseLoopEditor(board, _path)
                ? L.t('spatialSnakeClose')
                : hasSections
                ? L.t('spatialSectionSnakeHint')
                : L.t('spatialLoopEditorDrawHint');
            return SpatialHintedBoard(
              hint: hint,
              hintKey: const ValueKey('loop-editor-inline-rule'),
              board: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isCube)
                    ExcludeSemantics(
                      child: CustomPaint(
                        key: const ValueKey('loop-cube-overview'),
                        size: const Size(150, 92),
                        painter: _CubeRoutePreview(
                          board,
                          _view,
                          List.of(_path),
                          colors,
                        ),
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
                            avatar: isCube
                                ? SizedBox.square(
                                    dimension: 21,
                                    child: CustomPaint(
                                      painter: _CubeLayerIcon(
                                        colors,
                                        board.depth,
                                        i,
                                      ),
                                    ),
                                  )
                                : null,
                            label: Text(
                              isCube
                                  ? '${L.t('spatialCubeLayer')} ${i + 1}'
                                  : '${i * 5}',
                            ),
                            backgroundColor: colors.cell,
                            selectedColor: colors.cellAlt,
                            labelStyle: TextStyle(color: colors.onCell),
                            side: BorderSide(
                              color: _view == i
                                  ? colors.selected
                                  : colors.boardLine,
                            ),
                            selected: _view == i,
                            onSelected: (_) => setState(() => _view = i),
                          ),
                      ],
                    ),
                  if (isCube || isRobot) const SizedBox(height: 8),
                  _loopEditorField(
                    context,
                    widget.mode,
                    board,
                    unit,
                    _path,
                    _view,
                    onTap: _won ? null : _tap,
                    closed: _won,
                    wrong: _wrong,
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
                  onPressed: _won || _path.isEmpty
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
                  onPressed: _won && !_settled ? null : () => _restart(index),
                ),
              ],
            ),
    );
  }
}

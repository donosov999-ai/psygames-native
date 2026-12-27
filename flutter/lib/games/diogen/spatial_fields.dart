import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../spatial_hub/native_lesson.dart';
import 'bank.dart';
import 'boards.dart';
import 'robot_calculator.dart';
import 'rolling_maze.dart';

class DiogenRobotField extends StatelessWidget {
  const DiogenRobotField({
    super.key,
    required this.puzzle,
    required this.commands,
    required this.frame,
    this.activeCommand,
    this.target,
  });

  final RobotPuzzle puzzle;
  final List<int> commands;
  final int frame;
  final int? activeCommand;
  final int? target;

  static const arrows = [
    Icons.arrow_upward_rounded,
    Icons.arrow_forward_rounded,
    Icons.arrow_downward_rounded,
    Icons.arrow_back_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final path = puzzle.run(commands);
    final position = path[frame.clamp(0, path.length - 1)];
    final palette = Theme.of(context).colorScheme;
    return Column(
      children: [
        Wrap(
          key: const Key('diogen-program'),
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.center,
          spacing: 4,
          children: [
            for (final (index, move) in commands.indexed)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: index == activeCommand
                      ? palette.primaryContainer
                      : palette.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(arrows[move], size: 18),
                ),
              ),
            const Icon(Icons.repeat_rounded, size: 18),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) => DiogenGrid(
              n: puzzle.n,
              height: box.maxHeight,
              selected: position,
              tile: (i) => i == position
                  ? L.t('diogenRobot')
                  : i == puzzle.finish
                  ? '⚑'
                  : puzzle.walls.contains(i)
                  ? '■'
                  : '',
              cellIcon: (i) => i == position
                  ? Icons.smart_toy_outlined
                  : i == puzzle.finish
                  ? Icons.flag_rounded
                  : puzzle.walls.contains(i)
                  ? Icons.square_rounded
                  : i == puzzle.start
                  ? Icons.radio_button_unchecked
                  : null,
              color: (i, scheme) => puzzle.walls.contains(i)
                  ? scheme.surfaceContainerHighest
                  : i == puzzle.finish
                  ? scheme.tertiaryContainer
                  : null,
              border: (i, scheme) => i == target
                  ? Border.all(color: scheme.tertiary, width: 3)
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class DiogenMazeField extends StatelessWidget {
  const DiogenMazeField({
    super.key,
    required this.maze,
    required this.pose,
    required this.obstacles,
    required this.height,
    this.highlight,
    this.onTap,
  });

  final RollingMaze maze;
  final List<Voxel> pose;
  final Set<int> obstacles;
  final double height;
  final int? highlight;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final goals = maze.footprint(maze.finish);
    final heights = <int, int>{};
    for (final cube in pose) {
      final i = maze.size * cube.y + cube.x;
      heights[i] = math.max(heights[i] ?? 0, cube.z + 1);
    }
    return DiogenGrid(
      n: maze.size,
      height: height,
      onTap: onTap,
      tile: (i) => obstacles.contains(i)
          ? '■'
          : heights.containsKey(i)
          ? '${heights[i]}'
          : goals.contains(i)
          ? '⚑'
          : '',
      cellIcon: (i) => obstacles.contains(i)
          ? Icons.square_rounded
          : !heights.containsKey(i) && goals.contains(i)
          ? Icons.flag_rounded
          : null,
      color: (i, s) => obstacles.contains(i)
          ? s.errorContainer
          : heights.containsKey(i)
          ? s.primaryContainer
          : goals.contains(i)
          ? s.tertiaryContainer
          : null,
      border: (i, scheme) =>
          i == highlight ? Border.all(color: scheme.tertiary, width: 3) : null,
    );
  }
}

NativeSpatialLesson robotLesson() {
  const example = RobotPuzzle(3, 6, 8, {3, 4}, 4);
  const program = [0, 1];
  SpatialLessonFrame frame(
    String explanation,
    int number,
    int active,
    int target,
  ) => (
    explanation: explanation,
    field: (_, _) => DiogenRobotField(
      puzzle: example,
      commands: program,
      frame: number,
      activeCommand: active,
      target: target,
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialRobotLessonQueue'), 0, 0, 3),
    frame(L.t('spatialRobotLessonBlocked'), 1, 0, 3),
    frame(L.t('spatialRobotLessonMove'), 2, 1, 7),
    frame(L.t('spatialRobotLessonRepeat'), 4, 1, 8),
  ]);
}

NativeSpatialLesson mazeLesson() {
  final maze = rollingMaze;
  final original = maze.shortestPath(const {})!;
  final delay = Iterable<int>.generate(maze.size * maze.size)
      .where((cell) => !maze.blockedCells.contains(cell))
      .map((cell) => (cell: cell, path: maze.shortestPath({cell})))
      .firstWhere((e) => (e.path?.length ?? 0) > original.length);
  SpatialLessonFrame frame(
    String explanation,
    List<Voxel> pose, {
    Set<int> obstacles = const {},
    int? focus,
  }) => (
    explanation: explanation,
    field: (_, side) => DiogenMazeField(
      maze: maze,
      pose: pose,
      obstacles: obstacles,
      height: side,
      highlight: focus,
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialMazeLessonRead'), maze.start),
    frame(L.t('spatialMazeLessonRoll'), original[1]),
    frame(
      L.f('spatialMazeLessonDetour', {
        'before': '${original.length - 1}',
        'after': '${delay.path!.length - 1}',
      }),
      maze.start,
      obstacles: {delay.cell},
      focus: delay.cell,
    ),
  ]);
}

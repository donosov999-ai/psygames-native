import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';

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
    final palette = GamePlaySurface.boardOf(context);
    final goals = _heights(maze.finish);
    final heights = _heights(pose);
    return LayoutBuilder(
      builder: (context, bounds) {
        final side = (math.min(height, bounds.maxWidth) - 8).clamp(0.0, 500.0);
        final cell = side / maze.size;
        return Center(
          child: SizedBox.square(
            dimension: side,
            child: GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: maze.size,
              ),
              itemCount: maze.size * maze.size,
              itemBuilder: (context, i) {
                final wall = obstacles.contains(i);
                final level = heights[i];
                final goal = goals[i];
                final active = i == highlight;
                final label = [
                  if (wall) L.t('spatialMazeObstacle'),
                  if (level != null)
                    L.f('spatialMazeHeight', {'height': '$level'}),
                  if (goal != null) L.f('spatialMazeGoal', {'height': '$goal'}),
                ].join(', ');
                final tap = onTap;
                return Semantics(
                  button: tap != null,
                  selected: active || wall,
                  label: L.f('diogenCell', {
                    'row': '${i ~/ maze.size + 1}',
                    'col': '${i % maze.size + 1}',
                    'value': label,
                  }),
                  child: ExcludeSemantics(
                    child: Material(
                      color: goal == null
                          ? ((i ~/ maze.size + i % maze.size).isEven
                                ? palette.cell
                                : palette.cellAlt)
                          : Color.lerp(palette.cell, palette.correct, .25)!,
                      child: InkWell(
                        key: Key('diogen-cell-$i'),
                        onTap: tap == null ? null : () => tap(i),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: active
                                  ? palette.selected
                                  : goal == null
                                  ? palette.boardLine
                                  : palette.correct,
                              width: active
                                  ? 2.5
                                  : goal == null
                                  ? .5
                                  : 1.4,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (wall || level != null)
                                CustomPaint(
                                  size: Size.square(cell * .75),
                                  painter: _MazeCube(
                                    wall ? palette.muted : palette.link,
                                    wall
                                        ? palette.cellAlt
                                        : Color.lerp(
                                            palette.cell,
                                            palette.link,
                                            .36,
                                          )!,
                                    wall
                                        ? palette.boardLineStrong
                                        : palette.onCell,
                                    wall,
                                  ),
                                ),
                              if (level != null)
                                Padding(
                                  padding: EdgeInsets.only(top: cell * .13),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '$level',
                                      style: TextStyle(
                                        color: palette.onCell,
                                        fontWeight: FontWeight.w700,
                                        fontSize: cell * .36,
                                      ),
                                    ),
                                  ),
                                ),
                              if (goal != null && level == null)
                                Center(
                                  child: FittedBox(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.flag_outlined,
                                          size: cell * .38,
                                          color: palette.onCell,
                                        ),
                                        if (goal > 1)
                                          Text(
                                            '$goal',
                                            style: TextStyle(
                                              fontSize: cell * .31,
                                              color: palette.onCell,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Map<int, int> _heights(List<Voxel> placement) {
    final result = <int, int>{};
    for (final cube in placement) {
      final index = maze.size * cube.y + cube.x;
      result[index] = math.max(result[index] ?? 0, cube.z + 1);
    }
    return result;
  }
}

class _MazeCube extends CustomPainter {
  const _MazeCube(this.top, this.front, this.edge, this.wall);
  final Color top, front, edge;
  final bool wall;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final face = Rect.fromLTRB(0, h * .21, w * .80, h);
    final paint = Paint()..color = front;
    canvas.drawRect(face, paint);
    canvas.drawPath(
      Path()..addPolygon([
        Offset(0, h * .21),
        Offset(w * .20, 0),
        Offset(w, 0),
        Offset(w * .80, h * .21),
      ], true),
      paint..color = top,
    );
    canvas.drawPath(
      Path()..addPolygon([
        Offset(w * .80, h * .21),
        Offset(w, 0),
        Offset(w, h * .79),
        Offset(w * .80, h),
      ], true),
      paint..color = edge,
    );
    if (wall) {
      paint
        ..color = edge
        ..strokeWidth = 1.2;
      for (var i = 1; i <= 3; i++) {
        final x = face.width * i / 5;
        canvas.drawLine(
          Offset(x, face.bottom - h * .14),
          Offset(x + w * .24, face.top + h * .14),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MazeCube oldDelegate) =>
      oldDelegate.top != top ||
      oldDelegate.front != front ||
      oldDelegate.edge != edge ||
      oldDelegate.wall != wall;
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

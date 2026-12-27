import 'bank.dart' show mazeTarget, rollingMaze;
import 'rolling_maze.dart';

typedef RollingMazeLevel = ({RollingMaze maze, int target});

/// First entry keeps the original board, level ID and five-wall budget.
final rollingMazeLevels = <RollingMazeLevel>[
  (maze: rollingMaze, target: mazeTarget),
  _level(3, 4, _insetEdge, 18),
  _level(2, 0, _backCorner, 20),
  _level(1, 2, _insetEdge, 22),
  _level(1, 1, _rightEdge, 23),
  _level(2, 1, _insetEdge, 24),
  _level(2, 2, _rightEdge, 25),
  _level(0, 2, _interior, 26),
  _level(0, 2, _upright, 30),
  _level(2, 0, _rightEdge, 35),
];

RollingMazeLevel _level(int x, int y, List<Voxel> goal, int target) =>
    (maze: RollingMaze(6, flatU(x, y), goal), target: target);

const _backCorner = [
  (x: 5, y: 1, z: 0),
  (x: 3, y: 1, z: 0),
  (x: 5, y: 0, z: 0),
  (x: 4, y: 0, z: 0),
  (x: 3, y: 0, z: 0),
];
const _insetEdge = [
  (x: 5, y: 2, z: 0),
  (x: 3, y: 2, z: 0),
  (x: 5, y: 1, z: 0),
  (x: 4, y: 1, z: 0),
  (x: 3, y: 1, z: 0),
];
const _interior = [
  (x: 4, y: 2, z: 0),
  (x: 2, y: 2, z: 0),
  (x: 4, y: 1, z: 0),
  (x: 3, y: 1, z: 0),
  (x: 2, y: 1, z: 0),
];
const _rightEdge = [
  (x: 4, y: 1, z: 0),
  (x: 4, y: 3, z: 0),
  (x: 5, y: 1, z: 0),
  (x: 5, y: 2, z: 0),
  (x: 5, y: 3, z: 0),
];
const _upright = [
  (x: 4, y: 1, z: 1),
  (x: 4, y: 3, z: 1),
  (x: 4, y: 1, z: 0),
  (x: 4, y: 2, z: 0),
  (x: 4, y: 3, z: 0),
];

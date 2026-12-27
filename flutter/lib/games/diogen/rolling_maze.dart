import 'dart:math' as math;

typedef Voxel = ({int x, int y, int z});

enum RollDirection { north, east, south, west }

List<Voxel> flatU(int x, int y) => [
  (x: x, y: y, z: 0),
  (x: x + 2, y: y, z: 0),
  (x: x, y: y + 1, z: 0),
  (x: x + 1, y: y + 1, z: 0),
  (x: x + 2, y: y + 1, z: 0),
];

/// A state is the exact set of occupied cubes, including height and orientation.
class RollingMaze {
  RollingMaze(this.size, this.start, this.finish);

  final int size;
  final List<Voxel> start, finish;
  final _states = <String, List<Voxel>>{};
  final _edges =
      <String, List<({String to, int blocked, RollDirection move})>>{};

  late final _start = _remember(start);
  late final _finish = _remember(finish);

  Set<int> footprint(List<Voxel> pose) => {
    for (final cube in pose) cube.y * size + cube.x,
  };

  late final blockedCells = {...footprint(start), ...footprint(finish)};

  String _remember(List<Voxel> pose) {
    final positions = [for (final v in pose) (v.z * size + v.y) * size + v.x]
      ..sort();
    final key = positions.join(',');
    _states.putIfAbsent(key, () => pose);
    return key;
  }

  List<({String to, int blocked, RollDirection move})> _from(String key) =>
      _edges.putIfAbsent(
        key,
        () => [
          for (final move in RollDirection.values)
            if (_roll(_states[key]!, move) case final edge?)
              (to: _remember(edge.pose), blocked: edge.blocked, move: move),
        ],
      );

  List<List<Voxel>>? shortestPath(Set<int> obstacles) {
    if (obstacles.any(
      (i) => i < 0 || i >= size * size || blockedCells.contains(i),
    )) {
      return null;
    }
    final bits = obstacles.fold<int>(0, (mask, cell) => mask | (1 << cell));
    final paths = <String, String?>{_start: null};
    final queue = [_start];
    for (var i = 0; i < queue.length; i++) {
      final key = queue[i];
      if (key == _finish) {
        final result = <List<Voxel>>[];
        for (String? state = key; state != null; state = paths[state]) {
          result.add(_states[state]!);
        }
        return result.reversed.toList();
      }
      for (final edge in _from(key)) {
        if (edge.blocked & bits != 0 || paths.containsKey(edge.to)) continue;
        paths[edge.to] = key;
        queue.add(edge.to);
      }
    }
    return null;
  }

  ({List<Voxel> pose, int blocked})? _roll(
    List<Voxel> pose,
    RollDirection move,
  ) {
    final horizontal = move == RollDirection.east || move == RollDirection.west;
    final sign = move == RollDirection.east || move == RollDirection.south
        ? 1
        : -1;
    int primary(Voxel v) => horizontal ? v.x : v.y;
    int cross(Voxel v) => horizontal ? v.y : v.x;
    double u(Voxel v) => sign * (primary(v) + .5);
    final pivot = pose
        .where((v) => v.z == 0)
        .map((v) => u(v) + .5)
        .reduce(math.max);
    final moved = <Voxel>[];
    var blocked = 0;
    for (final cube in pose) {
      final a = u(cube) - pivot, b = cube.z + .5;
      for (final dx in [-.5, .5]) {
        for (final dz in [-.5, .5]) {
          final (lo, hi) = _range(a + dx, b + dz);
          final startOfBoard = sign < 0 ? -size : 0;
          final endOfBoard = sign < 0 ? 0 : size;
          if (pivot + lo < startOfBoard - _eps ||
              pivot + hi > endOfBoard + _eps ||
              _range(b + dz, -(a + dx)).$1 < -_eps) {
            return null;
          }
        }
      }
      final along = (sign * (pivot + b) - .5).round();
      final other = cross(cube);
      final level = (-a - .5).round();
      moved.add((
        x: horizontal ? along : other,
        y: horizontal ? other : along,
        z: level,
      ));
      for (var i = 0; i < size; i++) {
        if (_hitsCube(a, b, pivot - sign * (i + .5))) {
          final cell = horizontal ? other * size + i : i * size + other;
          blocked |= 1 << cell;
        }
      }
    }
    return (pose: moved, blocked: blocked);
  }
}

const _eps = 1e-9;
const _quarter = math.pi / 2;

(double, double) _range(double a, double b) {
  var min = math.min(a, b), max = math.max(a, b);
  if (a >= 0 && b >= 0) max = math.sqrt(a * a + b * b);
  if (a <= 0 && b <= 0) min = -math.sqrt(a * a + b * b);
  return (min, max);
}

/// SAT in the plane of rotation. Along the rotation axis the cubes are aligned.
/// Each separating inequality is linear in sin/cos. Between its roots the
/// overlap cannot change, so checking the open intervals also catches a cube
/// picked up or pinned inside the U midway through a roll.
bool _hitsCube(double a, double b, double p) {
  final conditions = <(double, double, double)>[];
  void within(double cos, double sin, double constant) {
    conditions.add((cos - .5, sin - .5, constant - .5));
    conditions.add((-cos - .5, -sin - .5, -constant - .5));
  }

  within(a, b, p);
  within(b, -a, -.5);
  within(p, .5, a);
  within(-.5, p, b);
  if (conditions.any((f) => _range(f.$1, f.$2).$1 + f.$3 >= -_eps)) {
    return false;
  }

  final angles = <double>[0, _quarter];
  for (final (x, y, offset) in conditions) {
    final mag = math.sqrt(x * x + y * y);
    if (mag < _eps || offset.abs() >= mag) continue;
    final phase = math.atan2(y, x);
    final cross = math.acos(-offset / mag);
    for (final base in [phase + cross, phase - cross]) {
      final angle = base % (2 * math.pi);
      if (angle > 0 && angle < _quarter) angles.add(angle);
    }
  }
  angles.sort();
  for (var i = 1; i < angles.length; i++) {
    final t = (angles[i - 1] + angles[i]) / 2;
    final c = math.cos(t), s = math.sin(t);
    if (conditions.every((f) => f.$1 * c + f.$2 * s + f.$3 < -_eps)) {
      return true;
    }
  }
  return false;
}

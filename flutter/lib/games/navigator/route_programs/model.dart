import 'dart:collection';

enum ProgramMode {
  arrows(
    'navigator-arrow-boards',
    'navigator_arrow_boards',
    'programBoardArrows',
  ),
  team('navigator-shared-program', 'navigator_shared_program', 'programShared'),
  gates('navigator-timed-gates', 'navigator_timed_gates', 'programGates'),
  forks(
    'navigator-switching-forks',
    'navigator_switching_forks',
    'programForks',
  );

  const ProgramMode(this.slug, this.gameId, this.key);
  final String slug, gameId, key;
  String get route => '/games/$slug';
  String get rulesKey => '${key}Rules';
}

typedef RobotPosition = ({int cell, int heading});
const headings = '^>v<';
const directions = [(-1, 0), (0, 1), (1, 0), (0, -1)];

enum RobotCommand { forward, left, right }

sealed class ProgramPuzzle {
  const ProgramPuzzle();
}

class RobotGrid {
  RobotGrid(List<String> rows)
    : width = rows.first.length,
      height = rows.length,
      tiles = rows.join() {
    assert(rows.every((row) => row.length == width));
  }
  final int width, height;
  final String tiles;
  late final int goal = tiles.indexOf('G');

  int? step(int cell, int heading) {
    final (dy, dx) = directions[heading];
    final row = cell ~/ width + dy;
    final col = cell % width + dx;
    if (row < 0 || row >= height || col < 0 || col >= width) return null;
    final next = row * width + col;
    return tiles[next] == '#' ? null : next;
  }
}

class ArrowBoard extends ProgramPuzzle {
  ArrowBoard(List<String> rows) : grid = RobotGrid(rows);
  final RobotGrid grid;
  late final List<int> slots = [
    for (var cell = 0; cell < grid.tiles.length; cell++)
      if (grid.tiles[cell] == '?') cell,
  ];

  Map<int, int> orientations(Iterable<int> touches) {
    final arrows = <int, int>{};
    for (final cell in touches) {
      arrows[cell] = ((arrows[cell] ?? -1) + 1) % 4;
    }
    return arrows;
  }

  List<int> trace(Map<int, int> arrows) {
    final path = <int>[];
    final seen = <RobotPosition>{};
    var cell = grid.tiles.indexOf('S');
    var heading = 1;
    while (seen.add((cell: cell, heading: heading))) {
      path.add(cell);
      if (cell == grid.goal) break;
      final value = grid.tiles[cell];
      if (value == '?') {
        if (!arrows.containsKey(cell)) break;
        heading = arrows[cell]!;
      } else if (headings.contains(value)) {
        heading = headings.indexOf(value);
      }
      final next = grid.step(cell, heading);
      if (next == null) break;
      cell = next;
    }
    return path;
  }

  Map<int, int>? findSolution() {
    final arrows = <int, int>{};
    bool search(int i) {
      if (i == slots.length) return trace(arrows).last == grid.goal;
      for (var heading = 0; heading < 4; heading++) {
        arrows[slots[i]] = heading;
        if (search(i + 1)) return true;
      }
      return false;
    }

    return search(0) ? Map.unmodifiable(arrows) : null;
  }
}

class SharedProgram extends ProgramPuzzle {
  SharedProgram(List<String> rows, this.limit) : grid = RobotGrid(rows);
  final RobotGrid grid;
  final int limit;
  late final List<RobotPosition> starts = [
    for (var i = 0; i < grid.tiles.length; i++)
      if (headings.contains(grid.tiles[i]))
        (cell: i, heading: headings.indexOf(grid.tiles[i])),
  ];

  List<RobotPosition> apply(List<RobotPosition> robots, RobotCommand command) =>
      [for (final robot in robots) _applyOne(robot, command)];

  RobotPosition _applyOne(RobotPosition robot, RobotCommand command) {
    if (robot.cell == grid.goal) return (cell: grid.goal, heading: 0);
    var (cell: cell, heading: heading) = robot;
    switch (command) {
      case RobotCommand.forward:
        for (
          var next = grid.step(cell, heading);
          next != null;
          next = grid.step(cell, heading)
        ) {
          cell = next;
          if (cell == grid.goal) return (cell: grid.goal, heading: 0);
        }
      case RobotCommand.left:
        heading = (heading + 3) % 4;
      case RobotCommand.right:
        heading = (heading + 1) % 4;
    }
    return (cell: cell, heading: heading);
  }

  bool finished(List<RobotPosition> robots) =>
      robots.every((robot) => robot.cell == grid.goal);

  List<RobotPosition> run(List<RobotCommand> program) =>
      program.fold(starts, apply);

  List<RobotCommand>? findSolution() {
    final queue =
        Queue<({List<RobotPosition> state, List<RobotCommand> plan})>()
          ..add((state: starts, plan: []));
    final seen = {starts.toString()};
    while (queue.isNotEmpty) {
      final (:state, :plan) = queue.removeFirst();
      if (finished(state)) return plan;
      if (plan.length == limit) continue;
      for (final command in RobotCommand.values) {
        final next = apply(state, command);
        if (seen.add(next.toString())) {
          queue.add((state: next, plan: [...plan, command]));
        }
      }
    }
    return null;
  }
}

typedef TimedCommand = ({bool walk, int count});
typedef TimedPosition = ({int cell, int time});
typedef TimedGoal = ({int time, int commands});

class TimedCorridor extends ProgramPuzzle {
  TimedCorridor(this.gates);

  /// Period of each arrival cell. Zero means open at every time.
  final List<int> gates;
  int get goal => gates.length;
  static const limit = 36;
  static const start = (cell: 0, time: 0);

  bool isOpen(int cell, int time) {
    final period = gates[cell - 1];
    return period == 0 || time % (2 * period) >= period;
  }

  TimedPosition? apply(TimedPosition from, TimedCommand command) {
    if (command.count < 1 || command.count > 3 || from.cell == goal) {
      return null;
    }
    var cell = from.cell;
    var time = from.time;
    for (var i = 0; i < command.count; i++) {
      time++;
      if (time > limit) return null;
      if (!command.walk) continue;
      if (cell == goal) return null;
      cell++;
      if (!isOpen(cell, time)) return null;
    }
    return (cell: cell, time: time);
  }

  TimedPosition? run(List<TimedCommand> program) {
    TimedPosition? current = start;
    for (final command in program) {
      if (current == null) return null;
      current = apply(current, command);
    }
    return current;
  }

  static const commands = <TimedCommand>[
    (walk: false, count: 1),
    (walk: false, count: 2),
    (walk: false, count: 3),
    (walk: true, count: 1),
    (walk: true, count: 2),
    (walk: true, count: 3),
  ];

  List<TimedCommand> _shortestProgram() {
    final arrival = {start: <TimedCommand>[]};
    for (var time = 0; time <= limit; time++) {
      final solution = arrival[(cell: goal, time: time)];
      if (solution != null) return List.unmodifiable(solution);
      for (var cell = 0; cell < goal; cell++) {
        final from = (cell: cell, time: time);
        final prefix = arrival[from];
        if (prefix == null) continue;
        for (final command in commands) {
          final next = apply(from, command);
          if (next == null) continue;
          final previous = arrival[next];
          if (previous == null || prefix.length + 1 < previous.length) {
            arrival[next] = [...prefix, command];
          }
        }
      }
    }
    throw StateError('Unreachable timed corridor');
  }

  late final List<TimedCommand> solution = _shortestProgram();
  late final TimedGoal target = (
    time: run(solution)!.time,
    commands: solution.length,
  );

  bool won(List<TimedCommand> plan) {
    final end = run(plan);
    if (end == null || end.cell != goal) return false;
    final optimum = target;
    return end.time == optimum.time && plan.length == optimum.commands;
  }
}

class SwitchingForks extends ProgramPuzzle {
  const SwitchingForks(this.depth, this.observations);
  final int depth;
  final List<int> observations;
  int get exits => 1 << depth;

  ({int exit, int mask}) drop(int mask) {
    var node = 0;
    for (var row = 0; row < depth; row++) {
      final right = mask & (1 << node) != 0;
      mask ^= 1 << node;
      node = node * 2 + (right ? 2 : 1);
    }
    return (exit: node - (exits - 1) + 1, mask: mask);
  }

  Set<int> possibleExits() {
    final result = <int>{};
    for (var mask = 0; mask < 1 << (exits - 1); mask++) {
      var state = mask;
      var matches = true;
      for (final expected in observations) {
        final next = drop(state);
        if (expected != next.exit) {
          matches = false;
          break;
        }
        state = next.mask;
      }
      if (matches) result.add(drop(state).exit);
    }
    return result;
  }
}

final programBoards = <ProgramMode, List<ProgramPuzzle>>{
  ProgramMode.arrows: [
    ArrowBoard(['S?##', '.v..', '.?G.']),
    ArrowBoard(['S?..', '#?v#', '##?G']),
    ArrowBoard(['S?###', '#?>>v', '##.#?', '##v.?', '##G..']),
  ],
  ProgramMode.team: [
    SharedProgram(['G...', '....', '^#.#', '##^.'], 3),
    SharedProgram(['G#..', '>.##', '^...', '.#.#'], 4),
    SharedProgram(['..##.', '..v#.', '.#v..', '..#.G', '..#..'], 5),
    SharedProgram(['...#.', '....#', 'Gv.#.', '>#...', '..v#.'], 6),
  ],
  ProgramMode.gates: [
    TimedCorridor([0, 2, 0, 3]),
    TimedCorridor([2, 0, 3, 2, 0]),
    TimedCorridor([3, 0, 2, 4, 0, 3]),
  ],
  ProgramMode.forks: const [
    SwitchingForks(2, [1, 3, 2]),
    SwitchingForks(2, [2, 3, 1, 4]),
    SwitchingForks(3, [1, 7, 3, 5, 2, 8, 4]),
  ],
};

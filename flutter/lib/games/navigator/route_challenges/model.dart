import 'dart:collection';

enum RouteChallenge {
  leftOnly('navigator-left-turns', 'navigator_left_turns', 'navigationLeft'),
  safeTunnels(
    'navigator-safe-tunnels',
    'navigator_safe_tunnels',
    'navigationSafe',
  );

  const RouteChallenge(this.slug, this.gameId, this.textKey);

  final String slug;
  final String gameId;
  final String textKey;

  String get route => '/games/$slug';
  String get rulesKey => '${textKey}Rules';
}

typedef RoutePosition = ({int cell, int heading});

class RouteChallengeBoard {
  RouteChallengeBoard(this.mode, List<String> layout)
    : width = layout.first.length,
      height = layout.length,
      _tiles = layout.join() {
    assert(layout.every((row) => row.length == width));
  }

  final RouteChallenge mode;
  final int width, height;
  final String _tiles;
  int get count => width * height;
  bool isFloor(int cell) => cell >= 0 && cell < count && _tiles[cell] != '#';
  late final int goal = _tiles.indexOf('G');
  late final RoutePosition start = switch (mode) {
    RouteChallenge.leftOnly => (
      cell: _tiles.indexOf(RegExp(r'[\^>v<]')),
      heading: '^>v<'.indexOf(_tiles[_tiles.indexOf(RegExp(r'[\^>v<]'))]),
    ),
    RouteChallenge.safeTunnels => (cell: _tiles.indexOf('S'), heading: 0),
  };

  static const _directions = [(-1, 0), (0, 1), (1, 0), (0, -1)];

  int? neighbor(int cell, int heading) {
    final (dy, dx) = _directions[heading];
    final row = cell ~/ width + dy;
    final col = cell % width + dx;
    if (row < 0 || row >= height || col < 0 || col >= width) return null;
    final next = row * width + col;
    return isFloor(next) ? next : null;
  }

  late final List<int> exits = List.generate(
    count,
    (cell) => !isFloor(cell)
        ? 0
        : _directions.indexed.where((d) => neighbor(cell, d.$1) != null).length,
    growable: false,
  );

  bool unsafe(int cell) =>
      mode == RouteChallenge.safeTunnels &&
      cell != start.cell &&
      cell != goal &&
      exits[cell] >= 3;

  Iterable<RoutePosition> options(RoutePosition from) sync* {
    if (from.cell == goal) return;
    final headings = switch (mode) {
      RouteChallenge.leftOnly => [from.heading, (from.heading + 3) % 4],
      RouteChallenge.safeTunnels => [0, 1, 2, 3],
    };
    for (final heading in headings) {
      final cell = neighbor(from.cell, heading);
      if (cell == null || unsafe(cell)) continue;
      yield (
        cell: cell,
        heading: mode == RouteChallenge.leftOnly ? heading : 0,
      );
    }
  }

  RoutePosition? move(RoutePosition from, int target) =>
      options(from).where((position) => position.cell == target).firstOrNull;

  List<RoutePosition> _shortestPath() {
    final queue = Queue<RoutePosition>()..add(start);
    final parents = <RoutePosition, RoutePosition?>{start: null};
    while (queue.isNotEmpty) {
      final from = queue.removeFirst();
      if (from.cell == goal) {
        final path = <RoutePosition>[];
        for (RoutePosition? at = from; at != null; at = parents[at]) {
          path.add(at);
        }
        return List.unmodifiable(path.reversed);
      }
      for (final next in options(from)) {
        if (parents.containsKey(next)) continue;
        parents[next] = from;
        queue.addLast(next);
      }
    }
    throw StateError('Unreachable goal in ${mode.slug}');
  }

  late final List<RoutePosition> solution = _shortestPath();
  int get minimum => solution.length - 1;

  /// The caller appends only legal moves. All optimal paths are equivalent.
  bool won(List<RoutePosition> path) =>
      path.isNotEmpty &&
      path.last.cell == goal &&
      (mode == RouteChallenge.safeTunnels || path.length - 1 == minimum);
}

const _leftBoards = [
  ['##...', '..G#.', '#.#..', '#...>'],
  ['.....', '...>.', '.....', '...G#', '.#...'],
  ['....##', '#.#...', '>.....', '##..G.', '.....#'],
  ['...#.#', '..#.#.', '..#.G.', '.....#', '..#...', '....v.'],
  ['...<##', '#.#...', '.....#', '......', '...##.', 'G.....'],
  ['#....#', '...G..', '.#..#.', '.....#', '#.#...', '.....>'],
];

const _tunnelBoards = [
  ['G.#.#', '#.##.', '..##.', 'S##.#'],
  ['#.S..', '#.##.', '#.G..', '...##', '..#..'],
  ['#.#...', '.#..#G', '.#.##.', '##.#..', '.#..S.'],
  ['##...#', '#..#.#', '#G#..#', '..#.#.', '#S..##', '..##.#'],
  ['##...#', '##.#G#', '#..#..', '#.#...', '#..#.#', '.#..S#'],
];

final Map<RouteChallenge, List<RouteChallengeBoard>> routeChallengeBoards = {
  for (final mode in RouteChallenge.values)
    mode: List.unmodifiable(
      (mode == RouteChallenge.leftOnly ? _leftBoards : _tunnelBoards).map(
        (layout) => RouteChallengeBoard(mode, layout),
      ),
    ),
};

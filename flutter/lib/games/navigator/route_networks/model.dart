import 'dart:collection';

enum NetworkMode {
  flow('rail-flow', 'networkRailFlow'),
  borders('region-borders', 'networkRegionBorders'),
  layers('layer-crossing', 'networkLayerCrossing'),
  bridges('one-way-back', 'networkBurningBridges'),
  pipes('pipe-budget', 'networkPipeBudget'),
  reverse('reverse-route', 'networkReverse'),
  checkpoint('checkpoint-banks', 'networkCheckpoint'),
  numbered('numbered-drawings', 'networkDrawings'),
  complement('complement-links', 'networkComplement');

  const NetworkMode(this.slug, this.key);
  final String slug, key;
  String get route => '/games/navigator-$slug';
  String get gameId => 'navigator_${slug.replaceAll('-', '_')}';
  String get rulesKey => '${key}Rules';
}

typedef Link = ({int a, int b, int value});
typedef Point = ({double x, double y});

abstract class NetworkBoard {
  const NetworkBoard(this.points, this.links);
  final List<Point> points;
  final List<Link> links;

  List<int> get solution;
  NetworkMove play(List<int> actions);
  bool get selectLinks => false;
  int? get start => null;
  int? get finish => null;
}

class NetworkMove {
  const NetworkMove({
    required this.score,
    required this.target,
    this.usedLinks = const {},
    this.activeNodes = const [],
    this.flow = const [],
    this.won = false,
    this.legal = true,
    this.failed = false,
  });

  final int score, target;
  final Set<int> usedLinks;
  final List<int> activeNodes, flow;
  final bool won, legal, failed;
}

List<Point> _points(List<(double, double)> coords) => [
  for (final (x, y) in coords) (x: x, y: y),
];

List<Link> _links(List<(int, int, int)> tuples) => [
  for (final (a, b, value) in tuples) (a: a, b: b, value: value),
];

bool connects(Link link, int a, int b) =>
    link.a == a && link.b == b || link.a == b && link.b == a;

class RailFlow extends NetworkBoard {
  RailFlow(super.points, super.links);

  @override
  int get start => 0;
  @override
  int get finish => points.length - 1;

  (int, int)? _residual(List<int> used, int a, int b) {
    for (final (i, link) in links.indexed) {
      if (link.a == a && link.b == b && used[i] < link.value) return (i, 1);
      if (link.b == a && link.a == b && used[i] > 0) return (i, -1);
    }
    return null;
  }

  late final (int, List<int>) _optimal = _solve();
  @override
  List<int> get solution => _optimal.$2;

  (int, List<int>) _solve() {
    final used = List.filled(links.length, 0);
    final actions = <int>[];
    var count = 0;
    while (true) {
      final queue = Queue<List<int>>()..add([start]);
      final seen = {start};
      List<int>? route;
      while (queue.isNotEmpty) {
        final path = queue.removeFirst();
        if (path.last == finish) {
          route = path;
          break;
        }
        for (var node = 0; node < points.length; node++) {
          if (_residual(used, path.last, node) != null && seen.add(node)) {
            queue.add([...path, node]);
          }
        }
      }
      if (route == null) return (count, actions);
      actions.addAll(route.skip(1));
      count++;
      for (var i = 1; i < route.length; i++) {
        final (edge, change) = _residual(used, route[i - 1], route[i])!;
        used[edge] += change;
      }
    }
  }

  @override
  NetworkMove play(List<int> actions) {
    final used = List.filled(links.length, 0);
    final path = [start];
    var count = 0;
    var legal = true;
    for (final node in actions) {
      if (path.contains(node) || _residual(used, path.last, node) == null) {
        legal = false;
        break;
      }
      path.add(node);
      if (node != finish) continue;
      for (var i = 1; i < path.length; i++) {
        final (edge, change) = _residual(used, path[i - 1], path[i])!;
        used[edge] += change;
      }
      count++;
      path
        ..clear()
        ..add(start);
    }
    return NetworkMove(
      score: count,
      target: _optimal.$1,
      flow: used,
      activeNodes: path,
      legal: legal,
      won: count == _optimal.$1,
    );
  }
}

class RegionBorders extends NetworkBoard {
  RegionBorders(this.map, int regions)
    : super(
        _points([
          for (var i = 0; i < regions; i++)
            (0.5 + 0.38 * _position(i).$1, 0.5 + 0.38 * _position(i).$2),
        ]),
        _links([
          for (var a = 0; a < regions; a++)
            for (var b = a + 1; b < regions; b++) (a, b, 0),
        ]),
      );

  final List<String> map;
  static (double, double) _position(int i) => (
    const [0.0, 1.0, 0.64, -0.64, -1.0, 0.0][i],
    const [-1.0, -0.3, 0.78, 0.78, -0.3, 1.0][i],
  );

  int region(String letter) => letter.codeUnitAt(0) - 65;

  late final Set<int> _adjacent = {
    for (var y = 0; y < map.length; y++)
      for (var x = 0; x < map[y].length; x++) ...[
        if (x + 1 < map[y].length && map[y][x] != map[y][x + 1])
          _edge(map[y][x], map[y][x + 1]),
        if (y + 1 < map.length && map[y][x] != map[y + 1][x])
          _edge(map[y][x], map[y + 1][x]),
      ],
  };
  int _edge(String first, String second) =>
      links.indexWhere((link) => connects(link, region(first), region(second)));

  @override
  bool get selectLinks => true;
  @override
  List<int> get solution => _adjacent.toList();

  @override
  NetworkMove play(List<int> actions) {
    return _checkLinks(actions, _adjacent);
  }
}

Set<int> toggledLinks(List<int> actions) {
  final chosen = <int>{};
  for (final action in actions) {
    if (!chosen.add(action)) chosen.remove(action);
  }
  return chosen;
}

class LayerCrossing extends NetworkBoard {
  LayerCrossing(this.layers)
    : super(
        _points([
          for (var row = 0; row < layers.length; row++)
            for (var x = 0; x < layers[row].length; x++)
              ((x + 0.5) / layers[row].length, (row + 0.5) / layers.length),
        ]),
        const [],
      );
  final List<String> layers;
  int get width => layers.first.length;

  @override
  int get start => layers.first.indexOf('S');
  @override
  int get finish => (layers.length - 1) * width + layers.last.indexOf('G');

  bool _canStep(int from, int to) =>
      to ~/ width == from ~/ width + 1 &&
      (to % width - from % width).abs() <= 1 &&
      layers[to ~/ width][to % width] != '#';

  @override
  late final List<int> solution = _find(start)!;
  List<int>? _find(int from) {
    if (from == finish) return [];
    final row = from ~/ width + 1;
    if (row >= layers.length) return null;
    for (var x = 0; x < width; x++) {
      final node = row * width + x;
      if (!_canStep(from, node)) continue;
      final suffix = _find(node);
      if (suffix != null) return [node, ...suffix];
    }
    return null;
  }

  @override
  NetworkMove play(List<int> actions) {
    final path = [start];
    var legal = true;
    for (final next in actions) {
      if (!_canStep(path.last, next)) {
        legal = false;
        break;
      }
      path.add(next);
    }
    return NetworkMove(
      score: path.length,
      target: layers.length,
      activeNodes: path,
      legal: legal,
      won: path.last == finish,
      failed: path.last ~/ width == layers.length - 1 && path.last != finish,
    );
  }
}

class BurningBridges extends NetworkBoard {
  BurningBridges(super.points, super.links);
  @override
  int get start => 0;
  @override
  int get finish => points.length - 1;

  late final (int, List<int>) _optimal = _find([start], {});
  @override
  List<int> get solution => _optimal.$2.skip(1).toList();

  (int, List<int>) _find(List<int> path, Set<int> used) {
    if (path.last == finish) return (path.toSet().length, path);
    var best = (0, <int>[]);
    for (final (i, link) in links.indexed) {
      if (used.contains(i) || (link.a != path.last && link.b != path.last)) {
        continue;
      }
      final next = link.a == path.last ? link.b : link.a;
      final attempt = _find([...path, next], {...used, i});
      if (attempt.$1 > best.$1) best = attempt;
    }
    return best;
  }

  @override
  NetworkMove play(List<int> actions) {
    final used = <int>{};
    final path = [start];
    var legal = true;
    for (final next in actions) {
      final edge = links.indexWhere((link) => connects(link, path.last, next));
      if (path.last == finish || edge < 0 || !used.add(edge)) {
        legal = false;
        break;
      }
      path.add(next);
    }
    final score = path.toSet().length;
    final arrived = path.last == finish;
    final blocked = !links.indexed.any(
      (pair) =>
          !used.contains(pair.$1) &&
          (pair.$2.a == path.last || pair.$2.b == path.last),
    );
    return NetworkMove(
      score: score,
      target: _optimal.$1,
      usedLinks: used,
      activeNodes: path,
      legal: legal,
      won: arrived && score == _optimal.$1,
      failed: (arrived && score != _optimal.$1) || (!arrived && blocked),
    );
  }
}

class PipeBudget extends NetworkBoard {
  PipeBudget(super.points, super.links, {this.degreeLimit});
  final int? degreeLimit;
  @override
  bool get selectLinks => true;

  late final (int, List<int>) _optimal = _find(0, []);
  @override
  List<int> get solution => _optimal.$2;

  bool _connected(Iterable<int> indices) {
    final reached = {0};
    var previous = 0;
    while (previous < reached.length) {
      previous = reached.length;
      for (final index in indices) {
        final edge = links[index];
        if (reached.contains(edge.a) || reached.contains(edge.b)) {
          reached.addAll([edge.a, edge.b]);
        }
      }
    }
    return reached.length == points.length;
  }

  bool _withinDegree(Iterable<int> indices) {
    final limit = degreeLimit;
    if (limit == null) return true;
    final degrees = List.filled(points.length, 0);
    for (final i in indices) {
      final edge = links[i];
      if (++degrees[edge.a] > limit || ++degrees[edge.b] > limit) return false;
    }
    return true;
  }

  int _cost(Iterable<int> indices) =>
      indices.fold(0, (sum, index) => sum + links[index].value);

  (int, List<int>) _find(int index, List<int> edges) {
    const impossible = (1 << 30, <int>[]);
    if (edges.length == points.length - 1) {
      if (!_connected(edges) || !_withinDegree(edges)) return impossible;
      return (_cost(edges), edges);
    }
    if (index == links.length) return impossible;
    final include = _find(index + 1, [...edges, index]);
    final omit = _find(index + 1, edges);
    return include.$1 < omit.$1 ? include : omit;
  }

  @override
  NetworkMove play(List<int> actions) {
    final chosen = toggledLinks(actions);
    final cost = _cost(chosen);
    final connected = _connected(chosen);
    final within = _withinDegree(chosen);
    return NetworkMove(
      score: cost,
      target: _optimal.$1,
      usedLinks: chosen,
      won: connected && within && cost == _optimal.$1,
      failed: !within || cost > _optimal.$1,
    );
  }
}

final _five = _points([
  (0.12, 0.49),
  (0.34, 0.17),
  (0.41, 0.76),
  (0.67, 0.31),
  (0.87, 0.64),
]);
final _six = _points([
  (0.10, 0.50),
  (0.29, 0.15),
  (0.27, 0.83),
  (0.65, 0.15),
  (0.62, 0.81),
  (0.91, 0.50),
]);

final networkBoards = <NetworkMode, List<NetworkBoard>>{
  NetworkMode.flow: [
    RailFlow(
      _five,
      _links([
        (0, 1, 2),
        (0, 2, 2),
        (1, 3, 1),
        (1, 2, 1),
        (2, 4, 2),
        (3, 4, 3),
      ]),
    ),
    RailFlow(
      _six,
      _links([
        (0, 1, 1),
        (0, 2, 1),
        (1, 3, 1),
        (1, 4, 1),
        (2, 3, 1),
        (3, 5, 1),
        (4, 5, 1),
      ]),
    ),
    RailFlow(
      _six,
      _links([
        (0, 1, 3),
        (0, 2, 4),
        (1, 2, 1),
        (1, 3, 2),
        (2, 4, 3),
        (3, 4, 1),
        (3, 5, 4),
        (4, 5, 2),
      ]),
    ),
  ],
  NetworkMode.borders: [
    RegionBorders(['AAAAB', 'AACCB', 'DCCBB', 'DDDDB'], 4),
    RegionBorders(['AAABB', 'ACCBB', 'ACDDE', 'DDDDE', 'DDEEE'], 5),
    RegionBorders(['AAABBB', 'AACCBB', 'DDCCEE', 'DFCEEE', 'DFFFEE'], 6),
  ],
  NetworkMode.layers: [
    LayerCrossing(['#S##', '..##', '#..#', '##.G']),
    LayerCrossing(['##S##', '#..##', '##..#', '###..', '####G']),
    LayerCrossing(['#S####', '..#.##', '#..###', '##..##', '###..#', '#####G']),
  ],
  NetworkMode.bridges: [
    BurningBridges(
      _five,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (2, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
      ]),
    ),
    BurningBridges(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
        (3, 5, 0),
        (4, 5, 0),
      ]),
    ),
    BurningBridges(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (1, 4, 0),
        (2, 4, 0),
        (3, 4, 0),
        (3, 5, 0),
        (4, 5, 0),
      ]),
    ),
  ],
  NetworkMode.pipes: [
    PipeBudget(
      _five,
      _links([
        (0, 1, 2),
        (0, 2, 4),
        (1, 2, 1),
        (1, 3, 3),
        (2, 4, 6),
        (3, 4, 4),
      ]),
    ),
    PipeBudget(
      _six,
      _links([
        (0, 1, 4),
        (0, 2, 1),
        (1, 3, 2),
        (1, 4, 7),
        (2, 3, 3),
        (2, 4, 2),
        (3, 5, 2),
        (4, 5, 4),
      ]),
    ),
    PipeBudget(
      _six,
      _links([
        (0, 1, 2),
        (0, 2, 2),
        (1, 2, 5),
        (1, 3, 1),
        (1, 4, 2),
        (2, 4, 5),
        (3, 5, 2),
        (4, 5, 6),
      ]),
      degreeLimit: 2,
    ),
  ],
  NetworkMode.reverse: [
    ReverseRoute(
      _five,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
      ]),
      [0, 1, 2, 4, 3],
    ),
    ReverseRoute(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
        (3, 5, 0),
        (4, 5, 0),
      ]),
      [0, 2, 1, 3, 4, 5],
    ),
    ReverseRoute(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, 0),
        (1, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
        (3, 5, 0),
        (4, 5, 0),
      ]),
      [2, 4, 5, 3, 1, 0],
    ),
  ],
  NetworkMode.checkpoint: [
    CheckpointRoute(
      _five,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, -1),
        (1, 3, 0),
        (2, 4, 0),
        (3, 4, 0),
      ]),
      3,
    ),
    CheckpointRoute(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 3, 0),
        (2, 3, -1),
        (2, 4, 0),
        (3, 5, 0),
        (4, 5, 0),
      ]),
      2,
    ),
    CheckpointRoute(
      _six,
      _links([
        (0, 1, 0),
        (0, 2, 0),
        (1, 2, -1),
        (1, 3, 0),
        (2, 4, 0),
        (3, 5, 0),
        (4, 5, -1),
      ]),
      4,
    ),
  ],
  NetworkMode.numbered: [
    NumberedDrawing(
      _points([
        (0.50, 0.10),
        (0.80, 0.25),
        (0.66, 0.48),
        (0.50, 0.64),
        (0.32, 0.47),
        (0.20, 0.25),
        (0.50, 0.10),
        (0.50, 0.64),
        (0.61, 0.76),
        (0.55, 0.85),
        (0.66, 0.87),
      ]),
    ),
    NumberedDrawing(
      _points([
        (0.20, 0.86),
        (0.77, 0.86),
        (0.64, 0.70),
        (0.60, 0.39),
        (0.69, 0.39),
        (0.69, 0.23),
        (0.49, 0.10),
        (0.29, 0.23),
        (0.29, 0.39),
        (0.39, 0.39),
        (0.36, 0.70),
        (0.20, 0.86),
      ]),
    ),
    NumberedDrawing(
      _points([
        (0.09, 0.51),
        (0.22, 0.31),
        (0.43, 0.29),
        (0.47, 0.20),
        (0.47, 0.12),
        (0.61, 0.12),
        (0.61, 0.29),
        (0.79, 0.32),
        (0.90, 0.45),
        (0.90, 0.58),
        (0.79, 0.71),
        (0.49, 0.74),
        (0.21, 0.69),
        (0.09, 0.51),
      ]),
    ),
  ],
  NetworkMode.complement: [
    ComplementLinks(_five, [(0, 1), (0, 4), (1, 2), (2, 3), (3, 4)]),
    ComplementLinks(_six, [
      (0, 1),
      (0, 2),
      (1, 2),
      (1, 3),
      (2, 4),
      (3, 4),
      (3, 5),
      (4, 5),
    ]),
    ComplementLinks(_six, [(0, 3), (0, 4), (1, 2), (1, 3), (2, 5), (3, 5)]),
  ],
};

class CheckpointRoute extends NetworkBoard {
  CheckpointRoute(super.points, super.links, this.checkpoint);
  final int checkpoint;

  @override
  int get start => 0;
  @override
  int get finish => points.length - 1;

  @override
  late final List<int> solution = _find();

  List<int> _find() {
    final queue = Queue<List<int>>()..add([start]);
    final seen = {(start, false)};
    while (queue.isNotEmpty) {
      final path = queue.removeFirst();
      if (path.last == finish) return path.skip(1).toList();
      for (final link in links) {
        final next = link.a == path.last
            ? link.b
            : link.b == path.last
            ? link.a
            : null;
        if (next == null || link.value < 0) continue;
        final collected = path.contains(checkpoint) || next == checkpoint;
        if (next == finish && !collected) continue;
        if (seen.add((next, collected))) queue.add([...path, next]);
      }
    }
    throw StateError('Checkpoint route has no solution');
  }

  @override
  NetworkMove play(List<int> actions) {
    final path = [start];
    var legal = true;
    for (final next in actions) {
      if (path.last == finish ||
          !links.any(
            (link) => link.value >= 0 && connects(link, path.last, next),
          )) {
        legal = false;
        break;
      }
      path.add(next);
    }
    final collected = path.contains(checkpoint);
    final arrived = path.last == finish;
    return NetworkMove(
      score: (collected ? 1 : 0) + (arrived ? 1 : 0),
      target: 2,
      activeNodes: path,
      won: arrived && collected,
      legal: legal,
      failed: arrived && !collected,
    );
  }
}

class ReverseRoute extends NetworkBoard {
  ReverseRoute(super.points, super.links, this.outbound);
  final List<int> outbound;

  @override
  int get start => outbound.last;
  @override
  int get finish => outbound.first;

  @override
  List<int> get solution => outbound.reversed.skip(1).toList();

  @override
  NetworkMove play(List<int> actions) {
    final path = [start];
    var legal = true;
    final answer = solution;
    for (final next in actions) {
      if (path.length > answer.length ||
          !links.any((link) => connects(link, path.last, next))) {
        legal = false;
        break;
      }
      path.add(next);
    }
    final finished = path.length == answer.length + 1;
    final won =
        finished &&
        path.skip(1).indexed.every((tap) => answer[tap.$1] == tap.$2);
    return NetworkMove(
      score: path.length - 1,
      target: answer.length,
      activeNodes: path,
      won: won,
      legal: legal,
      failed: finished && !won,
    );
  }
}

class NumberedDrawing extends NetworkBoard {
  NumberedDrawing(List<Point> vertices)
    : vertices = List.unmodifiable(vertices),
      super(vertices.toSet().toList(), const []);
  final List<Point> vertices;

  @override
  List<int> get solution => [
    for (final vertex in vertices) points.indexOf(vertex),
  ];

  @override
  NetworkMove play(List<int> actions) {
    final answer = solution;
    final extent = actions.length.clamp(0, answer.length);
    final legal =
        actions.length == extent &&
        actions.indexed.every((tap) => answer[tap.$1] == tap.$2);
    return NetworkMove(
      score: extent,
      target: answer.length,
      activeNodes: actions.take(extent).toList(),
      won: legal && extent == answer.length,
      legal: legal,
    );
  }
}

NetworkMove _checkLinks(List<int> actions, Set<int> expected) {
  final chosen = toggledLinks(actions);
  final exact = chosen.length == expected.length;
  final won = exact && chosen.containsAll(expected);
  return NetworkMove(
    score: chosen.length,
    target: expected.length,
    usedLinks: chosen,
    won: won,
    failed: exact && !won,
  );
}

class ComplementLinks extends NetworkBoard {
  ComplementLinks(List<Point> nodes, List<(int, int)> initial)
    : super(
        nodes,
        _links([
          for (var a = 0; a < nodes.length; a++)
            for (var b = a + 1; b < nodes.length; b++)
              (a, b, initial.contains((a, b)) ? 1 : 0),
        ]),
      );

  late final Set<int> _missing = {
    for (final (index, link) in links.indexed)
      if (link.value == 0) index,
  };

  @override
  bool get selectLinks => true;
  @override
  List<int> get solution => _missing.toList();
  @override
  NetworkMove play(List<int> actions) => _checkLinks(actions, _missing);
}

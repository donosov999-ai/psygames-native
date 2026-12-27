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
import '../diogen/board_completion.dart';

const fiveRingsRoute = '/games/spatial-five-rings';
const fiveRingsKey = 'spatial_five_rings';

typedef RingPoint = (int, int);
typedef RingEdge = (RingPoint, RingPoint);
const ringBoards = <Set<RingPoint>>[
  {(0, 0), (1, 0), (2, 0), (3, 0), (4, 0)},
  {(0, 0), (1, 0), (2, 0), (3, 0), (0, 1)},
  {(0, 0), (1, 0), (2, 0), (3, 0), (1, 1)},
  {(0, 0), (1, 0), (0, 1), (1, 1), (1, 2)},
  {(0, 0), (0, 1), (1, 1), (1, 2), (2, 2)},
  {(0, 0), (1, 0), (2, 0), (1, 1), (1, 2)},
  {(0, 0), (2, 0), (0, 1), (1, 1), (2, 1)},
  {(0, 0), (0, 1), (0, 2), (1, 2), (2, 2)},
  {(1, 0), (0, 1), (1, 1), (2, 1), (1, 2)},
  {(1, 0), (2, 0), (0, 1), (1, 1), (1, 2)},
];

class RingGraph {
  RingGraph(Set<RingPoint> rings) {
    for (final (x, y) in rings) {
      final corners = [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)];
      for (var i = 0; i < 4; i++) {
        final a = corners[i], b = corners[(i + 1) % 4];
        neighbors.putIfAbsent(a, () => {}).add(b);
        neighbors.putIfAbsent(b, () => {}).add(a);
        edges.add(a.$1 + a.$2 < b.$1 + b.$2 ? (a, b) : (b, a));
      }
    }
  }

  final neighbors = <RingPoint, Set<RingPoint>>{};
  final edges = <RingEdge>{};

  int get maxStops {
    final even = neighbors.keys
        .where((point) => (point.$1 + point.$2).isEven)
        .length;
    final odd = neighbors.length - even;
    return math.max(
      math.max(even, odd),
      math.min(neighbors.length, 2 * (even < odd ? even : odd) + 1),
    );
  }

  int get stepLimit {
    var diameter = 0;
    for (final start in neighbors.keys) {
      final queue = [start];
      final distance = {start: 0};
      for (var i = 0; i < queue.length; i++) {
        final next = distance[queue[i]]! + 1;
        for (final to in neighbors[queue[i]]!) {
          if (distance.containsKey(to)) continue;
          distance[to] = next;
          diameter = math.max(diameter, next);
          queue.add(to);
        }
      }
    }
    // Any longer walk has the same reachability as one of these two
    // parities: insert an out-and-back step pair to the shortest path.
    return diameter + 1;
  }

  List<RingPoint>? walk(RingPoint from, RingPoint to, int length) {
    if (length < 1 ||
        !neighbors.containsKey(from) ||
        !neighbors.containsKey(to)) {
      return null;
    }
    var layer = <RingPoint, List<RingPoint>>{
      from: [from],
    };
    for (var step = 0; step < length; step++) {
      final next = <RingPoint, List<RingPoint>>{};
      for (final route in layer.entries) {
        for (final point in neighbors[route.key]!) {
          next.putIfAbsent(point, () => [...route.value, point]);
        }
      }
      layer = next;
    }
    return layer[to];
  }

  bool validStops(List<RingPoint> stops, int length) {
    if (stops.toSet().length != stops.length ||
        !stops.every(neighbors.containsKey)) {
      return false;
    }
    for (var i = 1; i < stops.length; i++) {
      if (walk(stops[i - 1], stops[i], length) == null) return false;
    }
    return true;
  }
}

class FiveRingsScreen extends StatefulWidget {
  const FiveRingsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<FiveRingsScreen> createState() => _FiveRingsScreenState();
}

class _FiveRingsScreenState extends State<FiveRingsScreen> {
  late final _ladder = LevelLadder(
    gameId: fiveRingsKey,
    store: SharedLevelStore(widget.state),
    maxLevel: ringBoards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _stops = <RingPoint>[];
  final _segments = <List<RingPoint>>[];
  late RingGraph _graph;
  int? _index;
  int _stride = 1;
  bool get _won => _stops.length == _graph.maxStops;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _graph = RingGraph(ringBoards[index]);
      _stride = 1;
      _stops.clear();
      _segments.clear();
    });
  }

  Future<void> _stop(RingPoint p, List<RingPoint> walk) async {
    if (_won || _stops.contains(p)) return;
    setState(() {
      _stops.add(p);
      _segments.add(walk);
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_ladder.level - 1);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialFiveRingsRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _ringLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final won = index != null && _won;
    return GameShell(
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      title: L.t('spatialFiveRings'),
      toolbar: won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final options = <RingPoint, List<RingPoint>>{
          if (!won)
            for (final p in _graph.neighbors.keys)
              if (!_stops.contains(p))
                if ((_stops.isEmpty
                        ? [p]
                        : _graph.walk(_stops.last, p, _stride))
                    case final List<RingPoint> path)
                  p: path,
        };
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                1 + _graph.neighbors.keys.map((p) => p.$1).reduce(math.max);
            final rows =
                1 + _graph.neighbors.keys.map((p) => p.$2).reduce(math.max);
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / columns,
                (height - 184) / rows,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      L.t('spatialFiveRingsRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(L.t('spatialRingStride')),
                      const SizedBox(width: 8),
                      DropdownButton<int>(
                        key: const ValueKey('five-rings-stride'),
                        value: _stride,
                        items: [
                          for (var n = 1; n <= _graph.stepLimit; n++)
                            DropdownMenuItem(value: n, child: Text('$n')),
                        ],
                        onChanged: _stops.isNotEmpty
                            ? null
                            : (n) {
                                if (n != null) setState(() => _stride = n);
                              },
                      ),
                    ],
                  ),
                  FiveRingsField(
                    graph: _graph,
                    stops: _stops,
                    walk: _segments.lastOrNull ?? const [],
                    unit: unit,
                    columns: columns,
                    rows: rows,
                    available: options.keys.toSet(),
                    onStop: (point) => _stop(point, options[point]!),
                  ),
                  Text(
                    '${L.t('level')} ${index + 1}/${ringBoards.length} · ${_stops.length}/${_graph.maxStops}',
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
                  onPressed: won || _stops.isEmpty
                      ? null
                      : () => setState(() {
                          _stops.removeLast();
                          _segments.removeLast();
                        }),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class FiveRingsField extends StatelessWidget {
  const FiveRingsField({
    super.key,
    required this.graph,
    required this.stops,
    required this.walk,
    required this.unit,
    required this.columns,
    required this.rows,
    this.available = const {},
    this.onStop,
  });

  final RingGraph graph;
  final List<RingPoint> stops, walk;
  final double unit;
  final int columns, rows;
  final Set<RingPoint> available;
  final ValueChanged<RingPoint>? onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    return SizedBox(
      width: unit * columns,
      height: unit * rows,
      child: CustomPaint(
        painter: _RingLines(graph, walk, unit, theme),
        child: Stack(
          children: [
            for (final point in graph.neighbors.keys)
              Positioned(
                left: (point.$1 + .14) * unit,
                top: (point.$2 + .14) * unit,
                width: unit * .72,
                height: unit * .72,
                child: OutlinedButton(
                  key: ValueKey('five-rings-${point.$1}-${point.$2}'),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                    backgroundColor: theme.primaryContainer,
                    disabledBackgroundColor: stops.contains(point)
                        ? theme.primary
                        : theme.surfaceContainerHighest,
                    disabledForegroundColor: stops.contains(point)
                        ? theme.onPrimary
                        : theme.onSurface,
                  ),
                  onPressed: available.contains(point) && onStop != null
                      ? () => onStop!(point)
                      : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      stops.contains(point) ? '${stops.indexOf(point) + 1}' : '·',
                      style: TextStyle(
                        color: available.contains(point) && onStop != null
                            ? theme.onPrimaryContainer
                            : stops.contains(point)
                            ? theme.onPrimary
                            : theme.onSurface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

NativeSpatialLesson _ringLesson() {
  final graph = RingGraph({(0, 0), (1, 0)});
  const a = (0, 0), b = (2, 1), c = (2, 0), d = (0, 1);
  SpatialLessonFrame frame(
    String text,
    List<RingPoint> stops,
    List<RingPoint> walk,
  ) => (
    explanation: text,
    field: (_, side) => Center(
      child: FiveRingsField(
        graph: graph,
        stops: stops,
        walk: walk,
        unit: side / 3,
        columns: 3,
        rows: 2,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialRingLessonStride'), [a, b], [a, (1, 0), c, b]),
    frame(L.t('spatialRingLessonNearby'), [a, b, c], [b, (1, 1), (1, 0), c]),
    frame(L.t('spatialRingLessonCross'), [a, b, c, d], [c, b, (1, 1), d]),
  ]);
}

class _RingLines extends CustomPainter {
  const _RingLines(this.graph, this.walk, this.unit, this.theme);
  final RingGraph graph;
  final List<RingPoint> walk;
  final double unit;
  final ColorScheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()
      ..color = theme.outline
      ..strokeWidth = 2;
    final active = Paint()
      ..color = theme.primary
      ..strokeWidth = 4;
    Offset pos(RingPoint p) => Offset((p.$1 + .5) * unit, (p.$2 + .5) * unit);
    for (final (a, b) in graph.edges) {
      canvas.drawLine(pos(a), pos(b), base);
    }
    for (var i = 1; i < walk.length; i++) {
      canvas.drawLine(pos(walk[i - 1]), pos(walk[i]), active);
    }
  }

  @override
  bool shouldRepaint(_RingLines old) =>
      old.graph != graph ||
      old.walk != walk ||
      old.unit != unit ||
      old.theme != theme;
}

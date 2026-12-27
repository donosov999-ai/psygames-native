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

const polyhedronFlyRoute = '/games/spatial-polyhedron-fly';
const polyhedronFlyKey = 'spatial_polyhedron_fly';

typedef Face = (int, int, int);
typedef FlyBoard = ({
  List<Face> faces,
  double boundSquared,
  double criticalAngle,
  List<double> choices,
});
const flyBoards = <FlyBoard>[
  (
    faces: [
      (0, 2, 4),
      (0, 2, 5),
      (0, 3, 4),
      (0, 3, 5),
      (1, 2, 4),
      (1, 2, 5),
      (1, 3, 4),
      (1, 3, 5),
    ],
    boundSquared: 63 / 4,
    criticalAngle: 2.4278682746450273,
    choices: [3.5, 3.905, 3.969, 4],
  ),
  (
    faces: [
      (0, 1, 2),
      (0, 1, 6),
      (0, 2, 8),
      (0, 4, 6),
      (0, 4, 8),
      (1, 2, 7),
      (1, 5, 6),
      (1, 5, 7),
      (2, 3, 7),
      (2, 3, 8),
      (3, 7, 9),
      (3, 8, 10),
      (3, 9, 10),
      (4, 6, 11),
      (4, 8, 10),
      (4, 10, 11),
      (5, 6, 11),
      (5, 7, 9),
      (5, 9, 11),
      (9, 10, 11),
    ],
    boundSquared: 2793 / 64,
    criticalAngle: 1.1621584716973041,
    choices: [5.767, 6, 6.606, 7],
  ),
];

typedef FlyRun = ({List<List<Offset>> unfolded, double distance, bool vertex});
const _precision = 1e-8;

double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;
double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

List<int> _vertices(Face face) => [face.$1, face.$2, face.$3];

FlyRun flyAcross(FlyBoard board, double angle) {
  final ray = Offset(math.cos(angle), math.sin(angle));
  final root = _vertices(board.faces.first);
  var layout = {
    root[0]: const Offset(-.5, 0),
    root[1]: const Offset(.5, 0),
    root[2]: Offset(0, math.sqrt(3) / 2),
  };
  var face = 0;
  var distance = 0.0;
  final visited = <int>{};
  final strip = <List<Offset>>[];
  if (angle <= 0 || angle >= math.pi) {
    return (unfolded: [layout.values.toList()], distance: .5, vertex: true);
  }
  while (visited.add(face)) {
    strip.add(layout.values.toList());
    ({int a, int b, double distance, double side})? exit;
    final corners = layout.keys.toList();
    for (var i = 0; i < corners.length; i++) {
      final a = corners[i], b = corners[(i + 1) % corners.length];
      final point = layout[a]!, edge = layout[b]! - point;
      final determinant = _cross(ray, edge);
      if (determinant.abs() < _precision) continue;
      final radius = _cross(point, edge) / determinant;
      final side = _cross(point, ray) / determinant;
      if (radius <= distance + _precision ||
          side < -_precision ||
          side > 1 + _precision ||
          exit != null && radius >= exit.distance) {
        continue;
      }
      exit = (a: a, b: b, distance: radius, side: side);
    }
    if (exit == null) break;
    distance = exit.distance;
    if (exit.side <= _precision || exit.side >= 1 - _precision) {
      return (unfolded: strip, distance: distance, vertex: true);
    }
    final a = exit.a, b = exit.b;
    final third = corners.firstWhere((point) => point != a && point != b);
    final next = board.faces.indexWhere((candidate) {
      final vertices = _vertices(candidate);
      return vertices.contains(a) &&
          vertices.contains(b) &&
          !vertices.contains(third);
    });
    if (visited.contains(next)) break;
    final newPoint = _vertices(board.faces[next])
        .firstWhere((v) => v != a && v != b);
    final base = layout[a]!;
    final direction = layout[b]! - base;
    final oldPoint = layout[third]!;
    final projection =
        base +
        direction *
            (_dot(oldPoint - base, direction) / direction.distanceSquared);
    layout = {a: base, b: layout[b]!, newPoint: projection * 2 - oldPoint};
    face = next;
  }
  return (unfolded: strip, distance: distance, vertex: false);
}

bool flyAnswer(FlyBoard board, double? length, bool? attained) =>
    length != null &&
    (length - math.sqrt(board.boundSquared)).abs() < .00055 &&
    attained == false;

class PolyhedronFlyScreen extends StatefulWidget {
  const PolyhedronFlyScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<PolyhedronFlyScreen> createState() => _PolyhedronFlyScreenState();
}

class _PolyhedronFlyScreenState extends State<PolyhedronFlyScreen> {
  late final _ladder = LevelLadder(
    gameId: polyhedronFlyKey,
    store: SharedLevelStore(widget.state),
    maxLevel: flyBoards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  int? _index;
  double _angle = 75;
  double? _length;
  bool? _attained;
  bool _wrong = false;
  bool _won = false;
  bool _settled = false;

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
      _angle = 75;
      _length = null;
      _attained = null;
      _won = _wrong = _settled = false;
    });
  }

  Future<void> _check(FlyBoard board) async {
    setState(() {
      _won = flyAnswer(board, _length, _attained);
      _wrong = !_won;
    });
    if (!_won) {
      await _completion.rejectBoard();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_completion.playingLevel - 1);
    } else {
      setState(() => _settled = true);
    }
  }

  void _edit(VoidCallback edit) {
    setState(() {
      _wrong = false;
      edit();
    });
    _completion.editAccepted();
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
    rule: L.t('spatialPolyhedronFlyRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _flyLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: L.t('spatialPolyhedronFly'),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: index == null ? null : _completion.guestResult(context),
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = flyBoards[index];
        final angle = _angle * math.pi / 180;
        final run = flyAcross(board, angle);
        final theme = Theme.of(context).colorScheme;
        return LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    index == 0
                        ? L.t('spatialFlyOctahedron')
                        : L.t('spatialFlyIcosahedron'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    L.t('spatialPolyhedronFlyRules'),
                    textAlign: TextAlign.center,
                  ),
                  PolyhedronFlyField(
                    size: Size(
                      constraints.maxWidth - 12,
                      math.max(100, height * .30),
                    ),
                    run: run,
                    angle: angle,
                  ),
                  Slider(
                    key: const ValueKey('spatial-fly-angle'),
                    value: _angle,
                    min: 0,
                    max: 180,
                    label: '${_angle.toStringAsFixed(2)}°',
                    onChanged: _won
                        ? null
                        : (value) => setState(() => _angle = value),
                  ),
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final delta in [-.1, .1])
                        OutlinedButton(
                          onPressed: _won
                              ? null
                              : () => setState(
                                  () => _angle = (_angle + delta).clamp(0, 180),
                                ),
                          child: Text(delta < 0 ? '−0.1°' : '+0.1°'),
                        ),
                      TextButton(
                        onPressed: _won
                            ? null
                            : () => setState(
                                () => _angle =
                                    board.criticalAngle * 180 / math.pi,
                              ),
                        child: Text(L.t('spatialFlyTryVertex')),
                      ),
                    ],
                  ),
                  Text(L.t('spatialFlyUpperBound')),
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final value in board.choices)
                        ChoiceChip(
                          label: Text(value.toStringAsFixed(3)),
                          selected: _length == value,
                          onSelected: _won
                              ? null
                              : (_) {
                                  if (_length != value) {
                                    _edit(() => _length = value);
                                  }
                                },
                        ),
                    ],
                  ),
                  Text(L.t('spatialFlyAttained')),
                  Wrap(
                    spacing: 5,
                    children: [
                      ChoiceChip(
                        label: Text(L.t('yes')),
                        selected: _attained == true,
                        onSelected: _won
                            ? null
                            : (_) {
                                if (_attained != true) {
                                  _edit(() => _attained = true);
                                }
                              },
                      ),
                      ChoiceChip(
                        label: Text(L.t('no')),
                        selected: _attained == false,
                        onSelected: _won
                            ? null
                            : (_) {
                                if (_attained != false) {
                                  _edit(() => _attained = false);
                                }
                              },
                      ),
                    ],
                  ),
                  if (_wrong)
                    Text(
                      L.t('spatialPuzzleIncorrect'),
                      style: TextStyle(color: theme.error),
                    ),
                  if (!_won)
                    FilledButton(
                      onPressed: _length == null || _attained == null
                          ? null
                          : () => _check(board),
                      child: Text(L.t('check')),
                    )
                  else if (_settled)
                    Text(
                      L.t('spatialFlyLimitExplanation'),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          ),
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class PolyhedronFlyField extends StatelessWidget {
  const PolyhedronFlyField({
    super.key,
    required this.size,
    required this.run,
    required this.angle,
  });

  final Size size;
  final FlyRun run;
  final double angle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(
        size: size,
        painter: _FlyNetPainter(run, angle, Theme.of(context).colorScheme),
      ),
      Text(
        '${(angle * 180 / math.pi).toStringAsFixed(2)}° · ${run.distance.toStringAsFixed(4)} m · '
        '${run.vertex ? L.t('spatialFlyVertex') : L.t('spatialFlyRevisit')}',
        textAlign: TextAlign.center,
      ),
    ],
  );
}

NativeSpatialLesson _flyLesson() {
  final board = flyBoards.first;
  final critical = board.criticalAngle;
  final near = [critical - .001, critical + .001]
    ..sort(
      (a, b) =>
          flyAcross(board, b).distance.compareTo(flyAcross(board, a).distance),
    );
  SpatialLessonFrame frame(String text, double angle) => (
    explanation: text,
    field: (_, side) => Center(
      child: PolyhedronFlyField(
        size: Size(side, side * .72),
        run: flyAcross(board, angle),
        angle: angle,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialFlyLessonVertex'), critical),
    frame(L.t('spatialFlyLessonOffset'), near.first),
  ]);
}

class _FlyNetPainter extends CustomPainter {
  const _FlyNetPainter(this.run, this.angle, this.theme);
  final FlyRun run;
  final double angle;
  final ColorScheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final end = Offset(math.cos(angle), math.sin(angle)) * run.distance;
    final points = [...run.unfolded.expand((face) => face), end];
    final minX = points.map((p) => p.dx).reduce(math.min);
    final maxX = points.map((p) => p.dx).reduce(math.max);
    final minY = points.map((p) => p.dy).reduce(math.min);
    final maxY = points.map((p) => p.dy).reduce(math.max);
    final scale = math.min(
      (size.width - 12) / (maxX - minX),
      (size.height - 12) / (maxY - minY),
    );
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    Offset at(Offset p) =>
        Offset(size.width / 2, size.height / 2) + (p - center) * scale;
    final outline = Paint()
      ..color = theme.outline
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final (index, face) in run.unfolded.indexed) {
      final path = Path()..addPolygon(face.map(at).toList(), true);
      canvas.drawPath(
        path,
        Paint()
          ..color = index == 0
              ? theme.tertiaryContainer
              : theme.primaryContainer,
      );
      canvas.drawPath(path, outline);
    }
    final line = Paint()
      ..color = theme.error
      ..strokeWidth = 2.5;
    canvas.drawLine(at(Offset.zero), at(end), line);
    canvas.drawCircle(at(Offset.zero), 3, line);
    canvas.drawCircle(at(end), 3, line);
  }

  @override
  bool shouldRepaint(_FlyNetPainter oldDelegate) => true;
}

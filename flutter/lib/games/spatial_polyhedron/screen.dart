import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../spatial_hub/spatial_hud.dart';
import '../../shell/game_rules.dart';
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
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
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

  Future<void> _answer({double? length, bool? attained}) async {
    if (_won) return;
    final nextLength = length ?? _length;
    final nextAttained = attained ?? _attained;
    if (nextLength == _length && nextAttained == _attained) return;
    final complete = nextLength != null && nextAttained != null;
    final solved =
        complete && flyAnswer(flyBoards[_index!], nextLength, nextAttained);
    setState(() {
      _length = nextLength;
      _attained = nextAttained;
      _won = solved;
      _wrong = complete && !solved;
    });
    if (!_won) {
      if (complete) {
        await _completion.rejectBoard();
      } else {
        _completion.editAccepted();
      }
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
      hud: index == null
          ? const []
          : [spatialLevelHud(index, flyBoards.length)],
      onRules: () => showGameRules(
        context,
        title: L.t('spatialPolyhedronFly'),
        ruleKey: 'spatialPolyhedronFlyRules',
      ),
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
        final colors = GamePlaySurface.boardOf(context);
        ChoiceChip answerChip({
          required String id,
          required String label,
          required bool selected,
          required VoidCallback onPick,
        }) => ChoiceChip(
          key: ValueKey(id),
          label: Text(label),
          labelStyle: TextStyle(color: colors.onCell),
          selected: selected,
          backgroundColor: colors.cell,
          selectedColor: colors.cellAlt,
          checkmarkColor: colors.selected,
          side: BorderSide(
            color: selected ? colors.selected : colors.boardLine,
          ),
          onSelected: _won ? null : (_) => onPick(),
        );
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
                  PolyhedronFlyField(
                    size: Size(
                      constraints.maxWidth - 12,
                      math.max(125, height * .38),
                    ),
                    run: run,
                    angle: angle,
                  ),
                  Slider(
                    key: const ValueKey('spatial-fly-angle'),
                    value: _angle,
                    min: 0,
                    max: 180,
                    activeColor: colors.selected,
                    inactiveColor: colors.boardLine,
                    thumbColor: colors.selected,
                    label: '${_angle.toStringAsFixed(2)}°',
                    onChanged: _won
                        ? null
                        : (value) => setState(() => _angle = value),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    children: [
                      for (final delta in [-.1, .1])
                        OutlinedButton(
                          key: ValueKey('spatial-fly-angle-$delta'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.selected,
                            side: BorderSide(color: colors.boardLineStrong),
                          ),
                          onPressed: _won
                              ? null
                              : () => setState(
                                  () => _angle = (_angle + delta).clamp(0, 180),
                                ),
                          child: Text(delta < 0 ? '−0.1°' : '+0.1°'),
                        ),
                      TextButton(
                        key: const ValueKey('spatial-fly-limit'),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.selected,
                        ),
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
                  const SizedBox(height: 6),
                  Text(
                    L.t('spatialFlyUpperBound'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 5,
                    children: [
                      for (final (i, value) in board.choices.indexed)
                        answerChip(
                          id: 'spatial-fly-length-$i',
                          label: value.toStringAsFixed(3),
                          selected: _length == value,
                          onPick: () => _answer(length: value),
                        ),
                    ],
                  ),
                  Text(
                    L.t('spatialFlyAttained'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final value in [true, false])
                        answerChip(
                          id: 'spatial-fly-attained-$value',
                          label: L.t(value ? 'yes' : 'no'),
                          selected: _attained == value,
                          onPick: () => _answer(attained: value),
                        ),
                    ],
                  ),
                  if (_wrong)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        L.t('spatialPuzzleIncorrect'),
                        style: TextStyle(color: colors.wrong),
                      ),
                    ),
                  if (_won && _settled)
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
        painter: _FlyNetPainter(run, angle, GamePlaySurface.boardOf(context)),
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
  final GameColors theme;

  @override
  void paint(Canvas canvas, Size size) {
    final end = Offset(math.cos(angle), math.sin(angle)) * run.distance;
    final points = [...run.unfolded.expand((face) => face), Offset.zero, end];
    final minX = points.map((p) => p.dx).reduce(math.min);
    final maxX = points.map((p) => p.dx).reduce(math.max);
    final minY = points.map((p) => p.dy).reduce(math.min);
    final maxY = points.map((p) => p.dy).reduce(math.max);
    final inset = size.shortestSide < 140 ? 16.0 : 23.0;
    final scale = math.min(
      (size.width - inset) / (maxX - minX),
      (size.height - inset) / (maxY - minY),
    );
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    Offset at(Offset p) =>
        Offset(size.width / 2, size.height / 2) + (p - center) * scale;
    final outline = Paint()
      ..color = theme.boardLineStrong
      ..strokeWidth = 1.25
      ..style = PaintingStyle.stroke;
    for (final (index, face) in run.unfolded.indexed) {
      final path = Path()..addPolygon(face.map(at).toList(), true);
      canvas.drawPath(
        path,
        Paint()
          ..color = Color.alphaBlend(
            (index == 0 ? theme.highlight : theme.link).withValues(
              alpha: index == 0
                  ? .28
                  : index.isEven
                  ? .16
                  : .08,
            ),
            theme.cell,
          ),
      );
      canvas.drawPath(path, outline);
    }
    final from = at(Offset.zero);
    final to = at(end);
    final ink = Paint()
      ..color = theme.link
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from, to, ink);
    canvas.drawCircle(from, 4.3, ink);
    canvas.drawCircle(from, 2.1, Paint()..color = theme.cell);
    final stop = Paint()..color = theme.highlight;
    if (run.vertex) {
      canvas.drawPath(
        Path()..addPolygon([
          for (final delta in const [
            Offset(0, -6),
            Offset(6, 0),
            Offset(0, 6),
            Offset(-6, 0),
          ])
            to + delta,
        ], true),
        stop,
      );
    } else {
      canvas.drawRect(Rect.fromCenter(center: to, width: 8, height: 8), stop);
    }
    final travel = (to - from).distance;
    if (travel > 4) {
      final fly = travel < 26
          ? (from + to) / 2
          : to - (to - from) / travel * 20;
      _drawFly(canvas, fly, angle, size.shortestSide < 140 ? .90 : 1.25);
    }
  }

  void _drawFly(Canvas canvas, Offset at, double heading, double scale) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(heading);
    canvas.scale(scale);
    final shadow = Paint()
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round
      ..color = theme.onCell;
    for (final s in [-1.0, 1.0]) {
      for (final x in [-4.0, -.7, 2.6]) {
        canvas.drawLine(Offset(x, s * 2.4), Offset(x - 3.1, s * 6.5), shadow);
      }
      final wing = Path()
        ..moveTo(2.2, s * 1.8)
        ..quadraticBezierTo(-10.5, s * 13.0, -12.2, s * 7.8)
        ..quadraticBezierTo(-12, s * 2.3, 2.2, s * 1.8)
        ..close();
      canvas.drawPath(
        wing,
        Paint()
          ..color = Color.lerp(
            theme.cell,
            theme.link,
            .23,
          )!.withValues(alpha: .93),
      );
      canvas.drawPath(
        wing,
        Paint()
          ..color = theme.inkPlaced
          ..style = PaintingStyle.stroke
          ..strokeWidth = .9,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(5.6, s * 1.7), width: 4.0, height: 4.2),
        Paint()..color = theme.wrong,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-1.5, 0), width: 10.3, height: 5.6),
      Paint()..color = theme.onCell,
    );
    canvas.drawLine(
      const Offset(-4.2, -.9),
      const Offset(1.2, -.9),
      Paint()
        ..color = theme.cell.withValues(alpha: .65)
        ..strokeWidth = .8,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlyNetPainter oldDelegate) =>
      oldDelegate.run != run ||
      oldDelegate.angle != angle ||
      oldDelegate.theme != theme;
}

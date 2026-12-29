import 'dart:math' as math;

import 'package:flutter/gestures.dart';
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
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'cut_palette.dart';

const hexReassemblyRoute = '/games/spatial-hex-reassembly';
const hexReassemblyKey = 'spatial_hex_reassembly';

const _epsilon = 1e-7;
typedef CutPolygon = List<Offset>;
typedef HexBoard = ({
  double top,
  double bottom,
  double middleShift,
  double lowerShift,
});
const hexReassemblyBoards = <HexBoard>[
  (top: -.85, bottom: .55, middleShift: .8, lowerShift: -.55),
  (top: -.60, bottom: .72, middleShift: -.9, lowerShift: .38),
  (top: -.52, bottom: .85, middleShift: .56, lowerShift: 1.2),
  (top: -.97, bottom: .62, middleShift: -.64, lowerShift: -.9),
  (top: -.95, bottom: .22, middleShift: 1.1, lowerShift: .5),
  (top: -.77, bottom: .31, middleShift: 1.3, lowerShift: -.15),
  (top: -.63, bottom: 1.04, middleShift: -.94, lowerShift: .61),
  (top: -.41, bottom: 1.22, middleShift: 1.12, lowerShift: -.14),
  (top: -1.08, bottom: .84, middleShift: -1.02, lowerShift: .21),
  (top: -.84, bottom: .88, middleShift: 1.25, lowerShift: -.5),
];

final regularHexagon = [
  for (var i = 0; i < 6; i++)
    Offset(2 * math.cos(i * math.pi / 3), 2 * math.sin(i * math.pi / 3)),
];

double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

Iterable<(Offset, Offset)> _edges(CutPolygon polygon) sync* {
  for (var i = 0; i < polygon.length; i++) {
    yield (polygon[i], polygon[(i + 1) % polygon.length]);
  }
}

double polygonArea(CutPolygon polygon) =>
    _edges(polygon)
        .fold(0.0, (sum, edge) => sum + _cross(edge.$1, edge.$2))
        .abs() /
    2;

Offset? _intersection(Offset a, Offset b, Offset p, Offset q) {
  final u = b - a, v = q - p;
  final determinant = _cross(u, v);
  if (determinant.abs() < _epsilon) return null;
  final t = _cross(p - a, v) / determinant;
  final s = _cross(p - a, u) / determinant;
  if (t < -_epsilon || t > 1 + _epsilon || s < -_epsilon || s > 1 + _epsilon) {
    return null;
  }
  return a + u * t;
}

Iterable<(double, double)> _verticalIntervals(
  CutPolygon polygon,
  double x,
) sync* {
  final hits = <double>[];
  for (final (a, b) in _edges(polygon)) {
    if (x > math.min(a.dx, b.dx) && x < math.max(a.dx, b.dx)) {
      hits.add(a.dy + (b.dy - a.dy) * (x - a.dx) / (b.dx - a.dx));
    }
  }
  hits.sort();
  for (var i = 0; i + 1 < hits.length; i += 2) {
    yield (hits[i], hits[i + 1]);
  }
}

double overlapArea(CutPolygon a, CutPolygon b) {
  final xs = [
    ...a.map((p) => p.dx),
    ...b.map((p) => p.dx),
    for (final (p, q) in _edges(a))
      for (final (r, s) in _edges(b))
        if (_intersection(p, q, r, s) case final cross?) cross.dx,
  ]..sort();
  var area = 0.0;
  for (var i = 1; i < xs.length; i++) {
    final width = xs[i] - xs[i - 1];
    if (width < _epsilon) continue;
    final x = (xs[i] + xs[i - 1]) / 2;
    for (final (bottom, top) in _verticalIntervals(a, x)) {
      for (final (low, high) in _verticalIntervals(b, x)) {
        area +=
            width * math.max(0, math.min(top, high) - math.max(bottom, low));
      }
    }
  }
  return area;
}

bool fillsRegularHexagon(List<CutPolygon> parts) {
  if (parts.length != 3 || parts.any((p) => polygonArea(p) < _epsilon)) {
    return false;
  }
  if (parts.any(
    (part) => part.any(
      (point) => _edges(
        regularHexagon,
      ).any((edge) => _cross(edge.$2 - edge.$1, point - edge.$1) < -_epsilon),
    ),
  )) {
    return false;
  }
  if ((parts.fold(0.0, (sum, part) => sum + polygonArea(part)) -
              polygonArea(regularHexagon))
          .abs() >
      _epsilon) {
    return false;
  }
  for (var i = 0; i < parts.length; i++) {
    for (var j = i + 1; j < parts.length; j++) {
      if (overlapArea(parts[i], parts[j]) > _epsilon) return false;
    }
  }
  return true;
}

double _radius(double y) => 2 - y.abs() / math.sqrt(3);

CutPolygon hexCutSource(HexBoard board) {
  final (top, bottom, middle, lower) = (
    board.top,
    board.bottom,
    board.middleShift,
    board.lowerShift,
  );
  final y = math.sqrt(3);
  Offset left(double at, double shift) => Offset(shift - _radius(at), at);
  Offset right(double at, double shift) => Offset(shift + _radius(at), at);
  return [
    left(-y, 0),
    right(-y, 0),
    right(top, 0),
    right(top, middle),
    right(0, middle),
    right(bottom, middle),
    right(bottom, lower),
    right(y, lower),
    left(y, lower),
    left(bottom, lower),
    left(bottom, middle),
    left(0, middle),
    left(top, middle),
    left(top, 0),
  ];
}

({int edge, Offset point, double distance}) nearestBoundary(
  CutPolygon polygon,
  Offset p,
) {
  var best = (edge: -1, point: Offset.zero, distance: double.infinity);
  for (final (i, (a, b)) in _edges(polygon).indexed) {
    final v = b - a;
    final delta = p - a;
    final t = ((delta.dx * v.dx + delta.dy * v.dy) / v.distanceSquared).clamp(
      0.0,
      1.0,
    );
    final point = a + v * t;
    final distance = (point - p).distance;
    if (distance < best.distance) {
      best = (edge: i, point: point, distance: distance);
    }
  }
  return best;
}

Path _shape(CutPolygon polygon) => Path()..addPolygon(polygon, true);

List<CutPolygon>? cutPolygon(CutPolygon polygon, List<Offset> stroke) {
  if (stroke.length < 2) return null;
  final start = nearestBoundary(polygon, stroke.first);
  final end = nearestBoundary(polygon, stroke.last);
  if (start.distance > _epsilon ||
      end.distance > _epsilon ||
      (stroke.last - stroke.first).distance < _epsilon) {
    return null;
  }
  final inside = _shape(polygon);
  for (var i = 1; i < stroke.length; i++) {
    final a = stroke[i - 1], b = stroke[i];
    if (!inside.contains((a + b) / 2) || (a - b).distance < _epsilon) {
      return null;
    }
    for (final (p, q) in _edges(polygon)) {
      final cross = _intersection(a, b, p, q);
      if (cross != null &&
          (cross - stroke.first).distance > _epsilon &&
          (cross - stroke.last).distance > _epsilon) {
        return null;
      }
    }
    for (var j = 1; j + 1 < i; j++) {
      if (_intersection(a, b, stroke[j - 1], stroke[j]) != null) return null;
    }
  }
  List<Offset> boundary(int from, Offset a, int to, Offset b) {
    final result = [a];
    if (from != to ||
        (a - polygon[from]).distance > (b - polygon[to]).distance) {
      var i = (from + 1) % polygon.length;
      while (true) {
        result.add(polygon[i]);
        if (i == to) break;
        i = (i + 1) % polygon.length;
      }
    }
    result.add(b);
    return result;
  }

  final turns = stroke.skip(1).take(stroke.length - 2).toList();
  final result =
      [
            [
              ...boundary(start.edge, start.point, end.edge, end.point),
              ...turns.reversed,
            ],
            [
              ...boundary(end.edge, end.point, start.edge, start.point),
              ...turns,
            ],
          ]
          .map(
            (part) => [
              for (var i = 0; i < part.length; i++)
                if ((part[i] - part[(i + 1) % part.length]).distance > _epsilon)
                  part[i],
            ],
          )
          .toList();
  if (result.any((part) => part.length < 3 || polygonArea(part) <= _epsilon)) {
    return null;
  }
  if ((result.fold(0.0, (sum, part) => sum + polygonArea(part)) -
              polygonArea(polygon))
          .abs() >
      _epsilon) {
    return null;
  }
  return result;
}

CutPolygon placeHexPiece(
  CutPolygon part,
  double angle,
  bool reflected,
  Offset shift,
) {
  final pivot =
      part.fold(Offset.zero, (sum, point) => sum + point) /
      part.length.toDouble();
  return part.map((point) {
    final v = point - pivot;
    final dx = reflected ? -v.dx : v.dx;
    return pivot +
        shift +
        Offset(
          dx * math.cos(angle) - v.dy * math.sin(angle),
          dx * math.sin(angle) + v.dy * math.cos(angle),
        );
  }).toList();
}

/// Look at every nearby vertex or edge alignment before using the closest
/// one; a piece already on a straight edge can still slide along it to fit.
Offset hexSnapShift(List<CutPolygon> placed, int selected) {
  final vertices = [
    ...regularHexagon,
    for (final (i, polygon) in placed.indexed)
      if (i != selected) ...polygon,
  ];
  final candidates = <Offset>{
    for (final p in placed[selected]) ...[
      for (final q in vertices)
        if ((q - p).distance < .20) q - p,
      if (nearestBoundary(regularHexagon, p) case final hit
          when hit.distance < .20)
        hit.point - p,
    ],
  }.toList()..sort((a, b) => a.distanceSquared.compareTo(b.distanceSquared));
  for (final shift in candidates) {
    if (fillsRegularHexagon([
      for (final (i, polygon) in placed.indexed)
        i == selected ? [for (final p in polygon) p + shift] : polygon,
    ])) {
      return shift;
    }
  }
  return candidates.firstOrNull ?? Offset.zero;
}

Widget _hexPieceField(
  BuildContext context,
  List<CutPolygon> parts,
  List<Offset> stroke,
  bool assembly,
  int selected,
  double scale,
) => CustomPaint(
  size: Size(8 * scale, 5 * scale),
  painter: _HexPiecesPainter(
    parts,
    stroke,
    assembly,
    selected,
    scale,
    GamePlaySurface.boardOf(context),
  ),
);

NativeSpatialLesson hexReassemblyLesson() {
  List<Offset> cut(double y) => [Offset(-_radius(y), y), Offset(_radius(y), y)];
  final stroke = cut(-.65);
  final pair = cutPolygon(regularHexagon, stroke)!;
  final lower = pair.indexWhere((piece) => piece.any((p) => p.dy > .65));
  final parts = [...pair]
    ..replaceRange(lower, lower + 1, cutPolygon(pair[lower], cut(.65))!);
  final displaced = [
    placeHexPiece(parts[0], 0, false, const Offset(.65, 0)),
    ...parts.skip(1),
  ];
  SpatialLessonFrame frame(
    String explanation,
    List<CutPolygon> pieces, {
    List<Offset> stroke = const [],
    bool assembly = false,
  }) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: _hexPieceField(
        context,
        pieces,
        stroke,
        assembly,
        0,
        (side - 8) / 6,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialHexPieceLessonCut'), [regularHexagon], stroke: stroke),
    frame(L.t('spatialHexPieceLessonShift'), displaced, assembly: true),
    frame(L.t('spatialHexPieceLessonFit'), parts, assembly: true),
  ]);
}

class HexReassemblyScreen extends StatefulWidget {
  const HexReassemblyScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<HexReassemblyScreen> createState() => _HexReassemblyScreenState();
}

class _HexReassemblyScreenState extends State<HexReassemblyScreen> {
  late final _ladder = LevelLadder(
    gameId: hexReassemblyKey,
    store: SharedLevelStore(widget.state),
    maxLevel: hexReassemblyBoards.length,
  );
  int? _index;
  late List<CutPolygon> _parts;
  final _stroke = <Offset>[];
  final _shifts = List.filled(3, Offset.zero);
  final _angles = List.filled(3, 0.0);
  final _mirrors = List.filled(3, false);
  int _selected = 0;
  bool _wrong = false;
  bool _won = false;
  bool _settled = false;
  Offset? _dragStart;
  double? _angleStart;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _parts = [hexCutSource(hexReassemblyBoards[index])];
      _stroke.clear();
      _shifts.fillRange(0, 3, Offset.zero);
      _angles.fillRange(0, 3, 0);
      _mirrors.fillRange(0, 3, false);
      _selected = 0;
      _dragStart = null;
      _angleStart = null;
      _wrong = _won = _settled = false;
    });
  }

  List<CutPolygon> get _placed => [
    for (final (i, part) in _parts.indexed)
      placeHexPiece(part, _angles[i] * math.pi / 180, _mirrors[i], _shifts[i]),
  ];

  void _tapCut(Offset point) {
    final choices = [for (final part in _parts) nearestBoundary(part, point)];
    setState(() {
      _wrong = false;
      if (_stroke.isEmpty) {
        _selected = choices.indexWhere((hit) => hit.distance < .23);
        if (_selected >= 0) _stroke.add(choices[_selected].point);
        return;
      }
      final edge = choices[_selected];
      if (edge.distance >= .23) {
        if (_shape(_parts[_selected]).contains(point)) _stroke.add(point);
        return;
      }
      final split = cutPolygon(_parts[_selected], [..._stroke, edge.point]);
      if (split == null) {
        _wrong = true;
      } else {
        _parts.replaceRange(_selected, _selected + 1, split);
        _completion.editAccepted();
      }
      _stroke.clear();
      _selected = 0;
    });
  }

  Future<void> _commitPlacement({bool snap = false}) async {
    if (_won || _parts.length != 3) return;
    setState(() {
      if (snap) _shifts[_selected] += hexSnapShift(_placed, _selected);
      _won = fillsRegularHexagon(_placed);
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  void _cancelDrag() {
    final start = _dragStart;
    _dragStart = null;
    if (start != null) setState(() => _shifts[_selected] = start);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialHexReassemblyRules'),
    nativeLesson: hexReassemblyLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) => GameShell(
    title: L.t('spatialHexReassembly'),
    hud: _index == null
        ? const []
        : [spatialLevelHud(_index!, hexReassemblyBoards.length)],
    onRules: () => showGameRules(
      context,
      title: L.t('spatialHexReassembly'),
      ruleKey: 'spatialHexReassemblyRules',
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
    toolbar: _settled
        ? _completion.inlineResult(
            context,
            playNext: () => _start(_ladder.level - 1),
          )
        : null,
    field: (context, height) {
      if (_index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final assembly = _parts.length == 3;
      final theme = GamePlaySurface.boardOf(context);
      return LayoutBuilder(
        builder: (context, box) {
          final scale = math.max(
            1.0,
            math.min((box.maxWidth - 8) / 8, (height - 146) / 5),
          );
          final size = Size(8 * scale, 5 * scale);
          final center = Offset(size.width / 2, size.height / 2);
          final field = assembly ? _placed : _parts;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (assembly)
                    Text(
                      L.t('spatialHexReassemblyFit'),
                      textAlign: TextAlign.center,
                    ),
                  Listener(
                    // Flutter can end an accepted pan on pointer cancellation.
                    // Restore the preview before the gesture recognizer settles.
                    onPointerCancel: (_) => _cancelDrag(),
                    child: GestureDetector(
                      key: const ValueKey('hex-reassembly-board'),
                      dragStartBehavior: DragStartBehavior.down,
                      onTapUp: !_won && !assembly
                          ? (event) =>
                                _tapCut((event.localPosition - center) / scale)
                          : null,
                      onPanStart: !_won && assembly
                          ? (_) => _dragStart = _shifts[_selected]
                          : null,
                      onPanUpdate: !_won && assembly
                          ? (event) => setState(() {
                              _shifts[_selected] += event.delta / scale;
                              _wrong = false;
                            })
                          : null,
                      onPanEnd: !_won && assembly
                          ? (_) {
                              final moved =
                                  _dragStart != null &&
                                  _shifts[_selected] != _dragStart;
                              _dragStart = null;
                              if (moved) _commitPlacement(snap: true);
                            }
                          : null,
                      onPanCancel: !_won && assembly ? _cancelDrag : null,
                      child: _hexPieceField(
                        context,
                        field,
                        [..._stroke],
                        assembly,
                        _selected,
                        scale,
                      ),
                    ),
                  ),
                  if (!assembly)
                    TextButton(
                      onPressed: _stroke.isEmpty
                          ? null
                          : () => setState(_stroke.clear),
                      child: Text(L.t('btn_cancel')),
                    ),
                  if (assembly && !_won) ...[
                    Wrap(
                      spacing: 5,
                      children: [
                        for (var i = 0; i < 3; i++)
                          ChoiceChip(
                            key: ValueKey('hex-reassembly-piece-$i'),
                            label: Text('${i + 1}'),
                            labelStyle: TextStyle(color: theme.onCell),
                            backgroundColor: cutRegionFill(theme, i),
                            selectedColor: cutRegionFill(
                              theme,
                              i,
                              selected: true,
                            ),
                            side: BorderSide(
                              color: _selected == i
                                  ? theme.selected
                                  : theme.boardLine,
                            ),
                            checkmarkColor: theme.selected,
                            selected: i == _selected,
                            onSelected: (_) => setState(() => _selected = i),
                          ),
                        IconButton(
                          tooltip: L.t('spatialHexReassemblyMirror'),
                          onPressed: () {
                            setState(
                              () => _mirrors[_selected] = !_mirrors[_selected],
                            );
                            _commitPlacement();
                          },
                          icon: const Icon(Icons.flip),
                        ),
                      ],
                    ),
                    Slider(
                      value: _angles[_selected],
                      activeColor: theme.selected,
                      inactiveColor: theme.boardLine,
                      thumbColor: theme.selected,
                      min: -180,
                      max: 180,
                      label: '${_angles[_selected].round()}°',
                      onChangeStart: (angle) => _angleStart = angle,
                      onChanged: (angle) =>
                          setState(() => _angles[_selected] = angle),
                      onChangeEnd: (angle) {
                        final turned = _angleStart != angle;
                        _angleStart = null;
                        if (turned) _commitPlacement(snap: true);
                      },
                    ),
                  ],
                  if (_wrong)
                    Text(
                      L.t('spatialPuzzleIncorrect'),
                      style: TextStyle(color: theme.wrong),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
    auxRow: _index == null
        ? null
        : AuxBar(
            children: [
              AuxAction(
                inPause: true,
                icon: Icons.refresh,
                label: L.t('restart'),
                onPressed: _won && !_settled ? null : () => _start(_index!),
              ),
            ],
          ),
  );
}

class _HexPiecesPainter extends CustomPainter {
  const _HexPiecesPainter(
    this.parts,
    this.stroke,
    this.assembly,
    this.selected,
    this.scale,
    this.theme,
  );
  final List<CutPolygon> parts;
  final List<Offset> stroke;
  final bool assembly;
  final int selected;
  final double scale;
  final GameColors theme;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    final outline = Paint()
      ..color = theme.boardLineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 / scale;
    if (assembly) {
      canvas.drawPath(_shape(regularHexagon), Paint()..color = theme.cellAlt);
      canvas.drawPath(
        _shape(regularHexagon),
        outline..strokeWidth = 2.5 / scale,
      );
    }
    for (final (i, part) in parts.indexed) {
      canvas.drawPath(
        _shape(part),
        Paint()
          ..color = cutRegionFill(
            theme,
            i,
            selected: i == selected,
          ).withValues(alpha: assembly ? (i == selected ? .92 : .78) : 1),
      );
      canvas.drawPath(
        _shape(part),
        outline
          ..color = i == selected && assembly
              ? theme.selected
              : theme.boardLineStrong
          ..strokeWidth = (i == selected && assembly ? 2.0 : 1.2) / scale,
      );
    }
    outline
      ..color = theme.highlight
      ..strokeWidth = 2.7 / scale;
    for (final (i, point) in stroke.indexed) {
      canvas.drawCircle(point, .06, Paint()..color = theme.highlight);
      if (i > 0) canvas.drawLine(stroke[i - 1], point, outline);
    }
  }

  @override
  bool shouldRepaint(_HexPiecesPainter oldDelegate) => true;
}

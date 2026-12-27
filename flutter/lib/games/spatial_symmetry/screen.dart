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

const symmetricLineRoute = '/games/spatial-symmetric-line';
const symmetricLineKey = 'spatial_symmetric_line';

typedef SymmetryBoard = ({int width, int height, Set<int> joints});
typedef _Point = (int, int);
typedef _Edge = (int, int);

const symmetryBoards = <SymmetryBoard>[
  (width: 8, height: 11, joints: {0, 17, 55, 87, 67}),
  (width: 9, height: 10, joints: {0, 19, 62, 89, 66}),
  (width: 9, height: 10, joints: {0, 28, 71, 89, 57}),
  (width: 9, height: 10, joints: {0, 11, 53, 89, 75}),
  (width: 10, height: 9, joints: {0, 12, 59, 89, 73}),
  (width: 10, height: 9, joints: {0, 32, 79, 89, 53}),
  (width: 9, height: 10, joints: {0, 12, 53, 89, 75}),
  (width: 11, height: 8, joints: {0, 14, 65, 87, 69}),
  (width: 8, height: 11, joints: {0, 19, 55, 87, 67}),
  (width: 11, height: 8, joints: {0, 25, 76, 87, 58}),
];

const segmentInventory = [1, 2, 3, 4, 5];
_Point _point(SymmetryBoard board, int c) =>
    (c % board.width, c ~/ board.width);
_Edge _edge(int a, int b) => (math.min(a, b), math.max(a, b));

int segmentLengthSquared(SymmetryBoard board, int a, int b) {
  final (x, y) = _point(board, a);
  final (u, v) = _point(board, b);
  return (x - u) * (x - u) + (y - v) * (y - v);
}

int _turn(_Point a, _Point b, _Point c) =>
    (b.$1 - a.$1) * (c.$2 - a.$2) - (b.$2 - a.$2) * (c.$1 - a.$1);
bool _on(_Point a, _Point b, _Point c) =>
    _turn(a, b, c) == 0 &&
    c.$1 >= math.min(a.$1, b.$1) &&
    c.$1 <= math.max(a.$1, b.$1) &&
    c.$2 >= math.min(a.$2, b.$2) &&
    c.$2 <= math.max(a.$2, b.$2);
bool _crosses(_Point a, _Point b, _Point c, _Point d) {
  if (a == c && _turn(a, b, d) != 0 ||
      a == d && _turn(a, b, c) != 0 ||
      b == c && _turn(a, b, d) != 0 ||
      b == d && _turn(a, b, c) != 0) {
    return false;
  }
  if (_on(a, b, c) && c != a && c != b ||
      _on(a, b, d) && d != a && d != b ||
      _on(c, d, a) && a != c && a != d ||
      _on(c, d, b) && b != c && b != d) {
    return true;
  }
  return _turn(a, b, c) * _turn(a, b, d) < 0 &&
      _turn(c, d, a) * _turn(c, d, b) < 0;
}

bool canAppendSymmetry(SymmetryBoard board, List<int> path, int next) {
  if (next < 0 || next >= board.width * board.height) return false;
  if (path.isEmpty) return true;
  final closing = next == path.first;
  if (path.contains(next) && !closing ||
      closing && path.length != segmentInventory.length * 2 ||
      path.length >= segmentInventory.length * 2 && !closing) {
    return false;
  }
  final squared = segmentLengthSquared(board, path.last, next);
  if (!segmentInventory.any((n) => n * n == squared)) return false;
  var used = 0;
  for (var i = 1; i < path.length; i++) {
    if (segmentLengthSquared(board, path[i - 1], path[i]) == squared) used++;
    if (_crosses(
      _point(board, path.last),
      _point(board, next),
      _point(board, path[i - 1]),
      _point(board, path[i]),
    )) {
      return false;
    }
  }
  return used < 2;
}

bool symmetricLineSolved(SymmetryBoard board, List<int> path) {
  if (path.length != 11 ||
      path.first != path.last ||
      !board.joints.every(path.contains)) {
    return false;
  }
  for (var i = 0; i < path.length; i++) {
    if (!canAppendSymmetry(board, path.sublist(0, i), path[i])) return false;
  }
  final edges = <_Edge>{};
  for (var i = 1; i < path.length; i++) {
    final (x, y) = _point(board, path[i - 1]);
    final (u, v) = _point(board, path[i]);
    final steps = (u - x).abs().gcd((v - y).abs());
    final dx = (u - x) ~/ steps, dy = (v - y) ~/ steps;
    for (var j = 0; j < steps; j++) {
      final from = (y + j * dy) * board.width + x + j * dx;
      edges.add(_edge(from, from + dy * board.width + dx));
    }
  }
  final coords = path.map((p) => _point(board, p)).toList();
  final sumX =
      coords.map((p) => p.$1).reduce(math.min) +
      coords.map((p) => p.$1).reduce(math.max);
  final sumY =
      coords.map((p) => p.$2).reduce(math.min) +
      coords.map((p) => p.$2).reduce(math.max);
  for (final (reflectX, reflectY) in [
    (true, true),
    (true, false),
    (false, true),
  ]) {
    int reflect(int cell) {
      final (x, y) = _point(board, cell);
      return (reflectY ? sumY - y : y) * board.width +
          (reflectX ? sumX - x : x);
    }

    if (edges.every(
      (e) => edges.contains(_edge(reflect(e.$1), reflect(e.$2))),
    )) {
      return true;
    }
  }
  return false;
}

Widget _symmetryField(
  BuildContext context,
  SymmetryBoard board,
  double unit,
  List<int> path, {
  ValueChanged<int>? onTap,
}) {
  final theme = Theme.of(context).colorScheme;
  return SizedBox(
    width: unit * board.width,
    height: unit * board.height,
    child: CustomPaint(
      painter: _SegmentsPainter(board, [...path], unit, theme),
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: board.width,
        ),
        itemCount: board.width * board.height,
        itemBuilder: (context, point) {
          final active = onTap != null && canAppendSymmetry(board, path, point);
          final given = board.joints.contains(point);
          return InkResponse(
            key: ValueKey('symmetry-point-$point'),
            onTap: active ? () => onTap(point) : null,
            child: Center(
              child: Container(
                width: unit * (given ? .44 : .2),
                height: unit * (given ? .44 : .2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: path.contains(point)
                      ? theme.primary
                      : given
                      ? theme.onSurface
                      : active
                      ? theme.outline
                      : theme.outlineVariant,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

NativeSpatialLesson _symmetryLesson() {
  const board = (width: 7, height: 5, joints: {8, 12, 29, 33});
  SpatialLessonFrame frame(String explanation, List<int> path) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: _symmetryField(context, board, (side - 12) / board.width, path),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialSymmetryLessonJoint'), [29, 8, 12]),
    frame(L.t('spatialSymmetryLessonMirror'), [29, 8, 12, 33]),
  ]);
}

class SymmetricLineScreen extends StatefulWidget {
  const SymmetricLineScreen({super.key, required this.state});
  final SharedState state;
  @override
  State<SymmetricLineScreen> createState() => _SymmetricLineScreenState();
}

class _SymmetricLineScreenState extends State<SymmetricLineScreen> {
  late final _ladder = LevelLadder(
    gameId: symmetricLineKey,
    store: SharedLevelStore(widget.state),
    maxLevel: symmetryBoards.length,
  );
  final _path = <int>[];
  int? _index;
  bool _wrong = false, _won = false, _settled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int i) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
    setState(() {
      _index = i;
      _path.clear();
      _wrong = false;
      _won = false;
      _settled = false;
    });
  }

  Future<void> _tap(int point) async {
    if (_won || _index == null) return;
    final board = symmetryBoards[_index!];
    if (!canAppendSymmetry(board, _path, point)) return;
    final closing = _path.isNotEmpty && point == _path.first;
    setState(() {
      if (!closing) {
        _path.add(point);
        _wrong = false;
      } else {
        _won = symmetricLineSolved(board, [..._path, point]);
        _wrong = !_won;
      }
    });
    if (!_won) return;
    await _ladder.win(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialSymmetricRules'),
    nativeLesson: _symmetryLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: L.t('spatialSymmetricLine'),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = symmetryBoards[index];
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 6) / board.width,
                (height - 145) / board.height,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      L.t('spatialSymmetricRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _symmetryField(
                    context,
                    board,
                    unit,
                    _won ? [..._path, _path.first] : _path,
                    onTap: _won ? null : _tap,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${L.t('level')} ${index + 1}/${symmetryBoards.length} · ${_path.isEmpty ? 0 : _path.length - 1 + (_won ? 1 : 0)}/10',
                  ),
                  if (_wrong) Text(L.t('spatialCutCheckFailed')),
                  if (_settled)
                    TextButton(
                      onPressed: () => _start(
                        index == symmetryBoards.length - 1 ? index : index + 1,
                      ),
                      child: Text(
                        L.t(
                          index == symmetryBoards.length - 1
                              ? 'retry'
                              : 'nextLabel',
                        ),
                      ),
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
                  onPressed: _won || _path.isEmpty
                      ? null
                      : () => setState(() {
                          _path.removeLast();
                          _wrong = false;
                        }),
                ),
                AuxAction(
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class _SegmentsPainter extends CustomPainter {
  const _SegmentsPainter(this.board, this.path, this.unit, this.theme);
  final SymmetryBoard board;
  final List<int> path;
  final double unit;
  final ColorScheme theme;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = theme.primary
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    Offset center(int point) => Offset(
      (point % board.width + .5) * unit,
      (point ~/ board.width + .5) * unit,
    );
    for (var i = 1; i < path.length; i++) {
      canvas.drawLine(center(path[i - 1]), center(path[i]), ink);
    }
  }

  @override
  bool shouldRepaint(_SegmentsPainter old) =>
      old.board != board ||
      old.path != path ||
      old.unit != unit ||
      old.theme != theme;
}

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

const arrowLoopRoute = '/games/spatial-arrow-loop';
const arrowLoopKey = 'spatial_arrow_loop';
typedef ArrowLoopBoard = ({int width, int height, List<int> arrows});

const arrowLoopBoards = <ArrowLoopBoard>[
  (width: 3, height: 2, arrows: [2, 0, 3, 1, 2, 0]),
  (width: 3, height: 2, arrows: [1, 1, 2, 0, 2, 3]),
  (width: 4, height: 3, arrows: [1, 3, 3, 2, 2, 2, 3, 3, 0, 3, 0, 3]),
  (width: 4, height: 3, arrows: [1, 1, 0, 2, 2, 2, 3, 3, 0, 3, 0, 3]),
  (width: 4, height: 3, arrows: [2, 3, 2, 3, 1, 0, 3, 1, 1, 1, 0, 0]),
  (
    width: 4,
    height: 4,
    arrows: [1, 3, 1, 2, 2, 2, 0, 3, 1, 1, 2, 2, 0, 0, 1, 3],
  ),
  (
    width: 4,
    height: 4,
    arrows: [1, 2, 1, 2, 2, 0, 0, 2, 1, 1, 0, 2, 0, 1, 0, 3],
  ),
  (
    width: 4,
    height: 4,
    arrows: [1, 2, 1, 2, 2, 1, 0, 0, 0, 2, 3, 3, 0, 3, 0, 3],
  ),
  (
    width: 5,
    height: 4,
    arrows: [2, 3, 2, 3, 3, 1, 0, 3, 1, 0, 1, 1, 2, 0, 3, 1, 0, 1, 3, 0],
  ),
  (
    width: 5,
    height: 4,
    arrows: [1, 0, 1, 2, 2, 0, 3, 2, 3, 3, 1, 0, 0, 0, 1, 0, 1, 3, 0, 3],
  ),
];

const _steps = [(0, -1), (1, 0), (0, 1), (-1, 0)];
const _glyphs = ['↑', '→', '↓', '←'];

(int, int) _position(ArrowLoopBoard board, int cell) =>
    (cell % board.width, cell ~/ board.width);

int _direction(ArrowLoopBoard board, int a, int b) {
  final (x, y) = _position(board, a);
  final (u, v) = _position(board, b);
  return _steps.indexOf((u - x, v - y));
}

Iterable<int> arrowRay(ArrowLoopBoard board, int cell) sync* {
  var (x, y) = _position(board, cell);
  final (dx, dy) = _steps[board.arrows[cell]];
  while (true) {
    x += dx;
    y += dy;
    if (x < 0 || x >= board.width || y < 0 || y >= board.height) return;
    yield y * board.width + x;
  }
}

bool canExtendArrowLoop(ArrowLoopBoard board, List<int> path, int cell) {
  if (cell < 0 || cell >= board.arrows.length || path.contains(cell)) {
    return false;
  }
  if (path.isEmpty) return true;
  final next = _direction(board, path.last, cell);
  if (next < 0) return false;
  if (path.length < 2) return true;
  final prior = _direction(board, path[path.length - 2], path.last);
  return next == prior || next == board.arrows[path.last];
}

bool arrowLoopSolved(ArrowLoopBoard board, List<int> path, List<int> digits) {
  final total = board.arrows.length;
  if (digits.length != total ||
      digits.any((d) => d < 0 || d > 9) ||
      path.length != total ||
      path.toSet().length != total ||
      path.any((cell) => cell < 0 || cell >= total)) {
    return false;
  }
  for (var i = 0; i < total; i++) {
    final cell = path[i];
    final incoming = _direction(board, path[(i + total - 1) % total], cell);
    final outgoing = _direction(board, cell, path[(i + 1) % total]);
    if (incoming < 0 ||
        outgoing < 0 ||
        incoming != outgoing && outgoing != board.arrows[cell]) {
      return false;
    }
    if (digits[cell] !=
        arrowRay(board, cell).map((j) => digits[j]).toSet().length) {
      return false;
    }
  }
  return true;
}

Widget _arrowLoopField(
  BuildContext context,
  ArrowLoopBoard board,
  double side,
  List<int> path,
  List<int> digits, {
  bool closed = false,
  int? focus,
  ValueChanged<int>? onTap,
}) {
  final theme = Theme.of(context).colorScheme;
  final size = Size(side * board.width, side * board.height);
  return SizedBox.fromSize(
    size: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        GridView.builder(
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: board.width,
          ),
          itemCount: board.arrows.length,
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.all(1),
            child: Material(
              color: i == focus
                  ? theme.tertiaryContainer
                  : path.contains(i)
                  ? theme.primaryContainer
                  : theme.surfaceContainerHighest,
              child: InkWell(
                key: ValueKey('spatial-arrow-loop-$i'),
                onTap: onTap == null ? null : () => onTap(i),
                child: Center(
                  child: Text(
                    '${_glyphs[board.arrows[i]]} ${digits[i] < 0 ? "·" : digits[i]}',
                  ),
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: CustomPaint(
            painter: _RoutePainter(
              board,
              side,
              [...path],
              theme.primary,
              closed,
            ),
          ),
        ),
      ],
    ),
  );
}

NativeSpatialLesson _arrowLoopLesson() {
  const board = (width: 5, height: 2, arrows: [1, 1, 2, 2, 2, 0, 0, 3, 3, 3]);
  const given = [-1, 2, 1, 2, 3, -1, -1, -1, -1, -1];
  final answer = arrowRay(board, 0).map((cell) => given[cell]).toSet().length;
  SpatialLessonFrame frame(
    String explanation,
    List<int> path,
    List<int> digits,
    int focus,
  ) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: _arrowLoopField(
        context,
        board,
        (side - 8) / 5,
        path,
        digits,
        focus: focus,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialArrowLoopLessonTurn'), [0, 1, 2, 7], given, 2),
    frame(L.t('spatialArrowLoopLessonDigits'), [], [
      answer,
      ...given.skip(1),
    ], 0),
  ]);
}

class ArrowLoopScreen extends StatefulWidget {
  const ArrowLoopScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<ArrowLoopScreen> createState() => _ArrowLoopScreenState();
}

class _ArrowLoopScreenState extends State<ArrowLoopScreen> {
  late final _ladder = LevelLadder(
    gameId: arrowLoopKey,
    store: SharedLevelStore(widget.state),
    maxLevel: arrowLoopBoards.length,
  );
  int? _index;
  final _path = <int>[];
  late List<int> _digits;
  bool _digitMode = false;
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
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
    setState(() {
      _index = index;
      _digits = List.filled(arrowLoopBoards[index].arrows.length, -1);
      _path.clear();
      _digitMode = _wrong = _won = _settled = false;
    });
  }

  void _tap(ArrowLoopBoard board, int cell) {
    setState(() {
      if (_digitMode) {
        final rayLength = arrowRay(board, cell).length;
        _digits[cell] = (_digits[cell] + 1) % (rayLength + 1);
      } else if (_path.isNotEmpty && _path.last == cell) {
        _path.removeLast();
      } else if (canExtendArrowLoop(board, _path, cell)) {
        _path.add(cell);
      }
      _wrong = false;
    });
  }

  Future<void> _check(ArrowLoopBoard board) async {
    setState(() {
      _won = arrowLoopSolved(board, _path, _digits);
      _wrong = !_won;
    });
    if (!_won) return;
    await _ladder.win(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialArrowLoopRules'),
    nativeLesson: _arrowLoopLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) => GameShell(
    title: L.t('spatialArrowLoop'),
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
      final index = _index;
      if (index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final board = arrowLoopBoards[index];
      final theme = Theme.of(context).colorScheme;
      return LayoutBuilder(
        builder: (context, constraints) {
          final side = math.max(
            0.0,
            math.min(
              (constraints.maxWidth - 8) / board.width,
              (height - 214) / board.height,
            ),
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                Text(L.t('spatialArrowLoopRules'), textAlign: TextAlign.center),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(L.t('spatialArrowLoopPath')),
                      selected: !_digitMode,
                      onSelected: (_) => setState(() => _digitMode = false),
                    ),
                    ChoiceChip(
                      label: Text(L.t('spatialArrowLoopDigits')),
                      selected: _digitMode,
                      onSelected: (_) => setState(() => _digitMode = true),
                    ),
                  ],
                ),
                _arrowLoopField(
                  context,
                  board,
                  side,
                  _path,
                  _digits,
                  closed: _won,
                  onTap: _won ? null : (cell) => _tap(board, cell),
                ),
                Text('${_path.length}/${board.arrows.length}'),
                if (_wrong)
                  Text(
                    L.t('spatialPuzzleIncorrect'),
                    style: TextStyle(color: theme.error),
                  ),
                if (!_won)
                  FilledButton(
                    onPressed: () => _check(board),
                    child: Text(L.t('spatialPuzzleCheck')),
                  )
                else if (_settled)
                  FilledButton(
                    onPressed: () =>
                        _start(math.min(arrowLoopBoards.length - 1, index + 1)),
                    child: Text(
                      L.t(
                        index + 1 == arrowLoopBoards.length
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
    auxRow: _index == null
        ? null
        : AuxBar(
            children: [
              AuxAction(
                icon: Icons.refresh,
                label: L.t('restart'),
                onPressed: _won && !_settled ? null : () => _start(_index!),
              ),
            ],
          ),
  );
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(
    this.board,
    this.side,
    this.route,
    this.color,
    this.closed,
  );
  final ArrowLoopBoard board;
  final double side;
  final List<int> route;
  final Color color;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    if (route.isEmpty) return;
    Offset point(int cell) {
      final (x, y) = _position(board, cell);
      return Offset(side * (x + .24), side * (y + .77));
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < route.length; i++) {
      canvas.drawLine(point(route[i - 1]), point(route[i]), paint);
    }
    if (closed) canvas.drawLine(point(route.last), point(route.first), paint);
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => true;
}

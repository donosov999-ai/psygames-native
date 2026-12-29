import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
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
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';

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
      !_arrowPathClosed(board, path)) {
    return false;
  }
  for (var cell = 0; cell < total; cell++) {
    if (digits[cell] !=
        arrowRay(board, cell).map((j) => digits[j]).toSet().length) {
      return false;
    }
  }
  return true;
}

bool _arrowPathClosed(ArrowLoopBoard board, List<int> path) {
  final total = board.arrows.length;
  if (path.length != total ||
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
  Set<int> moves = const {},
  ValueChanged<int>? onTap,
}) {
  final colors = GamePlaySurface.boardOf(context);
  final ray = focus == null ? const <int>{} : arrowRay(board, focus).toSet();
  final routeInk = closed ? colors.correct : colors.link;
  final touched = path.toSet();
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
          itemBuilder: (context, i) {
            final selected = i == focus;
            final lit = ray.contains(i);
            final move = moves.contains(i);
            final tint = selected || lit ? colors.highlight : routeInk;
            final emphasized = selected || move;
            final border = BorderSide(
              color: emphasized ? tint : colors.boardLine,
              width: emphasized ? 2 : 1,
            );
            return Padding(
              padding: const EdgeInsets.all(1.5),
              child: Material(
                color: Color.lerp(
                  colors.cell,
                  tint,
                  selected
                      ? .24
                      : lit
                      ? .14
                      : touched.contains(i)
                      ? .11
                      : move
                      ? .07
                      : 0,
                ),
                shape: RoundedRectangleBorder(
                  side: border,
                  borderRadius: BorderRadius.circular(9),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('spatial-arrow-loop-$i'),
                  onTap: onTap == null ? null : () => onTap(i),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Align(
                        alignment: const Alignment(.54, -.48),
                        child: _ArrowClue(
                          direction: board.arrows[i],
                          value: digits[i],
                          colors: colors,
                          diameter: side,
                          active: selected || lit,
                        ),
                      ),
                      if (lit)
                        Align(
                          key: ValueKey('arrow-loop-ray-$i'),
                          alignment: const Alignment(-.62, -.52),
                          child: Icon(
                            Icons.circle,
                            size: (side * .085).clamp(4.0, 8.0),
                            color: colors.highlight,
                          ),
                        ),
                      if (move)
                        Align(
                          key: ValueKey('arrow-loop-landing-$i'),
                          alignment: const Alignment(-.53, .56),
                          child: Icon(
                            Icons.add_circle_outline_rounded,
                            size: (side * .19).clamp(10.0, 17.0),
                            color: routeInk,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        IgnorePointer(
          child: CustomPaint(
            painter: _RoutePainter(
              board,
              side,
              [...path],
              routeInk,
              colors.cell,
              closed,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ArrowClue extends StatelessWidget {
  const _ArrowClue({
    required this.direction,
    required this.value,
    required this.colors,
    required this.diameter,
    required this.active,
  });

  final int direction;
  final int value;
  final GameColors colors;
  final double diameter;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final fontSize = (diameter * .27).clamp(13.0, 26.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cell,
        border: Border.all(color: active ? colors.highlight : colors.boardLine),
        borderRadius: BorderRadius.circular(7),
      ),
      child: SizedBox(
        width: diameter * .60,
        height: diameter * .38,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${_glyphs[direction]} ',
                      style: TextStyle(
                        color: active ? colors.highlight : colors.onCell,
                      ),
                    ),
                    TextSpan(
                      text: value < 0 ? '·' : '$value',
                      style: TextStyle(
                        color: value < 0 ? colors.notesInk : colors.onCell,
                      ),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: fontSize,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

NativeSpatialLesson arrowLoopLesson() {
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

typedef _ArrowLoopEdit = ({
  List<int> path,
  List<int> digits,
  bool digitMode,
  int? focus,
});

class _ArrowLoopScreenState extends State<ArrowLoopScreen> {
  late final _ladder = LevelLadder(
    gameId: arrowLoopKey,
    store: SharedLevelStore(widget.state),
    maxLevel: arrowLoopBoards.length,
  );
  int? _index;
  final _path = <int>[];
  final _history = <_ArrowLoopEdit>[];
  late List<int> _digits;
  bool _digitMode = false;
  int? _focused;
  bool _won = false;
  bool _settled = false;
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
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _digits = List.filled(arrowLoopBoards[index].arrows.length, -1);
      _path.clear();
      _history.clear();
      _focused = null;
      _digitMode = _won = _settled = false;
    });
  }

  void _tap(ArrowLoopBoard board, int cell) {
    if (_won) return;
    if (_digitMode) {
      setState(() => _focused = _focused == cell ? null : cell);
      return;
    }
    if (_path.lastOrNull == cell) {
      setState(() {
        _remember();
        _path.removeLast();
      });
    } else if (canExtendArrowLoop(board, _path, cell)) {
      setState(() {
        _remember();
        _path.add(cell);
      });
    } else {
      return;
    }
    _afterEdit(board);
  }

  void _setDigit(ArrowLoopBoard board, int cell, int digit) {
    if (_won || _digits[cell] == digit) return;
    setState(() {
      _remember();
      _digits[cell] = digit;
    });
    _afterEdit(board);
  }

  void _remember() => _history.add((
    path: [..._path],
    digits: [..._digits],
    digitMode: _digitMode,
    focus: _focused,
  ));

  void _undo() {
    if (_won || _history.isEmpty) return;
    setState(() {
      final edit = _history.removeLast();
      _path
        ..clear()
        ..addAll(edit.path);
      _digits = edit.digits;
      _digitMode = edit.digitMode;
      _focused = edit.focus;
    });
    _completion.editAccepted();
  }

  Future<void> _afterEdit(ArrowLoopBoard board) async {
    if (!arrowLoopSolved(board, _path, _digits)) {
      _completion.editAccepted();
      return;
    }
    setState(() => _won = true);
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialArrowLoopRules'),
    nativeLesson: arrowLoopLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) => GameShell(
    title: L.t('spatialArrowLoop'),
    hud: [
      if (_index case final index?) ...[
        spatialLevelHud(index, arrowLoopBoards.length),
        HudItem(
          key: const ValueKey('arrow-loop-route-counter'),
          label: L.t('spatialArrowLoopPath'),
          value: '${_path.length}/${arrowLoopBoards[index].arrows.length}',
          widthSample: '88/88',
          icon: _arrowPathClosed(arrowLoopBoards[index], _path)
              ? Icons.task_alt
              : Icons.route_outlined,
        ),
        HudItem(
          key: const ValueKey('arrow-loop-digit-counter'),
          label: L.t('spatialArrowLoopDigits'),
          value:
              '${_digits.where((digit) => digit >= 0).length}/${arrowLoopBoards[index].arrows.length}',
          widthSample: '88/88',
          icon: Icons.pin_outlined,
        ),
      ],
    ],
    onRules: () => showGameRules(
      context,
      title: L.t('spatialArrowLoop'),
      ruleKey: 'spatialArrowLoopRules',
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
      final index = _index;
      if (index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final board = arrowLoopBoards[index];
      final colors = GamePlaySurface.boardOf(context);
      final total = board.arrows.length;
      final filled = _digits.where((d) => d >= 0).length;
      final closed = _arrowPathClosed(board, _path);
      final focus = _digitMode && !_won ? _focused : null;
      final rayLength = focus == null ? 0 : arrowRay(board, focus).length;
      final moves = _won || _digitMode || _path.isEmpty
          ? const <int>{}
          : {
              for (var i = 0; i < total; i++)
                if (canExtendArrowLoop(board, _path, i)) i,
            };
      final unresolved = !_won && _path.length == total && filled == total;
      final cue = _won
          ? L.t('spatialArrowLoopClosed')
          : unresolved
          ? (closed
                ? L.t('spatialArrowLoopWrongDigits')
                : L.t('navigatorJumpSumsDeadEnd'))
          : _digitMode
          ? (focus == null
                ? L.t('spatialArrowLoopDigitPick')
                : L.t('spatialArrowLoopDigitCount'))
          : closed
          ? L.t('spatialArrowLoopFill')
          : _path.isEmpty
          ? L.t('spatialArrowLoopBegin')
          : moves.isEmpty
          ? L.t('navigatorJumpSumsDeadEnd')
          : L.t('spatialArrowLoopStep');
      return LayoutBuilder(
        builder: (context, constraints) {
          final space = math.min(constraints.maxWidth - 28, 510.0);
          final side = math.min(
            math.min(space / board.width, 110.0),
            math.max(44.0, (height - 182) / board.height),
          );
          return CenteredGameField(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    _EditorMode(
                      key: const ValueKey('arrow-loop-path-mode'),
                      label: L.t('spatialArrowLoopPath'),
                      icon: Icons.route_outlined,
                      selected: !_digitMode,
                      onSelected: _won
                          ? null
                          : () => setState(() => _digitMode = false),
                    ),
                    _EditorMode(
                      key: const ValueKey('arrow-loop-digit-mode'),
                      label: L.t('spatialArrowLoopDigits'),
                      icon: Icons.pin_outlined,
                      selected: _digitMode,
                      onSelected: _won
                          ? null
                          : () => setState(() => _digitMode = true),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _arrowLoopField(
                  context,
                  board,
                  side,
                  _path,
                  _digits,
                  closed: closed,
                  focus: focus,
                  moves: moves,
                  onTap: _won ? null : (cell) => _tap(board, cell),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    cue,
                    key: ValueKey(
                      unresolved ? 'arrow-loop-unresolved' : 'arrow-loop-cue',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: unresolved && closed
                          ? colors.wrongInk
                          : colors.onCell,
                    ),
                  ),
                ),
                if (!_won)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: focus == null
                        ? const SizedBox.shrink()
                        : SudokuKeys(
                            values: [
                              for (var digit = 0; digit <= rayLength; digit++)
                                digit,
                            ],
                            onDigit: (digit) => _setDigit(board, focus, digit),
                            onErase: () => _setDigit(board, focus, -1),
                            onPaint: (_) {},
                            digitKey: sudokuDigitKeys('arrow-loop'),
                            eraseKey: const ValueKey('arrow-loop-erase'),
                            maxRows: 2,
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
                key: const ValueKey('arrow-loop-undo'),
                icon: Icons.undo,
                label: L.t('btn_undo'),
                onPressed: _history.isEmpty || _won ? null : _undo,
              ),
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

class _EditorMode extends StatelessWidget {
  const _EditorMode({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: Icon(icon, size: 16),
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    onSelected: onSelected == null ? null : (_) => onSelected!(),
  );
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(
    this.board,
    this.side,
    this.route,
    this.color,
    this.paper,
    this.closed,
  );
  final ArrowLoopBoard board;
  final double side;
  final List<int> route;
  final Color color;
  final Color paper;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    if (route.isEmpty) return;
    Offset point(int cell) {
      final (x, y) = _position(board, cell);
      return Offset(side * (x + .265), side * (y + .765));
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = (side * .067).clamp(2.8, 6.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final casing = Paint()
      ..color = paper
      ..strokeWidth = paint.strokeWidth + 3
      ..strokeCap = StrokeCap.round;
    final head = Paint()
      ..color = paper
      ..strokeWidth = (paint.strokeWidth * .28).clamp(1.1, 1.7)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final segments = [
      for (var i = 1; i < route.length; i++)
        (point(route[i - 1]), point(route[i])),
      if (closed) (point(route.last), point(route.first)),
    ];
    for (final (a, b) in segments) {
      canvas.drawLine(a, b, casing);
    }
    for (final (a, b) in segments) {
      canvas.drawLine(a, b, paint);
      final unit = (b - a) / (b - a).distance;
      final tip = Offset.lerp(a, b, .57)!;
      final back = tip - unit * paint.strokeWidth * .58;
      final wing = Offset(-unit.dy, unit.dx) * paint.strokeWidth * .23;
      canvas.drawPath(
        Path()
          ..moveTo((back + wing).dx, (back + wing).dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo((back - wing).dx, (back - wing).dy),
        head,
      );
    }
    canvas.drawCircle(
      point(route.first),
      paint.strokeWidth + 1.5,
      Paint()..color = paper,
    );
    canvas.drawCircle(point(route.first), paint.strokeWidth, paint);
    canvas.drawCircle(
      point(route.first),
      paint.strokeWidth * .44,
      Paint()..color = paper,
    );
    if (!closed) {
      canvas.drawCircle(point(route.last), paint.strokeWidth * .68, paint);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter oldDelegate) => true;
}

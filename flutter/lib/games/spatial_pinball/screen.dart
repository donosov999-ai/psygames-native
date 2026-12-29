import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aurora_glass.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../diogen/board_completion.dart';

const pinballRoute = '/games/spatial-pinball';
const pinballLevelKey = 'spatial_pinball';

typedef PinballBoard = ({
  int width,
  int height,
  List<int> points,
  Map<int, int> fixed,
  int target,
});
typedef BallRun = ({List<int> path, int? score});

int _stepsShown(int length, double progress) =>
    length == 0 ? 0 : (progress * (length - .5) + .5).floor().clamp(0, length);

const pinballBoards = <PinballBoard>[
  (
    width: 4,
    height: 4,
    points: [6, 0, 0, 6, 0, 0, 5, 0, 0, 0, 3, 0, 8, 3, 9, 8],
    fixed: {9: 2, 1: 1},
    target: 30,
  ),
  (
    width: 4,
    height: 4,
    points: [2, 0, 0, 7, 0, 0, 0, 6, 8, 0, 0, 0, 6, 5, 7, 8],
    fixed: {6: 1, 2: 1},
    target: 22,
  ),
  (
    width: 4,
    height: 4,
    points: [5, 0, 0, 0, 0, 0, 5, 0, 6, 0, 0, 2, 1, 3, 4, 7],
    fixed: {9: 1, 2: 1},
    target: 21,
  ),
  (
    width: 5,
    height: 4,
    points: [9, 0, 0, 2, 0, 2, 4, 0, 0, 5, 0, 0, 0, 0, 4, 9, 6, 1, 6, 6],
    fixed: {4: 2, 7: 1},
    target: 32,
  ),
  (
    width: 5,
    height: 4,
    points: [4, 0, 0, 0, 0, 3, 0, 0, 0, 7, 5, 0, 9, 0, 3, 7, 3, 3, 8, 2],
    fixed: {6: 1, 4: 1},
    target: 29,
  ),
  (
    width: 5,
    height: 4,
    points: [4, 0, 0, 0, 0, 0, 8, 0, 9, 5, 0, 1, 2, 0, 0, 1, 3, 1, 8, 5],
    fixed: {13: 2, 1: 1},
    target: 33,
  ),
  (
    width: 5,
    height: 5,
    points: [
      3,
      2,
      8,
      3,
      5,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      9,
      0,
      6,
      0,
      1,
      0,
      9,
      3,
      9,
      3,
      5,
      9,
    ],
    fixed: {10: 1, 6: 1},
    target: 37,
  ),
  (
    width: 5,
    height: 5,
    points: [
      1,
      3,
      0,
      5,
      5,
      0,
      5,
      9,
      0,
      0,
      0,
      7,
      0,
      0,
      0,
      4,
      1,
      9,
      0,
      0,
      1,
      4,
      2,
      7,
      4,
    ],
    fixed: {18: 1, 5: 2},
    target: 31,
  ),
  (
    width: 5,
    height: 5,
    points: [
      7,
      1,
      2,
      0,
      7,
      0,
      8,
      4,
      9,
      0,
      0,
      6,
      0,
      9,
      0,
      0,
      0,
      4,
      0,
      0,
      2,
      8,
      3,
      1,
      1,
    ],
    fixed: {5: 1, 12: 1},
    target: 49,
  ),
  (
    width: 5,
    height: 5,
    points: [
      8,
      0,
      0,
      2,
      4,
      8,
      7,
      0,
      8,
      5,
      0,
      0,
      0,
      2,
      6,
      0,
      1,
      0,
      0,
      0,
      4,
      1,
      3,
      1,
      3,
    ],
    fixed: {1: 1, 15: 2},
    target: 26,
  ),
];

BallRun tracePinball(PinballBoard board, Map<int, int> mirrors, int column) {
  if (column < 0 ||
      column >= board.width ||
      mirrors.length != 3 ||
      mirrors.entries.any(
        (e) =>
            e.key < 0 ||
            e.key >= board.points.length ||
            board.points[e.key] != 0 ||
            board.fixed.containsKey(e.key) ||
            ![1, 2].contains(e.value),
      )) {
    return (path: const [], score: null);
  }
  var x = column, y = board.height - 1, dx = 0, dy = -1, score = 0;
  final path = <int>[];
  final visited = <(int, int, int)>{};
  while (x >= 0 && x < board.width && y >= 0 && y < board.height) {
    final cell = y * board.width + x;
    if (!visited.add((cell, dx, dy))) return (path: path, score: null);
    path.add(cell);
    score += board.points[cell];
    switch (board.fixed[cell] ?? mirrors[cell]) {
      case 1:
        (dx, dy) = (-dy, -dx);
      case 2:
        (dx, dy) = (dy, dx);
    }
    x += dx;
    y += dy;
  }
  return (path: path, score: score);
}

class PinballScreen extends StatefulWidget {
  const PinballScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<PinballScreen> createState() => _PinballScreenState();
}

class PinballField extends StatelessWidget {
  const PinballField({
    super.key,
    required this.board,
    required this.mirrors,
    required this.column,
    required this.height,
    this.run,
    this.motion,
    this.focus,
    this.showLaunch = false,
    this.changeMirror,
    this.changeColumn,
    this.shoot,
  });

  final PinballBoard board;
  final Map<int, int> mirrors;
  final int column;
  final double height;
  final BallRun? run;
  final Animation<double>? motion;
  final int? focus;
  final bool showLaunch;
  final ValueChanged<int>? changeMirror, changeColumn;
  final VoidCallback? shoot;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final aurora = GamePlaySurface.usesCrystal(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final unit = math.max(
          0.0,
          math.min(
            (bounds.maxWidth - 20) / board.width,
            (height - (showLaunch ? 110 : 8)) / (board.height + .76),
          ),
        );
        if (unit < 4) return const SizedBox.shrink();
        final path = run?.path ?? const <int>[];
        final ball = motion;
        Widget table(double progress) {
          final visited = path.take(_stepsShown(path.length, progress)).toSet();
          return SizedBox(
            width: unit * board.width,
            height: unit * board.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: CustomPaint(
                    painter: _PinballTable(
                      board,
                      roles,
                      path,
                      visited,
                      progress,
                    ),
                  ),
                ),
                Column(
                  children: [
                    for (var r = 0; r < board.height; r++)
                      Row(
                        children: [
                          for (var c = 0; c < board.width; c++)
                            _cell(r * board.width + c, roles, unit, visited),
                        ],
                      ),
                  ],
                ),
                if (path.isNotEmpty && progress < 1)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _PinballBall(board.width, path, progress, roles),
                    ),
                  ),
              ],
            ),
          );
        }

        return Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ball == null)
                  table(1)
                else
                  AnimatedBuilder(
                    animation: ball,
                    builder: (_, _) => table(ball.value),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var c = 0; c < board.width; c++)
                      SizedBox(
                        width: unit,
                        height: unit * .72,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                          child: Semantics(
                            selected: c == column,
                            label: '${L.t('spatialPinballLane')} ${c + 1}',
                            child: Material(
                              color: c == column
                                  ? Color.alphaBlend(
                                      roles.link.withValues(alpha: .18),
                                      roles.cell,
                                    )
                                  : roles.cellAlt,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                                side: BorderSide(
                                  color: c == column
                                      ? roles.link
                                      : roles.boardLine,
                                  width: c == column ? 2 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: ValueKey('pinball-start-$c'),
                                onTap: changeColumn == null
                                    ? null
                                    : () => changeColumn!(c),
                                child: Icon(
                                  c == column
                                      ? Icons.circle
                                      : Icons.arrow_upward_rounded,
                                  size: unit * .32,
                                  color: c == column
                                      ? roles.link
                                      : roles.notesInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (showLaunch) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      run != null && run!.score == null
                          ? L.t('spatialPinballCycle')
                          : L.t('spatialPinballAim'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  _launcher(roles, aurora, dark),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _launcher(GameColors roles, bool aurora, bool dark) {
    final action = mirrors.length == 3 ? shoot : null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final button = FilledButton.icon(
      key: const ValueKey('pinball-shoot'),
      onPressed: action,
      style: FilledButton.styleFrom(
        shape: shape,
        backgroundColor: aurora ? Colors.transparent : roles.selected,
        foregroundColor: aurora
            ? ChromePalette.of(dark).onPrimary
            : roles.onStrong,
        disabledBackgroundColor: aurora ? Colors.transparent : roles.cellAlt,
        disabledForegroundColor: roles.notesInk,
        shadowColor: Colors.transparent,
      ),
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text(L.t('spatialPinballShoot')),
    );
    if (!aurora) return button;
    return DecoratedBox(
      decoration: action == null
          ? AuroraGlass.panel(dark, radius: 14, glow: false)
          : AuroraGlass.primary(dark, radius: 14),
      child: button,
    );
  }

  Widget _cell(int cell, GameColors roles, double unit, Set<int> visited) {
    final points = board.points[cell];
    final fixed = board.fixed[cell];
    final mirror = fixed ?? mirrors[cell];
    final active = visited.contains(cell);
    final editable =
        points == 0 &&
        fixed == null &&
        changeMirror != null &&
        (mirror != null || mirrors.length < 3);
    return SizedBox.square(
      dimension: unit,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('pinball-mirror-$cell'),
          borderRadius: BorderRadius.circular(8),
          onTap: editable ? () => changeMirror!(cell) : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: points > 0
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-.25, -.35),
                            radius: .72,
                            colors: [
                              active ? roles.correct : roles.cell,
                              Color.lerp(
                                roles.cell,
                                active ? roles.correct : roles.reward,
                                active ? .85 : .55,
                              )!,
                            ],
                          ),
                          border: Border.all(
                            color: active ? roles.correct : roles.reward,
                            width: 2.5,
                          ),
                        ),
                        child: SizedBox.square(
                          dimension: unit * .58,
                          child: Center(
                            child: Text(
                              '$points',
                              style: TextStyle(
                                color: roles.onCell,
                                fontSize: unit * .26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      )
                    : mirror != null
                    ? Semantics(
                        label: mirror == 1 ? '/' : '\\',
                        child: SizedBox.square(
                          dimension: unit * .60,
                          child: CustomPaint(
                            painter: _Reflector(
                              mirror,
                              fixed == null ? roles.link : roles.onCell,
                              roles.cell,
                            ),
                          ),
                        ),
                      )
                    : !active && editable
                    ? Icon(
                        Icons.add_rounded,
                        size: unit * .23,
                        color: roles.notesInk,
                      )
                    : null,
              ),
              if (fixed != null)
                PositionedDirectional(
                  top: unit * .10,
                  end: unit * .10,
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: unit * .17,
                    color: roles.notesInk,
                    semanticLabel: L.t('spatialPinballFixed'),
                  ),
                ),
              if (cell == focus)
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: roles.hint, width: 2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Path _pinballTrack(List<int> path, double unit, double height, int width) {
  Offset center(int cell) =>
      Offset((cell % width + .5) * unit, (cell ~/ width + .5) * unit);
  final track = Path()..moveTo(center(path.first).dx, height);
  for (final cell in path) {
    final p = center(cell);
    track.lineTo(p.dx, p.dy);
  }
  return track;
}

class _PinballBall extends CustomPainter {
  const _PinballBall(this.columns, this.path, this.progress, this.roles);

  final int columns;
  final List<int> path;
  final double progress;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / columns;
    final route = _pinballTrack(
      path,
      unit,
      size.height,
      columns,
    ).computeMetrics().single;
    final point = route.getTangentForOffset(route.length * progress)!.position;
    final radius = unit * .125;
    canvas.drawCircle(point, radius, Paint()..color = roles.boardLineStrong);
    canvas.drawCircle(
      point,
      radius * .84,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.34, -.48),
          colors: [roles.cell, roles.reward, roles.boardLineStrong],
        ).createShader(Rect.fromCircle(center: point, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(_PinballBall old) =>
      old.columns != columns ||
      old.path != path ||
      old.progress != progress ||
      old.roles != roles;
}

class _PinballTable extends CustomPainter {
  const _PinballTable(
    this.board,
    this.roles,
    this.path,
    this.visited,
    this.progress,
  );

  final PinballBoard board;
  final GameColors roles;
  final List<int> path;
  final Set<int> visited;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / board.width;
    Offset center(int cell) =>
        Offset((cell % board.width + .5) * u, (cell ~/ board.width + .5) * u);
    final fill = Paint();
    final shell = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(12),
    );
    final bed = Color.lerp(roles.cellAlt, roles.link, .25)!;
    canvas.drawRRect(shell, fill..color = bed);
    for (var c = 0; c < board.points.length; c++) {
      final rect = Rect.fromCenter(
        center: center(c),
        width: u - 6,
        height: u - 6,
      );
      final tile = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      final color = Color.lerp(
        roles.cell,
        roles.link,
        board.fixed.containsKey(c) ? .22 : .12,
      )!;
      canvas.drawRRect(
        tile,
        fill
          ..style = PaintingStyle.fill
          ..color = visited.contains(c)
              ? Color.alphaBlend(roles.link.withValues(alpha: .16), color)
              : color,
      );
      canvas.drawRRect(
        tile,
        fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = roles.boardLine,
      );
    }
    canvas.drawRRect(
      shell,
      fill
        ..style = PaintingStyle.stroke
        ..color = roles.link
        ..strokeWidth = 2.6,
    );
    if (path.isEmpty) return;
    final track = _pinballTrack(path, u, size.height, board.width);
    final route = track.computeMetrics().single;
    final distance = progress * route.length;
    final motion = route.extractPath(0, distance);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = u * .16
      ..color = roles.cell;
    canvas.drawPath(motion, stroke);
    stroke
      ..strokeWidth = u * .085
      ..color = roles.link;
    canvas.drawPath(motion, stroke);
  }

  @override
  bool shouldRepaint(_PinballTable prior) =>
      board != prior.board ||
      roles != prior.roles ||
      path != prior.path ||
      progress != prior.progress;
}

class _Reflector extends CustomPainter {
  const _Reflector(this.orientation, this.color, this.rim);

  final int orientation;
  final Color color, rim;

  @override
  void paint(Canvas canvas, Size size) {
    final a = Offset(2, orientation == 1 ? size.height - 2 : 2);
    final b = Offset(size.width - 2, orientation == 1 ? 2 : size.height - 2);
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..color = rim
      ..strokeWidth = size.width * .22;
    canvas.drawLine(a, b, pen);
    pen
      ..color = color
      ..strokeWidth = size.width * .12;
    canvas.drawLine(a, b, pen);
  }

  @override
  bool shouldRepaint(_Reflector oldDelegate) =>
      orientation != oldDelegate.orientation ||
      color != oldDelegate.color ||
      rim != oldDelegate.rim;
}

NativeSpatialLesson _pinballLesson() {
  const sample = (
    width: 4,
    height: 4,
    points: [0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0],
    fixed: <int, int>{},
    target: 3,
  );
  const mirrors = {0: 2, 3: 1, 9: 1};
  return NativeSpatialLesson([
    (
      explanation: L.t('spatialPinballLessonReflect'),
      field: (_, side) => PinballField(
        board: sample,
        mirrors: mirrors,
        column: 1,
        height: side,
        focus: 9,
      ),
    ),
    (
      explanation: L.t('spatialPinballLessonCollect'),
      field: (_, side) => PinballField(
        board: sample,
        mirrors: mirrors,
        column: 1,
        height: side,
        run: tracePinball(sample, mirrors, 1),
        focus: 10,
      ),
    ),
  ]);
}

class _PinballScreenState extends State<PinballScreen>
    with SingleTickerProviderStateMixin {
  late final _ladder = LevelLadder(
    gameId: pinballLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: pinballBoards.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  final _mirrors = <int, int>{};
  final _moves = <({Map<int, int> mirrors, int lane})>[];
  int _startColumn = 0;
  int? _index;
  BallRun? _run;
  bool _firing = false;
  int _steps = 0;
  late final _flight = AnimationController(vsync: this)
    ..addListener(_step)
    ..addStatusListener(_flightStatus);
  late final VoidCallback _offHold;
  bool _won = false;
  bool _settled = false;
  PinballBoard get _board => pinballBoards[_index!];

  @override
  void initState() {
    super.initState();
    _offHold = onGameHold((held) {
      if (!_firing) return;
      if (held) {
        _flight.stop();
      } else {
        _flight.forward();
      }
    });
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    _flight.stop();
    setState(() {
      _index = index;
      _startColumn = 0;
      _mirrors.clear();
      _moves.clear();
      _run = null;
      _steps = 0;
      _firing = false;
      _won = false;
      _settled = false;
    });
  }

  void _mirror(int cell) {
    if (_firing || _won) return;
    if (!_mirrors.containsKey(cell) && _mirrors.length == 3) return;
    setState(() {
      _remember();
      _run = null;
      switch (_mirrors[cell]) {
        case 1:
          _mirrors[cell] = 2;
        case 2:
          _mirrors.remove(cell);
        default:
          if (_mirrors.length < 3) _mirrors[cell] = 1;
      }
    });
    _completion.editAccepted();
  }

  void _remember() =>
      _moves.add((mirrors: Map.of(_mirrors), lane: _startColumn));

  void _undo() {
    if (_firing || _won || _moves.isEmpty) return;
    final edit = _moves.removeLast();
    setState(() {
      _startColumn = edit.lane;
      _run = null;
      _mirrors
        ..clear()
        ..addAll(edit.mirrors);
    });
    _completion.editAccepted();
  }

  void _step() {
    if (!_firing) return;
    final next = _stepsShown(_run!.path.length, _flight.value);
    if (next != _steps) setState(() => _steps = next);
  }

  void _flightStatus(AnimationStatus status) {
    if (_firing && status == AnimationStatus.completed) {
      unawaited(_finishFlight());
    }
  }

  void _shoot() {
    if (_firing || _won || _mirrors.length != 3) return;
    final result = tracePinball(_board, _mirrors, _startColumn);
    _flight.duration = Duration(
      milliseconds: (result.path.length * 105).clamp(380, 2100),
    );
    _flight.value = 0;
    setState(() {
      _run = result;
      _steps = 0;
      _firing = true;
    });
    _completion.editAccepted();
    if (MediaQuery.disableAnimationsOf(context) || result.path.isEmpty) {
      _flight.value = 1;
    } else if (!isGameHeld()) {
      _flight.forward();
    }
  }

  Future<void> _finishFlight() async {
    final result = _run!;
    setState(() {
      _firing = false;
      _won = result.score == _board.target;
    });
    if (!_won) {
      if (result.score == null) await _completion.rejectBoard();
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
    _offHold();
    _flight.dispose();
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialPinballRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _pinballLesson,
    route: pinballRoute,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final result = _run;
    final score = result == null
        ? null
        : _firing
        ? result.path
              .take(_steps)
              .fold<int>(0, (sum, c) => sum + _board.points[c])
        : result.score;
    return GameShell(
      title: L.t('spatialPinball'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialPinball'),
        ruleKey: 'spatialPinballRules',
      ),
      hud: [
        if (index != null) ...[
          spatialLevelHud(index, pinballBoards.length),
          HudItem(
            label: L.t('spatialPinballMirrors'),
            value: '${_mirrors.length}/3',
            icon: Icons.linear_scale_rounded,
          ),
          HudItem(
            label: L.t('score'),
            value: '${score ?? '—'}/${_board.target}',
            widthSample: '${_board.target}/${_board.target}',
            priority: HudPriority.essential,
            icon: Icons.stars_outlined,
          ),
        ],
      ],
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
      field: (_, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return PinballField(
          board: _board,
          mirrors: _mirrors,
          column: _startColumn,
          run: _run,
          height: height,
          showLaunch: true,
          motion: _firing ? _flight : null,
          changeMirror: _won || _firing ? null : _mirror,
          changeColumn: _won || _firing
              ? null
              : (column) {
                  if (_startColumn == column) return;
                  setState(() {
                    _remember();
                    _startColumn = column;
                    _run = null;
                  });
                  _completion.editAccepted();
                },
          shoot: _won || _firing ? null : _shoot,
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('pinball-undo'),
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _firing || _moves.isEmpty ? null : _undo,
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled || _firing
                      ? null
                      : () => _start(index),
                ),
              ],
            ),
    );
  }
}

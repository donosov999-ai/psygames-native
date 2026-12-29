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
import '../spatial_hub/hinted_board.dart';
import '../spatial_hub/native_lesson.dart';
import '../mental_rotation/cube_faces.dart';
import '../mental_rotation/geometry.dart' as geometry;
import 'mode.dart';

export 'mode.dart';

typedef CubeRouteBoard = ({int width, int height, String clues});
typedef CubeRouteStep = ({int cell, int visited, FaceMap faces});

const markedCubeBoards = <CubeRouteBoard>[
  (width: 3, height: 3, clues: '1.....1..'),
  (width: 3, height: 3, clues: '......1.1'),
  (width: 3, height: 4, clues: '...11....1..'),
  (width: 3, height: 5, clues: '..1...111...1..'),
  (width: 4, height: 5, clues: '...........11...1...'),
  (width: 5, height: 5, clues: '..1.1.......1.......1...1'),
  (width: 5, height: 5, clues: '.....1111........1..1...1'),
  (width: 5, height: 5, clues: '.......1....1.....1.1..1.'),
  (width: 5, height: 5, clues: '...11...............11...'),
  (width: 5, height: 5, clues: '...............1....1....'),
  (width: 5, height: 6, clues: '....11111.......1......111....'),
  (width: 5, height: 6, clues: '.1.1.................11..1...1'),
  (width: 5, height: 6, clues: '..1.........1.......1....1...1'),
  (width: 5, height: 6, clues: '.......1.................1....'),
  (width: 5, height: 7, clues: '....11.1.1..1....1....1..1.1.11....'),
  (width: 5, height: 7, clues: '...1....1........11.11........1....'),
  (width: 5, height: 7, clues: '.1....1.....1...........1.....1...1'),
  (width: 5, height: 7, clues: '..............................1...1'),
];

const numberedCubeBoards = <CubeRouteBoard>[
  (width: 3, height: 3, clues: '......1..'),
  (width: 3, height: 3, clues: '......2..'),
  (width: 3, height: 4, clues: '.........4..'),
  (width: 3, height: 5, clues: '...........41..'),
  (width: 4, height: 5, clues: '.........3.......1..'),
  (width: 5, height: 5, clues: '.............5....53...5.'),
  (width: 5, height: 5, clues: '.5..1........5...........'),
  (width: 5, height: 5, clues: '.24......................'),
  (width: 5, height: 5, clues: '......5....2.............'),
  (width: 5, height: 5, clues: '.......25................'),
  (width: 5, height: 6, clues: '......63.......1.......6......'),
  (width: 5, height: 6, clues: '..5.........1....1............'),
  (width: 5, height: 6, clues: '.1..........6........4........'),
  (width: 5, height: 6, clues: '...............4.......6......'),
  (width: 5, height: 7, clues: '......6.........34.....5.......5...'),
  (width: 5, height: 7, clues: '...2......6..........3..2..........'),
  (width: 5, height: 7, clues: '.2..4..5...........................'),
  (width: 5, height: 7, clues: '.3.......3.........................'),
];

class CubeRoutePuzzle {
  const CubeRoutePuzzle(this.mode, this.board);

  final CubeRouteMode mode;
  final CubeRouteBoard board;

  int get end => mode == CubeRouteMode.dots
      ? board.width - 1
      : board.width * board.height - 1;

  CubeRouteStep get start {
    final cell = mode == CubeRouteMode.dots
        ? board.width * (board.height - 1)
        : 0;
    return (
      cell: cell,
      visited: 1 << cell,
      faces: {
        for (final face in CubeFace.values) face: FaceMark.values[face.index],
      },
    );
  }

  bool won(CubeRouteStep step) =>
      step.cell == end &&
      step.visited == (1 << (board.width * board.height)) - 1;

  CubeRouteStep? move(CubeRouteStep from, int to) {
    if (to < 0 ||
        to >= board.width * board.height ||
        (from.visited & (1 << to)) != 0 ||
        from.cell == end) {
      return null;
    }
    final dx = to % board.width - from.cell % board.width;
    final dy = to ~/ board.width - from.cell ~/ board.width;
    if (dx.abs() + dy.abs() != 1) return null;
    final faces = dx == 0
        ? rotateFaces(from.faces, geometry.Axis.x, dy)
        : rotateFaces(from.faces, geometry.Axis.z, -dx);
    final top = faces[CubeFace.up]!.index + 1;
    final clue = board.clues[to];
    final matches = mode == CubeRouteMode.dots
        ? (clue == '1') == (top == 1)
        : clue == '.' || clue == '$top';
    if (!matches) return null;
    final step = (cell: to, visited: from.visited | (1 << to), faces: faces);
    return to == end && !won(step) ? null : step;
  }
}

class CubeRouteScreen extends StatefulWidget {
  const CubeRouteScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final CubeRouteMode mode;

  @override
  State<CubeRouteScreen> createState() => _CubeRouteScreenState();
}

class CubeRouteField extends StatelessWidget {
  const CubeRouteField({
    super.key,
    required this.puzzle,
    required this.current,
    required this.side,
    this.route = const [],
    this.focus,
    this.onRoll,
  });

  final CubeRoutePuzzle puzzle;
  final CubeRouteStep current;
  final double side;
  final List<int> route;
  final int? focus;
  final ValueChanged<CubeRouteStep>? onRoll;

  @override
  Widget build(BuildContext context) {
    final board = puzzle.board;
    final colors = GamePlaySurface.boardOf(context);
    const gap = 4.0;
    final tile = math.max(0.0, side - gap);
    if (tile == 0) return const SizedBox.shrink();
    final canAnimate = !MediaQuery.disableAnimationsOf(context);
    Offset corner(int cell) =>
        Offset(cell % board.width * side, cell ~/ board.width * side);
    final currentCorner = corner(current.cell);
    final top = current.faces[CubeFace.up]!.index + 1;
    final count = board.width * board.height;
    return SizedBox(
      width: board.width * side - gap,
      height: board.height * side - gap,
      child: Stack(
        children: [
          for (var cell = 0; cell < count; cell++)
            Positioned.fromRect(
              rect: corner(cell) & Size.square(tile),
              child: Builder(
                builder: (context) {
                  final visited = current.visited & (1 << cell) != 0;
                  final next = puzzle.move(current, cell);
                  final clue = board.clues[cell];
                  final fill = visited
                      ? Color.alphaBlend(
                          colors.link.withValues(alpha: .28),
                          colors.cell,
                        )
                      : colors.cell;
                  return Semantics(
                    label: cell == current.cell
                        ? '${L.t('cubeRouteTop')}: $top'
                        : cell == puzzle.end
                        ? L.t('rbGoal')
                        : clue != '.'
                        ? clue
                        : '${cell ~/ board.width + 1}, ${cell % board.width + 1}',
                    selected: cell == current.cell,
                    child: OutlinedButton(
                      key: ValueKey('cube-route-$cell'),
                      onPressed: next == null || onRoll == null
                          ? null
                          : () => onRoll!(next),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: colors.cellAlt,
                        disabledBackgroundColor: fill,
                        side: BorderSide(
                          color: cell == focus
                              ? colors.highlight
                              : cell == current.cell ||
                                    next != null ||
                                    cell == puzzle.end
                              ? colors.selected
                              : colors.boardLine,
                          width: cell == current.cell || cell == focus
                              ? 2.4
                              : next != null
                              ? 1.6
                              : 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          if (route.length > 1)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: const ValueKey('cube-route-trail'),
                  painter: _CubeTrailPainter(
                    [
                      for (final cell in route)
                        corner(cell) + Offset(tile / 2, tile / 2),
                    ],
                    colors.link,
                    tile * .17,
                  ),
                ),
              ),
            ),
          for (var cell = 0; cell < count; cell++)
            if (cell != current.cell &&
                (cell == puzzle.end || board.clues[cell] != '.'))
              Positioned.fromRect(
                rect: corner(cell) & Size.square(tile),
                child: IgnorePointer(
                  child: Align(
                    alignment: current.visited & (1 << cell) != 0
                        ? const Alignment(.68, -.68)
                        : Alignment.center,
                    child: cell == puzzle.end
                        ? Icon(
                            Icons.flag_rounded,
                            color: colors.selected,
                            size: tile * .42,
                          )
                        : puzzle.mode == CubeRouteMode.dots
                        ? Icon(
                            Icons.circle,
                            color: colors.onCell,
                            size: tile * .16,
                          )
                        : Text(
                            board.clues[cell],
                            style: TextStyle(
                              color: colors.onCell,
                              fontSize: tile * .30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                ),
              ),
          AnimatedPositioned(
            duration: canAnimate
                ? const Duration(milliseconds: 160)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            left: currentCorner.dx,
            top: currentCorner.dy,
            width: tile,
            height: tile,
            child: IgnorePointer(
              child: Center(
                child: _RouteDie(
                  key: const ValueKey('cube-route-die'),
                  side: tile * .78,
                  faces: current.faces,
                  colors: colors,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CubeTrailPainter extends CustomPainter {
  const _CubeTrailPainter(this.points, this.color, this.width);
  final List<Offset> points;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CubeTrailPainter old) =>
      old.color != color || old.width != width || old.points != points;
}

class _RouteDie extends StatelessWidget {
  const _RouteDie({
    super.key,
    required this.side,
    required this.faces,
    required this.colors,
  });
  final double side;
  final FaceMap faces;
  final GameColors colors;

  @override
  Widget build(BuildContext context) {
    Widget digit(
      CubeFace face,
      double x,
      double y,
      Color ink,
      double fontSize,
    ) {
      final center = Offset(x, y) * (side / 48);
      return Positioned(
        left: center.dx,
        top: center.dy,
        child: FractionalTranslation(
          translation: const Offset(-.5, -.5),
          child: Text(
            '${faces[face]!.index + 1}',
            key: ValueKey('cube-route-face-${face.name}'),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: fontSize * side / 48,
              height: 1,
              color: ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: _RouteDiePainter(colors),
          child: Stack(
            children: [
              digit(CubeFace.front, 13.5, 29, colors.onCell, 11),
              digit(CubeFace.right, 34.5, 29, colors.onStrong, 11),
              digit(CubeFace.up, 24, 13, colors.onCell, 14),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteDiePainter extends CustomPainter {
  const _RouteDiePainter(this.colors);
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48;
    canvas.save();
    canvas.scale(s);
    const top = Offset(24, 3), left = Offset(3, 13), right = Offset(45, 13);
    const center = Offset(24, 23), lowerLeft = Offset(3, 34);
    const lowerRight = Offset(45, 34), bottom = Offset(24, 45);
    void face(List<Offset> vertices, Color fill) {
      final shape = Path()..addPolygon(vertices, true);
      canvas.drawPath(shape, Paint()..color = fill);
      canvas.drawPath(
        shape,
        Paint()
          ..color = colors.selected
          ..strokeWidth = 1.3
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
    }

    face([
      left,
      center,
      bottom,
      lowerLeft,
    ], Color.alphaBlend(colors.link.withValues(alpha: .28), colors.cell));
    face([center, right, lowerRight, bottom], colors.selected);
    face([top, right, center, left], colors.cell);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RouteDiePainter old) => old.colors != colors;
}

NativeSpatialLesson cubeRouteLesson(CubeRouteMode mode) {
  final dots = mode == CubeRouteMode.dots;
  const empty = (width: 3, height: 3, clues: '.........');
  final emptyPuzzle = CubeRoutePuzzle(mode, empty);
  final legalCell = dots ? 7 : 1;
  const otherCell = 3;
  final start = emptyPuzzle.start;
  final legal = emptyPuzzle.move(start, legalCell)!;
  final other = emptyPuzzle.move(start, otherCell)!;
  final top = legal.faces[CubeFace.up]!.index + 1;
  final wrongTop = other.faces[CubeFace.up]!.index + 1;
  final clues = List.filled(9, '.')
    ..[otherCell] = dots ? '1' : '${wrongTop % 6 + 1}';
  if (!dots) clues[legalCell] = '$top';
  final puzzle = CubeRoutePuzzle(mode, (
    width: 3,
    height: 3,
    clues: clues.join(),
  ));
  SpatialLessonFrame frame(
    String explanation,
    CubeRouteStep current,
    int focus,
  ) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${L.t('cubeRouteTop')} ${current.faces[CubeFace.up]!.index + 1}',
          ),
          CubeRouteField(
            puzzle: puzzle,
            current: current,
            side: (side - 42) / 3,
            focus: focus,
          ),
        ],
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(
      dots
          ? L.f('spatialCubeDotReject', {'top': '$wrongTop'})
          : L.f('spatialCubeNumberReject', {
              'top': '$wrongTop',
              'clue': clues[otherCell],
            }),
      start,
      otherCell,
    ),
    frame(
      dots
          ? L.f('spatialCubeDotAccept', {'top': '$top'})
          : L.f('spatialCubeNumberAccept', {'top': '$top'}),
      puzzle.move(start, legalCell)!,
      legalCell,
    ),
  ]);
}

class _CubeRouteScreenState extends State<CubeRouteScreen> {
  List<CubeRouteBoard> get _boards =>
      widget.mode == CubeRouteMode.dots ? markedCubeBoards : numberedCubeBoards;
  late final _ladder = LevelLadder(
    gameId: widget.mode.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _steps = <CubeRouteStep>[];
  int _index = 0;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  CubeRoutePuzzle get _puzzle => CubeRoutePuzzle(widget.mode, _boards[_index]);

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
      _steps
        ..clear()
        ..add(_puzzle.start);
      _settled = false;
    });
  }

  Future<void> _play(CubeRouteStep next) async {
    if (_puzzle.won(_steps.last)) return;
    setState(() => _steps.add(next));
    _completion.editAccepted();
    if (!_puzzle.won(next)) return;
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _steps.isNotEmpty,
    rule: widget.mode.rules,
    prepare: (level) => _start(level - 1),
    game: _game(context),
      nativeLesson: () => cubeRouteLesson(widget.mode),
  );

  GameShell _game(BuildContext context) {
    final ready = _steps.isNotEmpty;
    final won = ready && _puzzle.won(_steps.last);
    return GameShell(
      title: widget.mode.title,
      auroraTransparentField: true,
      onRules: () => showGameRules(
        context,
        title: widget.mode.title,
        ruleKey: widget.mode.ruleKey,
      ),
      hud: [
        if (ready) ...[
          HudItem(
            label: L.t('level'),
            value: '${_index + 1}/${_boards.length}',
            meaning: HudMeaning.level,
            icon: Icons.stacked_bar_chart,
          ),
          HudItem(
            label: L.t('navigatorHexCells'),
            value: '${_steps.length}/${_puzzle.board.clues.length}',
            widthSample: '88/88',
            icon: Icons.grid_on,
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
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (!ready) return const Center(child: CircularProgressIndicator());
        final puzzle = _puzzle;
        final board = puzzle.board;
        final current = _steps.last;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.min(
              82.0,
              math.min(
                (constraints.maxWidth - 24) / board.width,
                math.max(44.0, (height - 54) / board.height),
              ),
            );
            return SpatialHintedBoard(
              hint: widget.mode.hint,
              hintKey: const ValueKey('cube-route-inline-rule'),
              board: CubeRouteField(
                key: const ValueKey('cube-route-field'),
                puzzle: puzzle,
                current: current,
                side: side,
                route: [for (final step in _steps) step.cell],
                onRoll: won ? null : _play,
              ),
            );
          },
        );
      },
      auxRow: ready
          ? AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _steps.length <= 1 || won
                      ? null
                      : () => setState(() => _steps.removeLast()),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(_index),
                ),
              ],
            )
          : null,
    );
  }
}

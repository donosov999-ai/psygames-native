import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../mental_rotation/cube_faces.dart';
import '../mental_rotation/geometry.dart' as geometry;

const markedCubeRoute = '/games/cube-marked-route';
const numberedCubeRoute = '/games/cube-face-route';
const markedCubeLevelKey = 'cube_marked_route';
const numberedCubeLevelKey = 'cube_face_route';

enum CubeRouteMode {
  dots(markedCubeRoute, markedCubeLevelKey),
  faces(numberedCubeRoute, numberedCubeLevelKey);

  const CubeRouteMode(this.route, this.gameId);

  final String route;
  final String gameId;

  String get title => switch (this) {
    dots => L.t('cubeMarkedRoute'),
    faces => L.t('cubeFaceRoute'),
  };

  String get rules => switch (this) {
    dots => L.t('cubeMarkedRouteRules'),
    faces => L.t('cubeFaceRouteRules'),
  };
}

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
    this.focus,
    this.onRoll,
  });

  final CubeRoutePuzzle puzzle;
  final CubeRouteStep current;
  final double side;
  final int? focus;
  final ValueChanged<CubeRouteStep>? onRoll;

  @override
  Widget build(BuildContext context) {
    final board = puzzle.board, theme = Theme.of(context).colorScheme;
    return SizedBox(
      width: board.width * side,
      height: board.height * side,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: board.width,
          crossAxisSpacing: 3,
          mainAxisSpacing: 3,
        ),
        itemCount: board.width * board.height,
        itemBuilder: (_, cell) {
          final here = cell == current.cell;
          final visited = (current.visited & (1 << cell)) != 0;
          final next = puzzle.move(current, cell);
          final clue = board.clues[cell];
          return OutlinedButton(
            key: ValueKey('cube-route-$cell'),
            onPressed: next == null || onRoll == null
                ? null
                : () => onRoll!(next),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              disabledBackgroundColor: here
                  ? theme.primary
                  : visited
                  ? theme.secondaryContainer
                  : cell == focus
                  ? theme.tertiaryContainer
                  : theme.surface,
              backgroundColor: theme.primaryContainer,
              disabledForegroundColor: theme.onSurface,
              side: BorderSide(
                color: cell == focus
                    ? theme.tertiary
                    : next != null || cell == puzzle.end
                    ? theme.primary
                    : theme.outlineVariant,
                width: cell == focus ? 3 : 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: here
                ? Icon(
                    Icons.view_in_ar,
                    color: theme.onPrimary,
                    size: side * .5,
                  )
                : cell == puzzle.end
                ? Icon(Icons.flag_rounded, size: side * .4)
                : clue == '.'
                ? const SizedBox.shrink()
                : puzzle.mode == CubeRouteMode.dots
                ? Icon(Icons.circle, size: side * .22)
                : Text(
                    clue,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
          );
        },
      ),
    );
  }
}

NativeSpatialLesson _cubeLesson(CubeRouteMode mode) {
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
    nativeLesson: () => _cubeLesson(widget.mode),
  );

  GameShell _game(BuildContext context) {
    final ready = _steps.isNotEmpty;
    final won = ready && _puzzle.won(_steps.last);
    return GameShell(
      title: widget.mode.title,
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
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 170) / board.height,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(widget.mode.rules, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('cubeRouteTop')} ${current.faces[CubeFace.up]!.index + 1} · '
                    '${_steps.length}/${board.width * board.height}',
                  ),
                  const SizedBox(height: 6),
                  CubeRouteField(
                    puzzle: puzzle,
                    current: current,
                    side: side,
                    onRoll: _play,
                  ),
                  const SizedBox(height: 6),
                  Text('${L.t('level')} ${_index + 1}/${_boards.length}'),
                ],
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

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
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

const stoneRoute = '/games/navigator-stone-route';
const columnMazeRoute = '/games/navigator-column-maze';
const stoneLevelKey = 'navigator_stone_route';
const columnMazeLevelKey = 'navigator_column_maze';

enum CardinalRouteMode { stones, maze }

class CardinalRouteBoard {
  const CardinalRouteBoard.stones(
    this.width,
    this.height,
    this.target,
    this.stones,
  ) : caps = const [],
      walls = const {};
  const CardinalRouteBoard.maze(
    this.width,
    this.height,
    this.target,
    this.caps,
    this.walls,
  ) : stones = const {};

  final int width;
  final int height;
  final int target;
  final Set<int> stones;
  final List<int> caps;
  final Set<(int, int)> walls;

  CardinalRouteMode get mode =>
      caps.isEmpty ? CardinalRouteMode.stones : CardinalRouteMode.maze;
  int get cellCount => width * height;

  Iterable<int> get starts sync* {
    if (mode == CardinalRouteMode.stones) {
      yield 0;
      return;
    }
    for (var row = 0; row < height; row++) {
      yield row * width;
    }
  }

  bool atFinish(int cell) => mode == CardinalRouteMode.stones
      ? cell == cellCount - 1
      : cell % width == width - 1;

  int score(List<int> path) => mode == CardinalRouteMode.stones
      ? path.where(stones.contains).length
      : path.length;

  bool won(List<int> path) =>
      path.isNotEmpty && atFinish(path.last) && score(path) == target;

  bool hasWall(int from, int to) =>
      walls.contains((math.min(from, to), math.max(from, to)));

  bool canAppend(List<int> path, int cell) {
    if (cell < 0 || cell >= cellCount || path.contains(cell)) return false;
    if (path.isEmpty) return starts.contains(cell);
    final last = path.last;
    final x = cell % width;
    final y = cell ~/ width;
    if ((last % width - x).abs() + (last ~/ width - y).abs() != 1 ||
        hasWall(last, cell)) {
      return false;
    }
    if (mode == CardinalRouteMode.maze) {
      return path.where((old) => old % width == x).length < caps[x];
    }
    if (atFinish(last)) return false;
    // The two adjacent segments at a bend share a corner. Other parts of
    // the route may not approach the new cell, including diagonally.
    for (var i = 0; i < path.length - 2; i++) {
      final old = path[i];
      if ((old % width - x).abs() <= 1 && (old ~/ width - y).abs() <= 1) {
        return false;
      }
    }
    return true;
  }
}

const stoneBoards = <CardinalRouteBoard>[
  CardinalRouteBoard.stones(3, 3, 2, {1, 2, 3, 7}),
  CardinalRouteBoard.stones(3, 3, 2, {1, 2, 4, 6}),
  CardinalRouteBoard.stones(4, 3, 3, {1, 3, 4, 5, 7, 8}),
  CardinalRouteBoard.stones(4, 3, 4, {1, 4, 6, 8, 9, 10}),
  CardinalRouteBoard.stones(4, 4, 4, {2, 3, 6, 7, 9, 11, 13, 14}),
  CardinalRouteBoard.stones(4, 4, 4, {1, 3, 5, 6, 7, 8, 9, 13}),
  CardinalRouteBoard.stones(4, 4, 4, {1, 6, 7, 8, 9, 11, 13, 14}),
  CardinalRouteBoard.stones(5, 4, 5, {1, 2, 3, 6, 8, 10, 11, 15, 17, 18}),
  CardinalRouteBoard.stones(5, 4, 6, {1, 2, 5, 8, 12, 13, 15, 16, 17, 18}),
  CardinalRouteBoard.stones(5, 4, 6, {1, 2, 5, 6, 8, 9, 14, 15, 16, 18}),
];

const columnMazeBoards = <CardinalRouteBoard>[
  CardinalRouteBoard.maze(3, 3, 6, [2, 2, 3], {(1, 2), (3, 4)}),
  CardinalRouteBoard.maze(3, 3, 6, [2, 2, 3], {(3, 4), (4, 7)}),
  CardinalRouteBoard.maze(4, 3, 9, [3, 3, 2, 3], {(1, 5), (2, 6), (7, 11)}),
  CardinalRouteBoard.maze(4, 3, 10, [3, 3, 3, 3], {(0, 1), (1, 5), (4, 8)}),
  CardinalRouteBoard.maze(4, 4, 8, [2, 2, 2, 2], {(2, 3), (5, 6), (12, 13)}),
  CardinalRouteBoard.maze(4, 4, 9, [2, 4, 2, 2], {(8, 12), (10, 11), (12, 13)}),
  CardinalRouteBoard.maze(4, 4, 12, [3, 3, 4, 2], {(0, 4), (4, 8), (9, 10)}),
  CardinalRouteBoard.maze(
    5,
    4,
    14,
    [4, 2, 4, 4, 2],
    {(6, 11), (12, 13), (13, 14), (13, 18)},
  ),
  CardinalRouteBoard.maze(
    5,
    4,
    15,
    [2, 3, 4, 3, 3],
    {(1, 2), (1, 6), (12, 17), (15, 16)},
  ),
  CardinalRouteBoard.maze(
    5,
    4,
    16,
    [2, 4, 4, 2, 4],
    {(3, 4), (8, 9), (10, 15), (17, 18)},
  ),
];

class CardinalRouteScreen extends StatefulWidget {
  const CardinalRouteScreen({
    super.key,
    required this.state,
    required this.mode,
  });
  final SharedState state;
  final CardinalRouteMode mode;

  @override
  State<CardinalRouteScreen> createState() => _CardinalRouteScreenState();
}

class CardinalRouteField extends StatelessWidget {
  const CardinalRouteField({
    super.key,
    required this.board,
    required this.path,
    required this.side,
    this.legal = const {},
    this.focus,
    this.onPick,
  });

  final CardinalRouteBoard board;
  final List<int> path;
  final double side;
  final Set<int> legal;
  final int? focus;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final maze = board.mode == CardinalRouteMode.maze;
    BorderSide edge(int cell, int other) => BorderSide(
      width: board.hasWall(cell, other) ? 4 : .6,
      color: board.hasWall(cell, other) ? colors.onCell : colors.boardLine,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (maze)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var column = 0; column < board.width; column++)
                Container(
                  width: side,
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${path.where((cell) => cell % board.width == column).length}/${board.caps[column]}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.onCell,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        SizedBox(
          width: board.width * side,
          height: board.height * side,
          child: CustomPaint(
            foregroundPainter: _CardinalTrace(
              board.width,
              side,
              List.of(path),
              colors.link,
            ),
            child: GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: board.width,
              ),
              itemCount: board.cellCount,
              itemBuilder: (_, cell) {
                final order = path.indexOf(cell);
                final here = path.lastOrNull == cell;
                final active = legal.contains(cell);
                final focused = focus == cell;
                final stone = board.stones.contains(cell);
                final ink = here ? colors.onStrong : colors.onCell;
                return Material(
                  color: here
                      ? colors.selected
                      : focused
                      ? Color.lerp(colors.cell, colors.highlight, .24)!
                      : order >= 0
                      ? Color.lerp(colors.cell, colors.link, .18)!
                      : active
                      ? Color.lerp(colors.cell, colors.link, .10)!
                      : colors.cell,
                  child: InkWell(
                    key: ValueKey('cardinal-route-$cell'),
                    onTap: active && onPick != null
                        ? () => onPick!(cell)
                        : null,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: edge(cell, cell - 1),
                          right: edge(cell, cell + 1),
                          top: edge(cell, cell - board.width),
                          bottom: edge(cell, cell + board.width),
                        ),
                      ),
                      child: Center(
                        child: stone && order < 0
                            ? CustomPaint(
                                key: ValueKey('cardinal-stone-$cell'),
                                size: Size.square(side * .42),
                                painter: _StonePainter(
                                  colors.reward,
                                  colors.onCell,
                                ),
                              )
                            : order >= 0
                            ? Text(
                                '${order + 1}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: ink,
                                  fontSize: (side * .23).clamp(12.0, 24.0),
                                ),
                              )
                            : board.atFinish(cell)
                            ? Icon(
                                Icons.flag_rounded,
                                color: colors.link,
                                size: side * .34,
                              )
                            : board.starts.contains(cell)
                            ? Icon(
                                Icons.login_rounded,
                                color: colors.link,
                                size: side * .32,
                              )
                            : active
                            ? Icon(
                                Icons.circle,
                                color: colors.link,
                                size: side * .08,
                              )
                            : null,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CardinalTrace extends CustomPainter {
  const _CardinalTrace(this.width, this.side, this.path, this.color);

  final int width;
  final double side;
  final List<int> path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (side * .06).clamp(2.0, 5.0);
    Offset center(int cell) =>
        Offset((cell % width + .5) * side, (cell ~/ width + .5) * side);
    for (var i = 1; i < path.length; i++) {
      final a = center(path[i - 1]), b = center(path[i]);
      canvas.drawLine(Offset.lerp(a, b, .23)!, Offset.lerp(a, b, .77)!, paint);
    }
  }

  @override
  bool shouldRepaint(_CardinalTrace old) =>
      old.path != path ||
      old.width != width ||
      old.side != side ||
      old.color != color;
}

class _StonePainter extends CustomPainter {
  const _StonePainter(this.gold, this.ink);

  final Color gold;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    final rim = Path()
      ..addPolygon(const [
        Offset(.04, .63),
        Offset(.23, .21),
        Offset(.64, .10),
        Offset(.91, .38),
        Offset(.96, .66),
        Offset(.72, .87),
        Offset(.28, .88),
      ], true);
    canvas.drawPath(rim, Paint()..color = gold);
    canvas.drawPath(
      Path()..addPolygon(const [
        Offset(.23, .21),
        Offset(.64, .10),
        Offset(.91, .38),
        Offset(.56, .57),
        Offset(.29, .48),
      ], true),
      Paint()..color = Color.lerp(gold, Colors.white, .52)!,
    );
    canvas.drawPath(
      Path()..addPolygon(const [
        Offset(.56, .57),
        Offset(.91, .38),
        Offset(.96, .66),
        Offset(.72, .87),
        Offset(.28, .88),
      ], true),
      Paint()..color = Color.lerp(gold, Colors.black, .29)!,
    );
    canvas.drawPath(
      rim,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = .045,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StonePainter old) => old.gold != gold || old.ink != ink;
}

NativeSpatialLesson _cardinalLesson(bool maze) {
  const mazeBoard = CardinalRouteBoard.maze(3, 3, 5, [1, 2, 2], {(1, 2)});
  const stoneBoard = CardinalRouteBoard.stones(3, 3, 2, {1, 5});
  SpatialLessonFrame frame(String explanation, List<int> path, int focus) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: CardinalRouteField(
        board: maze ? mazeBoard : stoneBoard,
        path: path,
        focus: focus,
        side: (side - (maze ? 36 : 0)) / 3,
      ),
    ),
  );
  return NativeSpatialLesson(
    maze
        ? [
            frame(L.t('spatialColumnLessonWall'), [0, 1], 2),
            frame(L.t('spatialColumnLessonLimit'), [0, 1, 4], 7),
            frame(L.t('spatialColumnLessonExit'), [0, 1, 4, 5, 8], 8),
          ]
        : [
            frame(L.t('spatialStoneLessonCollect'), [0, 1], 1),
            frame(L.t('spatialStoneLessonAvoid'), [0, 1, 2, 5], 4),
            frame(L.t('spatialStoneLessonFinish'), [0, 1, 2, 5, 8], 8),
          ],
  );
}

class _CardinalRouteScreenState extends State<CardinalRouteScreen> {
  bool get _maze => widget.mode == CardinalRouteMode.maze;
  List<CardinalRouteBoard> get _boards =>
      _maze ? columnMazeBoards : stoneBoards;
  late final _ladder = LevelLadder(
    gameId: _maze ? columnMazeLevelKey : stoneLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _path = <int>[];
  int? _index;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

  CardinalRouteBoard get _board => _boards[_index!];
  bool get _won => _board.won(_path);
  String get _title =>
      L.t(_maze ? 'navigatorColumnMaze' : 'navigatorStoneRoute');
  String get _ruleKey =>
      _maze ? 'navigatorColumnMazeRules' : 'navigatorStoneRouteRules';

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

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = level;
      _path.clear();
      if (!_maze) _path.add(0);
      _settled = false;
    });
  }

  Future<void> _play(int cell) async {
    if (_won || !_board.canAppend(_path, cell)) return;
    setState(() => _path.add(cell));
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t(_ruleKey),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: () => _cardinalLesson(_maze),
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final won = ready && _won;
    final board = ready ? _board : null;
    return GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleKey: _ruleKey),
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
        if (board == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 172) / board.height,
              ),
            );
            final legal = {
              if (!won)
                for (var cell = 0; cell < board.cellCount; cell++)
                  if (board.canAppend(_path, cell)) cell,
            };
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(L.t(_ruleKey), textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_maze ? L.t('navigatorHexCells') : L.t('navigatorStoneScore')} '
                    '${board.score(_path)}/${board.target} · ${L.t('level')} ${_index! + 1}/${_boards.length}',
                  ),
                  if (!won && legal.isEmpty)
                    Text(L.t('navigatorJumpSumsDeadEnd')),
                  const SizedBox(height: 6),
                  CardinalRouteField(
                    board: board,
                    path: _path,
                    side: side,
                    legal: legal,
                    onPick: won ? null : _play,
                  ),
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
                  onPressed: won || _path.length <= (_maze ? 0 : 1)
                      ? null
                      : () => setState(() => _path.removeLast()),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(_index!),
                ),
              ],
            )
          : null,
    );
  }
}

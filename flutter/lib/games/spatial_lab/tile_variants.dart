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

const keypadRoute = '/games/spatial-keypad-swap';
const slidePipeRoute = '/games/spatial-slide-pipe';
const keypadLevelKey = 'spatial_keypad_swap';
const slidePipeLevelKey = 'spatial_slide_pipe';

enum TileVariant { keypad, pipe }

typedef TileBoard = ({
  int width,
  int height,
  int minimum,
  List<int> initial,
  List<int> goal,
});

const keypadBoards = <TileBoard>[
  (
    width: 3,
    height: 3,
    minimum: 1,
    initial: [4, 8, 9, 7, 5, 6, 1, 2, 3],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3],
  ),
  (
    width: 3,
    height: 3,
    minimum: 2,
    initial: [7, 8, 9, 4, 3, 5, 1, 2, 6],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3],
  ),
  (
    width: 3,
    height: 3,
    minimum: 3,
    initial: [4, 2, 9, 8, 5, 6, 1, 7, 3],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3],
  ),
  (
    width: 3,
    height: 3,
    minimum: 4,
    initial: [4, 8, 9, 5, 6, 3, 1, 2, 7],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3],
  ),
  (
    width: 3,
    height: 3,
    minimum: 5,
    initial: [4, 7, 9, 3, 8, 5, 1, 2, 6],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3],
  ),
  (
    width: 3,
    height: 4,
    minimum: 4,
    initial: [7, 3, 2, 4, 5, 9, 1, 8, 6, -1, 0, -1],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3, -1, 0, -1],
  ),
  (
    width: 3,
    height: 4,
    minimum: 5,
    initial: [3, 8, 9, 5, 4, 7, 1, 2, 6, -1, 0, -1],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3, -1, 0, -1],
  ),
  (
    width: 3,
    height: 4,
    minimum: 6,
    initial: [3, 8, 2, 5, 9, 4, 1, 7, 6, -1, 0, -1],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3, -1, 0, -1],
  ),
  (
    width: 3,
    height: 4,
    minimum: 7,
    initial: [5, 8, 9, 7, 2, 4, 1, 3, 6, -1, 0, -1],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3, -1, 0, -1],
  ),
  (
    width: 3,
    height: 4,
    minimum: 8,
    initial: [4, 8, 2, 3, 1, 5, 0, 7, 6, -1, 9, -1],
    goal: [7, 8, 9, 4, 5, 6, 1, 2, 3, -1, 0, -1],
  ),
];

const slidePipeBoards = <TileBoard>[
  (
    width: 3,
    height: 3,
    minimum: 1,
    initial: [2, 10, 12, 6, 10, -1, 3, 10, 9],
    goal: [],
  ),
  (
    width: 3,
    height: 3,
    minimum: 2,
    initial: [2, 10, 12, 6, 10, 9, -1, 3, 10],
    goal: [],
  ),
  (
    width: 3,
    height: 3,
    minimum: 3,
    initial: [2, -1, 12, 6, 10, 10, 3, 10, 9],
    goal: [],
  ),
  (
    width: 3,
    height: 3,
    minimum: 4,
    initial: [2, 10, 12, 3, 6, 10, -1, 10, 9],
    goal: [],
  ),
  (
    width: 3,
    height: 3,
    minimum: 5,
    initial: [2, 10, 12, 3, 6, 9, 10, -1, 10],
    goal: [],
  ),
  (
    width: 4,
    height: 3,
    minimum: 3,
    initial: [2, 10, 10, 12, 6, -1, 10, 9, 3, 10, 10, 10],
    goal: [],
  ),
  (
    width: 4,
    height: 3,
    minimum: 4,
    initial: [2, 10, 10, -1, 6, 10, 9, 12, 3, 10, 10, 10],
    goal: [],
  ),
  (
    width: 4,
    height: 3,
    minimum: 5,
    initial: [2, 10, 10, 10, 6, 10, 10, 12, 3, 10, -1, 9],
    goal: [],
  ),
  (
    width: 4,
    height: 3,
    minimum: 6,
    initial: [2, 10, 10, 10, 6, 10, 10, 12, 3, -1, 10, 9],
    goal: [],
  ),
  (
    width: 4,
    height: 3,
    minimum: 7,
    initial: [2, 10, 12, 10, 6, 10, 10, 9, 3, 10, -1, 10],
    goal: [],
  ),
];

bool tileSwapAllowed(
  TileVariant variant,
  TileBoard board,
  List<int> tiles,
  int from,
  int to,
) {
  if (from < 0 || to < 0 || from >= tiles.length || to >= tiles.length) {
    return false;
  }
  final dx = (from % board.width - to % board.width).abs();
  final dy = (from ~/ board.width - to ~/ board.width).abs();
  if (variant == TileVariant.pipe) {
    return dx + dy == 1 &&
        from != 0 &&
        to != 0 &&
        (tiles[from] == -1 || tiles[to] == -1);
  }
  final sum = tiles[from] + tiles[to];
  return math.max(dx, dy) == 1 &&
      tiles[from] >= 0 &&
      tiles[to] >= 0 &&
      sum >= 9 &&
      sum <= 11;
}

List<int> tileSwap(List<int> tiles, int from, int to) => List.of(tiles)
  ..[from] = tiles[to]
  ..[to] = tiles[from];

const _directions = [(0, -1), (1, 0), (0, 1), (-1, 0)];

Set<int> connectedSlidePipe(TileBoard board, List<int> tiles) {
  final visited = <int>{};
  var cell = 0;
  var entry = 0;
  while (visited.add(cell)) {
    final exit = tiles[cell] & ~entry;
    if (exit == 0) break;
    final direction = exit.bitLength - 1;
    final (dx, dy) = _directions[direction];
    final x = cell % board.width + dx;
    final y = cell ~/ board.width + dy;
    if (x < 0 || y < 0 || x >= board.width || y >= board.height) break;
    final next = y * board.width + x;
    entry = 1 << ((direction + 2) % 4);
    if (tiles[next] < 0 || tiles[next] & entry == 0) break;
    cell = next;
  }
  return visited;
}

bool tileVariantSolved(TileVariant variant, TileBoard board, List<int> tiles) {
  if (variant == TileVariant.pipe) {
    return connectedSlidePipe(board, tiles).length == tiles.length - 1;
  }
  for (var cell = 0; cell < tiles.length; cell++) {
    if (tiles[cell] != board.goal[cell]) return false;
  }
  return true;
}

class TileVariantScreen extends StatefulWidget {
  const TileVariantScreen({
    super.key,
    required this.state,
    required this.variant,
  });
  final SharedState state;
  final TileVariant variant;

  @override
  State<TileVariantScreen> createState() => _TileVariantScreenState();
}

class TileVariantField extends StatelessWidget {
  const TileVariantField({
    super.key,
    required this.board,
    required this.tiles,
    required this.side,
    required this.pipe,
    this.selected,
    this.onTap,
  });
  final TileBoard board;
  final List<int> tiles;
  final double side;
  final bool pipe;
  final int? selected;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final connected = pipe ? connectedSlidePipe(board, tiles) : const <int>{};
    return SizedBox(
      width: board.width * side,
      height: board.height * side,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: board.width,
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
        ),
        itemCount: tiles.length,
        itemBuilder: (_, cell) {
          final value = tiles[cell], focus = selected == cell;
          if (value < 0) {
            return pipe
                ? ColoredBox(color: colors.surfaceContainerHighest)
                : const SizedBox.shrink();
          }
          return OutlinedButton(
            key: ValueKey('tile-variant-$cell'),
            onPressed: onTap == null || pipe && cell == 0
                ? null
                : () => onTap!(cell),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: focus ? colors.primaryContainer : colors.surface,
              disabledBackgroundColor: focus
                  ? colors.tertiaryContainer
                  : colors.surfaceContainerHighest,
              disabledForegroundColor: colors.onSurface,
              side: focus ? BorderSide(color: colors.tertiary, width: 3) : null,
            ),
            child: pipe
                ? SizedBox.expand(
                    child: CustomPaint(
                      painter: _PipePainter(
                        value,
                        connected.contains(cell)
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      child: cell == 0 ? const Center(child: Text('A')) : null,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$value', style: theme.textTheme.titleLarge),
                      Text(
                        '${board.goal[cell]}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

NativeSpatialLesson _tileLesson(bool pipe) {
  const pipes = (
    width: 2,
    height: 2,
    minimum: 1,
    initial: [2, 12, 1, -1],
    goal: <int>[],
  );
  const keypad = (
    width: 2,
    height: 2,
    minimum: 1,
    initial: [4, 6, 2, 7],
    goal: [6, 4, 2, 7],
  );
  final board = pipe ? pipes : keypad;
  SpatialLessonFrame frame(String text, List<int> values, int focus) => (
    explanation: text,
    field: (_, side) => Center(
      child: TileVariantField(
        board: board,
        tiles: values,
        side: side * .42,
        pipe: pipe,
        selected: focus,
      ),
    ),
  );
  return NativeSpatialLesson(
    pipe
        ? [
            frame(L.t('spatialPipeLessonGap'), board.initial, 2),
            frame(
              L.t('spatialPipeLessonConnect'),
              tileSwap(board.initial, 3, 2),
              3,
            ),
          ]
        : [
            frame(L.t('spatialKeypadLessonSum'), board.initial, 0),
            frame(
              L.t('spatialKeypadLessonTargets'),
              tileSwap(board.initial, 0, 1),
              1,
            ),
          ],
  );
}

class _TileVariantScreenState extends State<TileVariantScreen> {
  bool get _pipe => widget.variant == TileVariant.pipe;
  List<TileBoard> get _boards => _pipe ? slidePipeBoards : keypadBoards;
  late final _ladder = LevelLadder(
    gameId: _pipe ? slidePipeLevelKey : keypadLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _history = <List<int>>[];
  late List<int> _tiles;
  int? _index;
  int? _selected;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  TileBoard get _board => _boards[_index!];
  bool get _won => tileVariantSolved(widget.variant, _board, _tiles);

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

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = level;
      _tiles = _board.initial;
      _history.clear();
      _selected = null;
      _settled = false;
    });
  }

  Future<void> _pick(int cell) async {
    if (_won || _tiles[cell] < 0) return;
    final from = _pipe ? _tiles.indexOf(-1) : _selected;
    final swap =
        from != null &&
        tileSwapAllowed(widget.variant, _board, _tiles, from, cell);
    setState(() {
      _selected = !_pipe && !swap && from != cell ? cell : null;
      if (swap) {
        _history.add(_tiles);
        _tiles = tileSwap(_tiles, from, cell);
        _completion.editAccepted();
      }
    });
    if (!_won) return;
    await _completion.saveInlineWin(
      stars: _history.length == _board.minimum
          ? 3
          : _history.length <= _board.minimum + 2
          ? 2
          : 1,
    );
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _pipe ? L.t('spatialSlidePipeRules') : L.t('spatialKeypadSwapRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: () => _tileLesson(_pipe),
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final won = ready && _won;
    return GameShell(
      title: _pipe ? L.t('spatialSlidePipe') : L.t('spatialKeypadSwap'),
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
        final board = _board;
        final connected = _pipe
            ? connectedSlidePipe(board, _tiles)
            : const <int>{};
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 150) / board.height,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      _pipe
                          ? L.t('spatialSlidePipeRules')
                          : L.t('spatialKeypadSwapRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${_index! + 1}/${_boards.length} · '
                    '${L.t('trafficJamMoves')} ${_history.length}/${board.minimum}',
                  ),
                  if (_pipe)
                    Text(
                      '${L.t('navigatorHexCells')} ${connected.length}/${board.initial.length - 1}',
                    ),
                  const SizedBox(height: 6),
                  TileVariantField(
                    board: board,
                    tiles: _tiles,
                    side: side,
                    pipe: _pipe,
                    selected: _selected,
                    onTap: won ? null : _pick,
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
                  onPressed: won || _history.isEmpty
                      ? null
                      : () => setState(() {
                          _tiles = _history.removeLast();
                          _selected = null;
                        }),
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

class _PipePainter extends CustomPainter {
  const _PipePainter(this.ports, this.color);
  final int ports;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.shortestSide * .15;
    final edges = [
      Offset(center.dx, 0),
      Offset(size.width, center.dy),
      Offset(center.dx, size.height),
      Offset(0, center.dy),
    ];
    for (var i = 0; i < edges.length; i++) {
      if (ports & (1 << i) != 0) canvas.drawLine(center, edges[i], paint);
    }
    canvas.drawCircle(center, paint.strokeWidth / 2, paint);
  }

  @override
  bool shouldRepaint(_PipePainter old) =>
      old.color != color || old.ports != ports;
}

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
import '../spatial_hub/hinted_board.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';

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
    this.rejected,
    this.onTap,
  });
  final TileBoard board;
  final List<int> tiles;
  final double side;
  final bool pipe;
  final int? selected;
  final int? rejected;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final connected = pipe ? connectedSlidePipe(board, tiles) : const <int>{};
    final gap = pipe ? tiles.indexOf(-1) : -1;
    return SizedBox(
      width: board.width * side,
      height: board.height * side,
      child: Directionality(
        textDirection: pipe ? TextDirection.ltr : Directionality.of(context),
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
                  ? Container(
                      key: ValueKey('slide-pipe-gap-$cell'),
                      margin: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        color: colors.cellAlt,
                        border: Border.all(color: colors.boardLine, width: 2),
                      ),
                    )
                  : const SizedBox.shrink();
            }
            if (!pipe) {
              final target = board.goal[cell];
              final matched = value == target;
              final wrong = rejected == cell;
              final ink = wrong
                  ? colors.wrongInk
                  : focus
                  ? colors.onStrong
                  : colors.onCell;
              final fill = wrong
                  ? colors.wrongFill
                  : focus
                  ? colors.selected
                  : matched
                  ? colors.cell
                  : colors.cellAlt;
              return OutlinedButton(
                key: ValueKey('tile-variant-$cell'),
                onPressed: onTap == null ? null : () => onTap!(cell),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  backgroundColor: fill,
                  disabledBackgroundColor: fill,
                  foregroundColor: ink,
                  disabledForegroundColor: ink,
                  side: BorderSide(
                    color: wrong
                        ? colors.wrong
                        : focus || !matched
                        ? colors.selected
                        : colors.boardLine,
                    width: focus || wrong ? 2 : 1,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color.lerp(fill, colors.cell, .22)!, fill],
                        ),
                      ),
                    ),
                    Center(
                      child: FittedBox(
                        child: Text(
                          '$value',
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            fontSize: (side * .40).clamp(15, 31).toDouble(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 5,
                      child: Semantics(
                        label: '${L.t('goalLabel')}: $target',
                        excludeSemantics: true,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: focus ? colors.onStrong : colors.cellAlt,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '$target',
                              style: TextStyle(
                                color: focus
                                    ? colors.selected
                                    : colors.notesInk,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (wrong)
                      Positioned(
                        left: 5,
                        bottom: 5,
                        child: Icon(Icons.block, size: 14, color: ink),
                      ),
                  ],
                ),
              );
            }
            final wet = connected.contains(cell);
            final wrong = rejected == cell;
            final movable = tileSwapAllowed(
              TileVariant.pipe,
              board,
              tiles,
              cell,
              gap,
            );
            final slideIcon =
                gap == cell + 1 && gap ~/ board.width == cell ~/ board.width
                ? Icons.arrow_forward_rounded
                : gap == cell - 1 && gap ~/ board.width == cell ~/ board.width
                ? Icons.arrow_back_rounded
                : gap > cell
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded;
            final shape = RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(
                color: wrong
                    ? colors.wrong
                    : movable || focus || cell == 0
                    ? colors.link
                    : colors.boardLine,
                width: wrong || movable || focus || cell == 0 ? 2 : 1,
              ),
            );
            final fill = wrong
                ? colors.wrongFill
                : wet
                ? Color.lerp(colors.cell, colors.link, .12)
                : colors.cell;
            return Material(
              color: fill,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('tile-variant-$cell'),
                customBorder: shape,
                onTap: onTap == null || cell == 0 ? null : () => onTap!(cell),
                child: CustomPaint(
                  key: ValueKey('slide-pipe-channel-$cell'),
                  painter: _PipePainter(
                    value,
                    wall: Color.lerp(colors.boardLine, colors.notesInk, .68)!,
                    inside: colors.cellAlt,
                    water: wet ? colors.link : null,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      if (cell == 0)
                        Center(
                          child: Container(
                            width: side * .37,
                            height: side * .37,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors.cell,
                              shape: BoxShape.circle,
                              border: Border.all(color: colors.link, width: 2),
                            ),
                            child: Text(
                              'A',
                              style: TextStyle(
                                color: colors.onCell,
                                fontSize: (side * .20).clamp(10, 20).toDouble(),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      if (wrong || movable && onTap != null)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Icon(
                            wrong ? Icons.block : slideIcon,
                            key: ValueKey('slide-pipe-slide-$cell'),
                            color: wrong ? colors.wrongInk : colors.onCell,
                            size: (side * .20).clamp(12, 18).toDouble(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CalculatorAndPhone extends StatelessWidget {
  const _CalculatorAndPhone({required this.board, required this.child});

  final TileBoard board;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final roles = GamePlaySurface.boardOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        color: roles.cellAlt,
        border: Border.all(color: roles.boardLineStrong),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(roles.cell, roles.correct, .19),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: roles.boardLine),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.phone_android_rounded,
                      color: roles.onCell,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: roles.onCell,
                      size: 15,
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.calculate_outlined,
                      color: roles.onCell,
                      size: 23,
                    ),
                    const SizedBox(width: 4),
                    Semantics(
                      label: L.t('goalLabel'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var row = 0; row < board.height; row++)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              textDirection: TextDirection.ltr,
                              children: [
                                for (var col = 0; col < board.width; col++)
                                  SizedBox(
                                    width: 14,
                                    child: Text(
                                      switch (board.goal[row * board.width +
                                          col]) {
                                        final value when value >= 0 => '$value',
                                        _ => '',
                                      },
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: roles.onCell,
                                        fontSize: 12,
                                        height: 1.10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            child,
          ],
        ),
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
  int? _rejected;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: _pipe,
  );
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
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = level;
      _tiles = _board.initial;
      _history.clear();
      _selected = null;
      _rejected = null;
      _settled = false;
    });
  }

  Future<void> _pick(int cell) async {
    if (_won || _tiles[cell] < 0 || (_pipe && cell == 0)) return;
    final from = _pipe ? _tiles.indexOf(-1) : _selected;
    final swap =
        from != null &&
        tileSwapAllowed(widget.variant, _board, _tiles, from, cell);
    setState(() {
      _rejected = from != null && from != cell && !swap ? cell : null;
      _selected = !_pipe && _rejected != null
          ? from
          : !_pipe && from == null
          ? cell
          : null;
      if (swap) {
        _history.add(_tiles);
        _tiles = tileSwap(_tiles, from, cell);
      }
    });
    if (_pipe && !swap) {
      await _completion.rejectBoard();
      return;
    }
    if (!_won) {
      if (swap || _pipe) _completion.editAccepted();
      return;
    }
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
    route: _pipe ? slidePipeRoute : keypadRoute,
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
    final title = _pipe ? L.t('spatialSlidePipe') : L.t('spatialKeypadSwap');
    final connected = _pipe && ready
        ? connectedSlidePipe(_board, _tiles)
        : const <int>{};
    return GameShell(
      title: title,
      auroraTransparentField: true,
      onRules: () => showGameRules(
        context,
        title: title,
        ruleKey: _pipe ? 'spatialSlidePipeRules' : 'spatialKeypadSwapRules',
      ),
      hud: [
        if (ready) ...[
          spatialLevelHud(_index!, _boards.length),
          if (_pipe)
            HudItem(
              key: const ValueKey('slide-pipe-wet'),
              label: L.t('puzzlesNet'),
              value: '${connected.length}/${_board.initial.length - 1}',
              widthSample: '88/88',
              icon: Icons.water_drop_outlined,
            ),
          HudItem(
            label: L.t('trafficJamMoves'),
            value: '${_history.length}/${_board.minimum}',
            widthSample: _pipe ? '88/8' : '888/88',
            icon: Icons.swap_horiz,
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
        final board = _board;
        if (!_pipe) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final side = math.max(
                0.0,
                math.min(
                  82.0,
                  math.min(
                    (constraints.maxWidth - 28) / board.width,
                    (height - 155) / board.height,
                  ),
                ),
              );
              if (side < 5) return const SizedBox.shrink();
              return SpatialHintedBoard(
                hint: L.t('spatialKeypadSwapHint'),
                hintKey: const ValueKey('keypad-inline-rule'),
                board: _CalculatorAndPhone(
                  board: board,
                  child: TileVariantField(
                    key: const ValueKey('keypad-field'),
                    board: board,
                    tiles: _tiles,
                    side: side,
                    pipe: false,
                    selected: _selected,
                    rejected: _rejected,
                    onTap: won ? null : _pick,
                  ),
                ),
              );
            },
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 24) / board.width,
                (height - 92) / board.height,
              ),
            );
            if (side <= 0) return const SizedBox.shrink();
            return SpatialHintedBoard(
              hint: L.t('spatialSlidePipeRules'),
              hintKey: const ValueKey('slide-pipe-cue'),
              board: TileVariantField(
                key: const ValueKey('slide-pipe-field'),
                board: board,
                tiles: _tiles,
                side: side,
                pipe: true,
                rejected: _rejected,
                onTap: won ? null : _pick,
              ),
            );
          },
        );
      },
      auxRow: ready
          ? AuxBar(
              children: [
                AuxAction(
                  key: _pipe ? const ValueKey('slide-pipe-undo') : null,
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: won || _history.isEmpty
                      ? null
                      : () {
                          setState(() {
                            _tiles = _history.removeLast();
                            _selected = null;
                            _rejected = null;
                          });
                          if (_pipe) _completion.editAccepted();
                        },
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
  const _PipePainter(
    this.ports, {
    required this.wall,
    required this.inside,
    required this.water,
  });
  final int ports;
  final Color wall;
  final Color inside;
  final Color? water;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final span = size.shortestSide;
    final edges = [
      Offset(center.dx, 0),
      Offset(size.width, center.dy),
      Offset(center.dx, size.height),
      Offset(0, center.dy),
    ];
    final opened = [
      for (var i = 0; i < edges.length; i++)
        if (ports & (1 << i) != 0) edges[i],
    ];
    final body = Path()..moveTo(opened.first.dx, opened.first.dy);
    body.lineTo(center.dx, center.dy);
    if (opened.length > 1) body.lineTo(opened.last.dx, opened.last.dy);
    void coat(Color ink, double width) {
      canvas.drawPath(
        body,
        Paint()
          ..color = ink
          ..strokeWidth = span * width
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }

    coat(wall, .285);
    coat(inside, .225);
    final flow = water;
    if (flow != null) {
      coat(flow.withValues(alpha: .48), .20);
      coat(flow, .137);
      coat(Color.lerp(flow, inside, .56)!, .041);
    }
    for (final opening in opened) {
      final vector = opening - center;
      final axis = vector / vector.distance;
      final normal = Offset(-axis.dy, axis.dx);
      final fitting = opening - axis * (span * .043);
      final rim = Paint()
        ..color = wall
        ..strokeWidth = span * .036
        ..strokeCap = StrokeCap.round;
      for (final sign in [-1, 1]) {
        canvas.drawLine(
          fitting + normal * (sign * span * .10),
          fitting + normal * (sign * span * .154),
          rim,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PipePainter old) =>
      old.wall != wall ||
      old.inside != inside ||
      old.water != water ||
      old.ports != ports;
}

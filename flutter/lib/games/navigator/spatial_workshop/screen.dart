import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/aux_action.dart';
import '../../../shell/game_clock.dart';
import '../../../shell/game_rules.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../../shell/lesson.dart';
import '../../../shell/level_ladder.dart';
import '../../../shell/shared_level_store.dart';
import '../../../shell/shared_state.dart';
import '../../diogen/board_completion.dart';
import '../../spatial_hub/course.dart';
import '../../spatial_hub/native_lesson.dart';
import 'model.dart';

class WorkshopScreen extends StatefulWidget {
  const WorkshopScreen({super.key, required this.state, required this.mode});

  final SharedState state;
  final WorkshopMode mode;

  @override
  State<WorkshopScreen> createState() => _WorkshopScreenState();
}

class _WorkshopScreenState extends State<WorkshopScreen> {
  List<WorkshopPuzzle> get _boards => workshopBoards[widget.mode]!;
  late final _ladder = LevelLadder(
    gameId: widget.mode.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  int? _index;
  int? _rejected;
  var _actions = <int>[];
  var _won = false;
  var _settled = false;
  var _attempt = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _attempt++;
      _actions = [];
      _rejected = null;
      _won = false;
      _settled = false;
    });
  }

  Future<void> _pick(int action) async {
    if (_won) return;
    final board = _boards[_index!];
    if (board.play(_actions).failed &&
        (board is MovingTarget || board is Rollers || board is TurningFloor)) {
      return;
    }
    final next =
        board is BeaconField ||
            board is ShapePair ||
            (board is ArchivePuzzle && board.singleAnswer)
        ? [action]
        : [..._actions, action];
    final move = board.play(next);
    setState(() {
      if (move.legal) _actions = next;
      _won = move.legal && move.won;
      _rejected = !move.legal || move.failed ? action : null;
    });
    if (!_won) {
      if (!move.legal || move.failed) {
        await _completion.rejectBoard();
      } else {
        _completion.editAccepted();
      }
      return;
    }
    final attempt = _actions;
    await _completion.saveInlineWin(stars: 3);
    if (mounted && identical(_actions, attempt)) {
      setState(() => _settled = true);
    }
  }

  NativeSpatialLesson _lesson() {
    final board = _boards.first;
    final example = board.solution;
    return NativeSpatialLesson([
      for (final count in {0, 1, example.length})
        (
          explanation: count == example.length
              ? "${L.t('spatialLabSolved')} ${L.t(widget.mode.rulesKey)}"
              : L.t(widget.mode.rulesKey),
          field: (_, side) => SizedBox(
            height: side,
            child: _WorkshopField(
              board: board,
              actions: example.take(count).toList(growable: false),
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final title = L.t(mode.key);
    final ready = _index != null;
    return SpatialCourse(
      route: mode.route,
      ladder: _ladder,
      ready: ready,
      rule: L.t(mode.rulesKey),
      prepare: (level) => _start(level - 1),
      nativeLesson: _lesson,
      levelPreview: (level) => WorkshopPreview(mode: mode, level: level),
      game: GameShell(
        title: title,
        onRules: () =>
            showGameRules(context, title: title, ruleKey: mode.rulesKey),
        levelMap: SpatialCourse.personal,
        playLevel: SpatialCourse.personal
            ? (level) => SpatialCourse.play(
                context,
                _ladder,
                level,
                (n) => _start(n - 1),
              )
            : null,
        hud: ready
            ? [
                HudItem(
                  label: L.t('level'),
                  value: '${_index! + 1}/${_boards.length}',
                  icon: Icons.flag_outlined,
                ),
              ]
            : const [],
        field: (_, height) => ready
            ? _WorkshopField(
                key: const Key('spatial-workshop-board'),
                playing: true,
                attempt: _attempt,
                board: _boards[_index!],
                actions: _actions,
                rejected: _rejected,
                onPick: _won ? null : (action) => unawaited(_pick(action)),
              )
            : const Center(child: CircularProgressIndicator()),
        toolbar: _settled
            ? _completion.inlineResult(
                context,
                playNext: () => _start(_ladder.level - 1),
              )
            : null,
        auxRow: ready
            ? AuxBar(
                children: [
                  AuxAction(
                    icon: Icons.undo,
                    label: L.t('btn_undo'),
                    onPressed: _won || _actions.isEmpty
                        ? null
                        : () {
                            _completion.editAccepted();
                            setState(() {
                              _actions.removeLast();
                              _rejected = null;
                            });
                          },
                  ),
                  AuxAction(
                    inPause: true,
                    icon: Icons.refresh,
                    label: L.t('restart'),
                    onPressed: _won && !_settled ? null : () => _start(_index!),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

class WorkshopPreview extends StatelessWidget {
  const WorkshopPreview({super.key, required this.mode, this.level = 1});
  final WorkshopMode mode;
  final int level;

  @override
  Widget build(BuildContext context) {
    final boards = workshopBoards[mode]!;
    return SizedBox(
      height: 176,
      child: _WorkshopField(
        board: boards[(level - 1).clamp(0, boards.length - 1)],
      ),
    );
  }
}

class _WorkshopField extends StatelessWidget {
  const _WorkshopField({
    super.key,
    required this.board,
    this.actions = const [],
    this.rejected,
    this.onPick,
    this.playing = false,
    this.attempt = 0,
  });

  final WorkshopPuzzle board;
  final List<int> actions;
  final int? rejected;
  final ValueChanged<int>? onPick;
  final bool playing;
  final int attempt;

  @override
  Widget build(BuildContext context) {
    final state = board.play(actions);
    final puzzle = board;
    if (puzzle is ArchivePuzzle) {
      return _archiveField(context, puzzle, state);
    }
    if (puzzle is ToggleBoard) {
      return _toggle(context, puzzle, state.cells);
    }
    if (puzzle is PictureAssembly) {
      return _assembly(context, puzzle, state);
    }
    if (puzzle is StrokeArrangement) {
      return _strokes(context, puzzle, state.cells);
    }
    final target = board.target;
    final active =
        !state.failed ||
        board is BeaconField ||
        board is ShapeMasks ||
        board is Overpaint ||
        board is ShapePair;
    return Column(
      children: [
        if (target != null)
          Semantics(
            label: L.t('workshopTarget'),
            child: SizedBox(
              height: 64,
              width: 90,
              child: _grid(context, target),
            ),
          ),
        Expanded(
          child: Center(
            child: switch (board) {
              final Rollers puzzle => _rollers(context, puzzle, state.cells),
              final MovingTarget puzzle => _seeker(context, puzzle, state.won),
              final BeaconField puzzle => _grid(
                context,
                state.cells,
                beacons: puzzle,
              ),
              _ => _grid(context, state.cells),
            },
          ),
        ),
        if (playing && board is! BeaconField && board is! MovingTarget)
          _controls(context, enabled: active),
      ],
    );
  }

  Widget _archiveField(
    BuildContext context,
    ArchivePuzzle puzzle,
    WorkshopMove state,
  ) {
    final palette = GamePlaySurface.boardOf(context);
    final buttons = puzzle.buttons;
    final perRow = buttons.length <= 5 ? buttons.length : 5;
    final diagram = puzzle.diagram(state);
    Widget chip(String label) => Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: label == '·' ? palette.cell : palette.clueFill,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(color: palette.onCell, fontSize: 17),
      ),
    );
    Widget diagramView() {
      if (puzzle is TreeGrowth) {
        return Center(
          child: AspectRatio(
            aspectRatio: 1.35,
            child: CustomPaint(painter: _GrowthPainter(puzzle, palette)),
          ),
        );
      }
      if (puzzle is TraceLayers) {
        return Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.6,
                  child: CustomPaint(
                    painter: _CrossingsPainter(
                      puzzle.crossings,
                      puzzle.buttons,
                      palette,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (final label in diagram.last) chip(label)],
            ),
          ],
        );
      }
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final row in diagram)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final token in row) chip(token)],
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(child: diagramView()),
        if (!playing && puzzle.singleAnswer && state.cells.isNotEmpty)
          chip(buttons[state.cells.single]),
        if (playing)
          for (var start = 0; start < buttons.length; start += perRow)
            Row(
              children: [
                for (var i = start; i < start + perRow; i++)
                  Expanded(
                    child: i >= buttons.length
                        ? const SizedBox()
                        : _button(
                            context,
                            i,
                            FittedBox(child: Text(buttons[i])),
                            true,
                          ),
                  ),
              ],
            ),
      ],
    );
  }

  Widget _toggle(BuildContext context, ToggleBoard puzzle, List<int> cells) {
    final initial = puzzle is PixelStages ? puzzle.draw(puzzle.initial) : null;
    final clues = puzzle is SquareCounts ? puzzle.hint : null;
    Widget cell(int index) => Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: _color(GamePlaySurface.boardOf(context), cells[index]),
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          key: ValueKey('workshop-action-$index'),
          onTap: onPick == null ? null : () => onPick!(index),
          child: Center(
            child: Icon(
              cells[index] == 1 ? Icons.square : Icons.square_outlined,
              size: 16,
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        if (initial != null)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 72, height: 72, child: _grid(context, initial)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text('→  ${(puzzle as PixelStages).steps}'),
              ),
            ],
          ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Column(
                children: [
                  if (clues != null)
                    Row(
                      children: [
                        const Expanded(child: SizedBox()),
                        for (var x = 0; x < puzzle.width; x++)
                          Expanded(
                            child: Center(
                              child: Text('${clues[puzzle.height + x]}'),
                            ),
                          ),
                      ],
                    ),
                  for (var y = 0; y < puzzle.height; y++)
                    Expanded(
                      child: Row(
                        children: [
                          if (clues != null)
                            Expanded(child: Center(child: Text('${clues[y]}'))),
                          for (var x = 0; x < puzzle.width; x++)
                            Expanded(child: cell(y * puzzle.width + x)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (clues != null)
          Text('↘ ${clues[clues.length - 2]}    ↙ ${clues.last}'),
      ],
    );
  }

  Widget _strokes(
    BuildContext context,
    StrokeArrangement puzzle,
    List<int> cells,
  ) {
    final palette = GamePlaySurface.boardOf(context);
    final colors = [palette.inkPlaced, palette.correct, palette.link];
    final poses = [
      for (var i = 0; i < cells.length; i += 3)
        (x: cells[i], y: cells[i + 1], quarter: cells[i + 2]),
    ];
    return Column(
      children: [
        SizedBox(
          width: 74,
          height: 74,
          child: CustomPaint(
            painter: _StrokesPainter(
              puzzle,
              puzzle.goalPoses,
              colors,
              palette.boardLine,
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: CustomPaint(
                painter: _StrokesPainter(
                  puzzle,
                  poses,
                  colors,
                  palette.boardLine,
                ),
              ),
            ),
          ),
        ),
        if (playing)
          for (var group = 0; group < puzzle.groups.length; group++)
            Row(
              children: [
                for (var op = 0; op < 5; op++)
                  Expanded(
                    child: _button(
                      context,
                      group * 5 + op,
                      Icon(
                        const [
                          Icons.arrow_upward,
                          Icons.arrow_forward,
                          Icons.arrow_downward,
                          Icons.arrow_back,
                          Icons.rotate_right,
                        ][op],
                        color: colors[group],
                      ),
                      true,
                    ),
                  ),
              ],
            ),
      ],
    );
  }

  Widget _assembly(
    BuildContext context,
    PictureAssembly puzzle,
    WorkshopMove state,
  ) {
    final palette = GamePlaySurface.boardOf(context);
    final placed = state.cells
        .take(puzzle.count)
        .where((cell) => cell >= 0)
        .toSet();
    final selected = state.cells.last;
    Widget piece(int face, {bool whole = false}) => CustomPaint(
      painter: _PicturePainter(puzzle, face, palette, whole: whole),
      child: const SizedBox.expand(),
    );
    Widget tile(int index, bool tray) {
      final face = tray ? puzzle.tray[index] : state.cells[index];
      final action = tray ? index : puzzle.count + index;
      final gone = tray && placed.contains(face);
      final active = tray && index == selected;
      return Padding(
        padding: EdgeInsets.all(tray ? 2 : 0),
        child: Material(
          color: rejected == action
              ? palette.wrongFill
              : active
              ? palette.selectionFill
              : palette.cellAlt,
          child: InkWell(
            key: ValueKey('workshop-action-$action'),
            onTap: onPick == null || gone ? null : () => onPick!(action),
            child: Padding(
              padding: EdgeInsets.all(tray ? 4 : 1),
              child: face < 0 || gone ? const SizedBox.expand() : piece(face),
            ),
          ),
        ),
      );
    }

    Widget grid({required bool tray}) => AspectRatio(
      aspectRatio: 1,
      child: Column(
        children: [
          for (var row = 0; row < puzzle.height; row++)
            Expanded(
              child: Row(
                children: [
                  for (var column = 0; column < puzzle.width; column++)
                    Expanded(child: tile(row * puzzle.width + column, tray)),
                ],
              ),
            ),
        ],
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(width: 56, height: 56, child: piece(0, whole: true)),
            if (playing) ...[
              const SizedBox(width: 12),
              _AssemblyClock(key: ValueKey(attempt), finished: state.won),
            ],
          ],
        ),
        Expanded(child: Center(child: grid(tray: false))),
        if (playing) Expanded(child: Center(child: grid(tray: true))),
      ],
    );
  }

  Color _color(GameColors colors, int value) => switch (value) {
    1 => colors.selectionFill,
    2 => colors.goalFill,
    3 => colors.clueFill,
    _ => colors.cell,
  };

  Widget _grid(BuildContext context, List<int> cells, {BeaconField? beacons}) {
    final colors = GamePlaySurface.boardOf(context);
    return AspectRatio(
      aspectRatio: board.width / board.height,
      child: Column(
        children: [
          for (var y = 0; y < board.height; y++)
            Expanded(
              child: Row(
                children: [
                  for (var x = 0; x < board.width; x++)
                    Expanded(
                      child: _tile(
                        context,
                        colors,
                        y * board.width + x,
                        cells,
                        beacons,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    GameColors colors,
    int index,
    List<int> cells,
    BeaconField? beacons,
  ) {
    final mark = beacons?.beacons
        .where((beacon) => beacon.cell == index)
        .firstOrNull;
    final cell = cells[index];
    final color = rejected == index && beacons != null
        ? colors.wrongFill
        : _color(colors, cell);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: beacons == null ? null : ValueKey('workshop-action-$index'),
          onTap:
              beacons == null ||
                  onPick == null ||
                  beacons.islands.contains(index)
              ? null
              : () => onPick!(index),
          child: Center(
            child: FittedBox(
              child: mark == null
                  ? cell == 3 && beacons != null
                        ? const Icon(Icons.place)
                        : const SizedBox()
                  : Text(
                      '${mark.visible ? '✓' : '×'}${mark.range}',
                      style: TextStyle(
                        color: colors.onCell,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(BuildContext context, {required bool enabled}) {
    final puzzle = board;
    final colors = GamePlaySurface.boardOf(context);
    if (puzzle is ShapeMasks) {
      return Row(
        children: [
          for (final (i, mask) in puzzle.pieces.indexed)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: _grid(context, [
                      for (
                        var cell = 0;
                        cell < puzzle.width * puzzle.height;
                        cell++
                      )
                        if (mask.contains(cell)) 1 else 0,
                    ]),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _button(
                          context,
                          i * 2,
                          const Icon(Icons.add),
                          enabled,
                        ),
                      ),
                      Expanded(
                        child: _button(
                          context,
                          i * 2 + 1,
                          const Icon(Icons.remove),
                          enabled,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      );
    }
    if (puzzle is ShapePair) {
      return Column(
        children: [
          Text(
            puzzle.allowMirror
                ? L.t('workshopMirrorAllowed')
                : L.t('workshopTurnOnly'),
          ),
          Row(
            children: [
              Expanded(
                child: _button(context, 0, const Icon(Icons.check), enabled),
              ),
              Expanded(
                child: _button(context, 1, const Icon(Icons.close), enabled),
              ),
            ],
          ),
        ],
      );
    }
    if (puzzle is TurningFloor) {
      return Column(
        children: [
          Text(
            '${actions.length}/${puzzle.sequence.length}   ${actions.length.isEven ? '↻' : '↺'}',
          ),
          Row(
            children: [
              for (var color = 0; color < puzzle.choices; color++)
                Expanded(
                  child: _button(
                    context,
                    color,
                    Icon(
                      Icons.square_rounded,
                      color: _color(colors, color + 1),
                    ),
                    enabled,
                  ),
                ),
            ],
          ),
        ],
      );
    }
    if (puzzle is Overpaint) {
      return Column(
        children: [
          Row(
            children: [
              for (var y = 0; y < puzzle.height; y++)
                Expanded(
                  child: _button(
                    context,
                    y,
                    Text('→ ${y + 1}', style: TextStyle(color: colors.onCell)),
                    enabled,
                    fill: colors.selectionFill,
                  ),
                ),
            ],
          ),
          Row(
            children: [
              for (var x = 0; x < puzzle.width; x++)
                Expanded(
                  child: _button(
                    context,
                    puzzle.height + x,
                    Text('↓ ${x + 1}', style: TextStyle(color: colors.onCell)),
                    enabled,
                    fill: colors.goalFill,
                  ),
                ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: _button(context, 0, const Icon(Icons.rotate_right), enabled),
        ),
        Expanded(
          child: _button(context, 1, const Icon(Icons.rotate_left), enabled),
        ),
      ],
    );
  }

  Widget _seeker(BuildContext context, MovingTarget puzzle, bool won) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < puzzle.width; i++)
              Expanded(
                child: _button(
                  context,
                  i,
                  Text('${i + 1}'),
                  actions.length < puzzle.solution.length && !won,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('${actions.length}/${puzzle.solution.length}'),
        SizedBox(
          height: 24,
          child: Text(actions.map((i) => i + 1).join(' · ')),
        ),
      ],
    );
  }

  Widget _button(
    BuildContext context,
    int index,
    Widget child,
    bool enabled, {
    Color? fill,
  }) {
    final colors = GamePlaySurface.boardOf(context);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: FilledButton.tonal(
        key: ValueKey('workshop-action-$index'),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: rejected == index ? colors.wrongFill : fill,
        ),
        onPressed: !enabled || onPick == null ? null : () => onPick!(index),
        child: child,
      ),
    );
  }

  Widget _rollers(BuildContext context, Rollers puzzle, List<int> state) =>
      AspectRatio(
        aspectRatio: 1.25,
        child: CustomPaint(
          painter: _RollerPainter(
            puzzle,
            state[0],
            state[1],
            GamePlaySurface.boardOf(context),
          ),
        ),
      );
}

class _RollerPainter extends CustomPainter {
  const _RollerPainter(this.puzzle, this.ball, this.phase, this.colors);
  final Rollers puzzle;
  final int ball, phase;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 12;
    final positions = {
      0: Offset(size.width * 0.5, size.height * 0.16),
      3: Offset(size.width * 0.32, size.height * 0.48),
      4: Offset(size.width * 0.68, size.height * 0.48),
      6: Offset(size.width * 0.17, size.height * 0.82),
      7: Offset(size.width * 0.5, size.height * 0.82),
      8: Offset(size.width * 0.83, size.height * 0.82),
    };
    final paint = Paint()
      ..strokeWidth = 2
      ..color = colors.boardLineStrong;
    for (final socket in puzzle.sockets) {
      canvas.drawLine(positions[socket.from]!, positions[socket.to]!, paint);
    }
    final visible = {
      0,
      ...puzzle.buckets,
      for (final socket in puzzle.sockets) socket.from,
    };
    for (final index in visible) {
      final at = positions[index]!;
      if (puzzle.buckets.contains(index)) {
        paint.color = index == puzzle.exit ? colors.correct : colors.cellAlt;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: at,
              width: radius * 2,
              height: radius * 1.45,
            ),
            const Radius.circular(5),
          ),
          paint,
        );
        if (index == puzzle.exit) {
          paint.color = colors.onStrong;
          canvas.drawCircle(at, radius * 0.24, paint);
        }
      } else {
        paint.color = colors.selectionFill;
        canvas.drawCircle(at, radius, paint);
        final angle = (puzzle.slots[index] + phase) * math.pi / 3;
        final tip =
            at + Offset(math.cos(angle), math.sin(angle)) * radius * 0.9;
        paint.color = colors.inkPlaced;
        canvas.drawLine(at, tip, paint);
        canvas.drawCircle(tip, radius * 0.19, paint);
      }
      if (ball == index) {
        paint.color = colors.wrong;
        canvas.drawCircle(at, radius * 0.32, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_RollerPainter oldDelegate) =>
      oldDelegate.puzzle != puzzle ||
      oldDelegate.ball != ball ||
      oldDelegate.phase != phase ||
      oldDelegate.colors != colors;
}

class _StrokesPainter extends CustomPainter {
  const _StrokesPainter(this.puzzle, this.poses, this.colors, this.grid);
  final StrokeArrangement puzzle;
  final List<StrokePose> poses;
  final List<Color> colors;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(Tile cell) => Offset(
      size.width * (cell.$1 + 0.5) / puzzle.width,
      size.height * (cell.$2 + 0.5) / puzzle.height,
    );
    final paint = Paint()..color = grid;
    for (var y = 0; y < puzzle.height; y++) {
      for (var x = 0; x < puzzle.width; x++) {
        canvas.drawCircle(at((x, y)), 1.3, paint);
      }
    }
    paint
      ..strokeWidth = math.max(2, size.shortestSide / 62)
      ..strokeCap = StrokeCap.round;
    for (final (i, pose) in poses.indexed) {
      paint.color = colors[i];
      for (final (a, b) in puzzle.positioned(i, pose)) {
        canvas.drawLine(at(a), at(b), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StrokesPainter oldDelegate) =>
      oldDelegate.poses != poses ||
      oldDelegate.grid != grid ||
      oldDelegate.puzzle != puzzle;
}

class _AssemblyClock extends StatefulWidget {
  const _AssemblyClock({super.key, required this.finished});
  final bool finished;

  @override
  State<_AssemblyClock> createState() => _AssemblyClockState();
}

class _AssemblyClockState extends State<_AssemblyClock>
    with WidgetsBindingObserver {
  final _elapsed = GameAttemptTime();
  GameTimer? _tick;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_AssemblyClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final active =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        _foreground &&
        !widget.finished;
    if (active && _tick == null) {
      _elapsed.resume();
      _tick = gameInterval(const Duration(seconds: 1), () => setState(() {}));
    } else if (!active) {
      _elapsed.stop();
      _tick?.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _elapsed.elapsedMs ~/ 1000;
    return Text(
      '◷ ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
    );
  }
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(
    this.puzzle,
    this.face,
    this.palette, {
    required this.whole,
  });
  final PictureAssembly puzzle;
  final int face;
  final GameColors palette;
  final bool whole;

  @override
  void paint(Canvas canvas, Size size) {
    final row = face ~/ puzzle.width;
    final col = face % puzzle.width;
    final shape = Path()..moveTo(0, 0);
    if (!whole && row > 0) {
      shape.lineTo(size.width * 0.34, 0);
      shape.quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.24,
        size.width * 0.66,
        0,
      );
    }
    shape.lineTo(size.width, 0);
    if (!whole && col < puzzle.width - 1) {
      shape.lineTo(size.width, size.height * 0.34);
      shape.quadraticBezierTo(
        size.width * 1.24,
        size.height * 0.5,
        size.width,
        size.height * 0.66,
      );
    }
    shape.lineTo(size.width, size.height);
    if (!whole && row < puzzle.height - 1) {
      shape.lineTo(size.width * 0.66, size.height);
      shape.quadraticBezierTo(
        size.width * 0.5,
        size.height * 1.24,
        size.width * 0.34,
        size.height,
      );
    }
    shape.lineTo(0, size.height);
    if (!whole && col > 0) {
      shape.lineTo(0, size.height * 0.66);
      shape.quadraticBezierTo(
        size.width * 0.24,
        size.height * 0.5,
        0,
        size.height * 0.34,
      );
    }
    shape.close();
    canvas.save();
    canvas.clipPath(shape);
    if (!whole) {
      canvas.translate(-col * size.width, -row * size.height);
    }
    final scale = whole ? 1 : puzzle.width;
    canvas.scale(size.width * scale, size.height * scale);
    _scene(canvas);
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..color = palette.onCell.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _scene(Canvas canvas) {
    final theme = puzzle.picture;
    final paint = Paint();
    final accent = [palette.warning, palette.link, palette.selected][theme];
    final land = [palette.selected, palette.correct, palette.link][theme];
    final accentLight = Color.lerp(palette.cell, accent, .42)!;
    final landShade = Color.lerp(palette.cellAlt, land, .53)!;
    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color.lerp(palette.cellAlt, accent, .85)!, accentLight],
    ).createShader(const Rect.fromLTWH(0, 0, 1, 1));
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 1), paint);
    paint
      ..shader = null
      ..color = Color.lerp(palette.warning, palette.onCell, .2)!;
    canvas.drawCircle(Offset(0.23 + 0.25 * theme, 0.28), 0.115, paint);
    void polygon(List<Offset> points, Color color) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, paint..color = color);
    }

    polygon([
      const Offset(0, 0.68),
      Offset(0.25 + theme * 0.07, 0.39),
      const Offset(0.54, 0.59),
      const Offset(0.72, 0.43),
      const Offset(1, 0.66),
      const Offset(1, 1),
      const Offset(0, 1),
    ], landShade);
    polygon([
      const Offset(0, 0.81),
      const Offset(0.26, 0.70),
      const Offset(0.53, 0.83),
      const Offset(0.79, 0.75),
      const Offset(1, 0.86),
      const Offset(1, 1),
      const Offset(0, 1),
    ], Color.lerp(palette.onCell, land, .56)!);
    paint.color = accentLight;
    for (var i = 0; i < 12; i++) {
      final y = 0.9 + (i % 3) * 0.028;
      final x = i * 0.088;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 0.04 + (i % 2) * 0.024, 0.008),
          const Radius.circular(0.004),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PicturePainter previous) =>
      previous.face != face ||
      previous.puzzle != puzzle ||
      previous.palette != palette ||
      previous.whole != whole;
}

class _GrowthPainter extends CustomPainter {
  const _GrowthPainter(this.board, this.palette);
  final TreeGrowth board;
  final GameColors palette;

  @override
  void paint(Canvas canvas, Size size) {
    final points = <Offset>[];
    final stem = Paint()
      ..color = palette.correct
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final bud = Paint()..color = palette.inkPlaced;
    for (final (index, (parent, depth)) in board.nodes.indexed) {
      final y = 0.9 - depth / (board.heightInEdges + 1);
      final dx = parent < 0
          ? 0.0
          : (index == parent * 2 + 1 ? -1 : 1) * math.pow(0.5, depth + 1);
      final x = parent < 0 ? 0.5 : points[parent].dx / size.width + dx;
      final at = Offset(x * size.width, y * size.height);
      points.add(at);
      if (parent >= 0) canvas.drawLine(points[parent], at, stem);
    }
    for (final point in points) {
      canvas.drawCircle(point, 5, bud);
    }
  }

  @override
  bool shouldRepaint(_GrowthPainter oldDelegate) =>
      oldDelegate.board != board || oldDelegate.palette != palette;
}

class _CrossingsPainter extends CustomPainter {
  const _CrossingsPainter(this.crossings, this.labels, this.palette);
  final List<(int, int)> crossings;
  final List<String> labels;
  final GameColors palette;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [
      palette.inkPlaced,
      palette.correct,
      palette.link,
      palette.wrong,
    ];
    final cellWidth = size.width / crossings.length;
    for (final (i, (lower, upper)) in crossings.indexed) {
      final x = (i + 0.5) * cellWidth;
      final y = size.height / 2;
      final reach = math.min(cellWidth * 0.34, size.height * 0.23);
      final a = Offset(x - reach, y - reach);
      final b = Offset(x + reach, y + reach);
      final c = Offset(x - reach, y + reach);
      final d = Offset(x + reach, y - reach);
      final stroke = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7;
      canvas.drawLine(a, b, stroke..color = colors[lower]);
      canvas.drawLine(
        c,
        d,
        stroke
          ..color = palette.cell
          ..strokeWidth = 15,
      );
      canvas.drawLine(
        c,
        d,
        stroke
          ..color = colors[upper]
          ..strokeWidth = 7,
      );
      _label(canvas, labels[lower], a.translate(-4, -17), colors[lower]);
      _label(canvas, labels[upper], c.translate(-4, 5), colors[upper]);
    }
  }

  void _label(Canvas canvas, String label, Offset at, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(color: color, fontSize: 15),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }

  @override
  bool shouldRepaint(_CrossingsPainter oldDelegate) =>
      oldDelegate.crossings != crossings || oldDelegate.palette != palette;
}

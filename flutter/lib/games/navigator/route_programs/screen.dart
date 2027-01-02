import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/aux_action.dart';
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

class RouteProgramScreen extends StatefulWidget {
  const RouteProgramScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final ProgramMode mode;

  @override
  State<RouteProgramScreen> createState() => _RouteProgramScreenState();
}

class _RouteProgramScreenState extends State<RouteProgramScreen> {
  List<ProgramPuzzle> get _boards => programBoards[widget.mode]!;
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
      _actions = [];
      _rejected = null;
      _won = false;
      _settled = false;
    });
  }

  Future<void> _pick(int action) async {
    if (_won) return;
    final board = _boards[_index!];
    final next = [..._actions, action];
    var accepted = true;
    var exhausted = false;
    final won = switch (board) {
      ArrowBoard() =>
        board.trace(board.orientations(next)).last == board.grid.goal,
      SharedProgram() => board.finished(
        board.run(next.map((i) => RobotCommand.values[i]).toList()),
      ),
      TimedCorridor() => board.won(
        next.map((i) => TimedCorridor.commands[i]).toList(),
      ),
      SwitchingForks() => board.possibleExits().contains(action),
    };
    switch (board) {
      case ArrowBoard():
        break;
      case SharedProgram():
        accepted = next.length <= board.limit;
        exhausted = next.length == board.limit;
      case TimedCorridor():
        final end = board.run(
          next.map((i) => TimedCorridor.commands[i]).toList(),
        );
        accepted = end != null;
        exhausted =
            end != null &&
            (end.cell == board.goal || end.time >= board.target.time);
      case SwitchingForks():
        accepted = won;
    }
    setState(() {
      if (accepted) _actions = next;
      _won = accepted && won;
      _rejected = !accepted || (exhausted && !won) ? action : null;
    });
    if (!_won) {
      if (!accepted || exhausted) {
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
    final example = switch (board) {
      ArrowBoard() => [
        for (final MapEntry(:key, :value) in board.findSolution()!.entries)
          ...List.filled(value + 1, key),
      ],
      SharedProgram() => [
        for (final command in board.findSolution()!) command.index,
      ],
      TimedCorridor() => [
        for (final command in board.solution)
          TimedCorridor.commands.indexOf(command),
      ],
      SwitchingForks() => [board.possibleExits().single],
    };
    return NativeSpatialLesson([
      for (final count in {0, 1, example.length})
        (
          explanation: count == example.length
              ? "${L.t('spatialLabSolved')} ${L.t(widget.mode.rulesKey)}"
              : L.t(widget.mode.rulesKey),
          field: (_, side) => SizedBox(
            height: side,
            child: _ProgramField(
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
      levelPreview: (level) => RouteProgramPreview(mode: mode, level: level),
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
            ? _ProgramField(
                key: const Key('route-program-board'),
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
                    key: const Key('program-undo'),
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

class RouteProgramPreview extends StatelessWidget {
  const RouteProgramPreview({super.key, required this.mode, this.level = 1});
  final ProgramMode mode;
  final int level;

  @override
  Widget build(BuildContext context) {
    final boards = programBoards[mode]!;
    return SizedBox(
      height: 176,
      child: _ProgramField(
        board: boards[(level - 1).clamp(0, boards.length - 1)],
      ),
    );
  }
}

const _headings = [
  Icons.arrow_upward,
  Icons.arrow_forward,
  Icons.arrow_downward,
  Icons.arrow_back,
];
const _robotIcons = [Icons.double_arrow, Icons.turn_left, Icons.turn_right];

class _ProgramField extends StatelessWidget {
  const _ProgramField({
    super.key,
    required this.board,
    this.actions = const [],
    this.onPick,
    this.rejected,
  });

  final ProgramPuzzle board;
  final List<int> actions;
  final ValueChanged<int>? onPick;
  final int? rejected;

  @override
  Widget build(BuildContext context) => switch (board) {
    final ArrowBoard puzzle => _arrowBoard(context, puzzle),
    final SharedProgram puzzle => _robots(context, puzzle),
    final TimedCorridor puzzle => _corridor(context, puzzle),
    final SwitchingForks puzzle => _forks(context, puzzle),
  };

  Widget _grid(
    BuildContext context,
    RobotGrid grid,
    Widget Function(int cell, GameColors palette) tile, {
    Set<int> marked = const {},
  }) {
    final palette = GamePlaySurface.boardOf(context);
    return Center(
      child: AspectRatio(
        aspectRatio: grid.width / grid.height,
        child: Column(
          children: [
            for (var row = 0; row < grid.height; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var col = 0; col < grid.width; col++)
                      Expanded(
                        child: _cell(
                          grid.tiles[row * grid.width + col] == '#'
                              ? palette.cellAlt
                              : marked.contains(row * grid.width + col)
                              ? palette.clueFill
                              : palette.cell,
                          tile(row * grid.width + col, palette),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(Color color, Widget child) => Container(
    margin: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Center(child: child),
  );

  Widget _arrowBoard(BuildContext context, ArrowBoard puzzle) {
    final arrows = puzzle.orientations(actions);
    final trace = puzzle.trace(arrows);
    return Padding(
      // Keep edge slots clear of the window boundary without reducing the
      // tappable area inside each tile beyond the cell's existing gutter.
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: _grid(context, puzzle.grid, (cell, palette) {
        final tile = puzzle.grid.tiles[cell];
        if (tile == '?') {
          final heading = arrows[cell];
          return SizedBox.expand(
            child: IconButton(
              key: ValueKey('program-slot-$cell'),
              onPressed: onPick == null ? null : () => onPick!(cell),
              icon: Icon(
                heading == null ? Icons.add_circle_outline : _headings[heading],
                color: palette.inkPlaced,
              ),
            ),
          );
        }
        if (tile == 'G') return Icon(Icons.flag, color: palette.correct);
        if (tile == 'S') {
          return Icon(Icons.smart_toy_outlined, color: palette.inkPlaced);
        }
        final heading = headings.indexOf(tile);
        return heading >= 0
            ? Icon(_headings[heading], size: 18)
            : const SizedBox();
      }, marked: trace.toSet()),
    );
  }

  Widget _robots(BuildContext context, SharedProgram puzzle) {
    final program = actions.map((i) => RobotCommand.values[i]).toList();
    final robots = puzzle.run(program);
    return Column(
      children: [
        Expanded(
          child: _grid(context, puzzle.grid, (cell, palette) {
            if (cell == puzzle.grid.goal) {
              return Icon(Icons.flag, color: palette.correct);
            }
            final here = robots.where((robot) => robot.cell == cell);
            if (here.isEmpty) return const SizedBox();
            return Icon(
              _headings[here.first.heading],
              color: palette.inkPlaced,
            );
          }, marked: {for (final robot in robots) robot.cell}),
        ),
        Text(
          '${program.length}/${puzzle.limit} · ⚑ ${robots.where((r) => r.cell == puzzle.grid.goal).length}/${robots.length}   ${actions.map((index) => const ['⇉', '↶', '↷'][index]).join(' ')}',
        ),
        _actionsRow([
          for (var i = 0; i < _robotIcons.length; i++)
            _action(
              context,
              i,
              Icon(_robotIcons[i]),
              enabled: actions.length < puzzle.limit,
            ),
        ]),
      ],
    );
  }

  Widget _corridor(BuildContext context, TimedCorridor puzzle) {
    final palette = GamePlaySurface.boardOf(context);
    final end = puzzle.run(
      actions.map((i) => TimedCorridor.commands[i]).toList(),
    )!;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            for (var cell = 0; cell <= puzzle.goal; cell++)
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: _cell(
                    cell == end.cell
                        ? palette.selectionFill
                        : cell > 0 && !puzzle.isOpen(cell, end.time)
                        ? palette.wrongFill
                        : palette.cellAlt,
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (cell == end.cell)
                            const Icon(Icons.smart_toy_outlined, size: 16),
                          if (cell == puzzle.goal)
                            const Icon(Icons.flag_outlined, size: 16),
                          if (cell > 0 && puzzle.gates[cell - 1] > 0)
                            Text('${puzzle.gates[cell - 1]}'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Text(
          '◷ ${end.time}/${puzzle.target.time}   ≡ ${actions.length}/${puzzle.target.commands}',
        ),
        if (onPick != null)
          for (final walk in [false, true])
            _actionsRow([
              for (var i = walk ? 3 : 0; i < (walk ? 6 : 3); i++)
                _action(
                  context,
                  i,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        walk ? Icons.arrow_forward : Icons.hourglass_top,
                        size: 16,
                      ),
                      Text('${TimedCorridor.commands[i].count}'),
                    ],
                  ),
                  enabled:
                      end.cell != puzzle.goal && end.time < puzzle.target.time,
                ),
            ]),
      ],
    );
  }

  Widget _forks(BuildContext context, SwitchingForks puzzle) {
    return Column(
      children: [
        Expanded(
          child: CustomPaint(
            painter: _ForkPainter(
              puzzle.depth,
              GamePlaySurface.boardOf(context),
            ),
            child: const SizedBox.expand(),
          ),
        ),
        _actionsRow([
          for (var exit = 1; exit <= puzzle.exits; exit++)
            _action(
              context,
              exit,
              Text(exit == actions.lastOrNull ? '✓ $exit' : '$exit'),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(puzzle.observations.join(' → ')),
        ),
      ],
    );
  }

  Widget _actionsRow(List<Widget> children) =>
      Row(children: [for (final child in children) Expanded(child: child)]);

  Widget _action(
    BuildContext context,
    int action,
    Widget child, {
    bool enabled = true,
  }) {
    final palette = GamePlaySurface.boardOf(context);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: FilledButton.tonal(
        key: ValueKey('program-action-$action'),
        onPressed: !enabled || onPick == null ? null : () => onPick!(action),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: rejected == action ? palette.wrongFill : null,
          foregroundColor: rejected == action ? palette.wrongInk : null,
        ),
        child: child,
      ),
    );
  }
}

class _ForkPainter extends CustomPainter {
  const _ForkPainter(this.depth, this.palette);
  final int depth;
  final GameColors palette;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Paint()
      ..color = palette.boardLineStrong
      ..strokeWidth = 2;
    final node = Paint()..color = palette.inkPlaced;
    Offset at(int row, int col) => Offset(
      size.width * (col + 0.5) / (1 << row),
      9 + (size.height - 18) * row / depth,
    );
    for (var row = 0; row < depth; row++) {
      for (var col = 0; col < 1 << row; col++) {
        canvas.drawLine(at(row, col), at(row + 1, col * 2), edge);
        canvas.drawLine(at(row, col), at(row + 1, col * 2 + 1), edge);
        canvas.drawCircle(at(row, col), 5, node);
      }
    }
  }

  @override
  bool shouldRepaint(_ForkPainter oldDelegate) =>
      oldDelegate.depth != depth || oldDelegate.palette != palette;
}

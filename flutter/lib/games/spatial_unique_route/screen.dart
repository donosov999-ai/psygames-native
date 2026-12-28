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

const uniqueRoute = '/games/spatial-unique-route';
const uniqueRouteLevelKey = 'spatial_unique_route';

typedef UniqueRouteBoard = ({int width, int height, int minimum});
typedef UniqueRouteResult = ({int count, List<int> path});

const uniqueRouteBoards = <UniqueRouteBoard>[
  (width: 2, height: 3, minimum: 0),
  (width: 2, height: 4, minimum: 0),
  (width: 2, height: 5, minimum: 0),
  (width: 3, height: 3, minimum: 1),
  (width: 4, height: 3, minimum: 0),
  (width: 4, height: 4, minimum: 0),
  (width: 5, height: 3, minimum: 1),
  (width: 5, height: 4, minimum: 0),
  (width: 6, height: 4, minimum: 1),
  (width: 5, height: 5, minimum: 1),
];

UniqueRouteResult countUniqueRoutes(
  UniqueRouteBoard board,
  Set<int> blocked,
  int start,
  int end,
) {
  final size = board.width * board.height;
  if (start == end ||
      start < 0 ||
      end < 0 ||
      start >= size ||
      end >= size ||
      blocked.contains(start) ||
      blocked.contains(end) ||
      blocked.any((cell) => cell < 0 || cell >= size)) {
    return (count: 0, path: const []);
  }
  var clear = (1 << size) - 1;
  var even = 0;
  for (var cell = 0; cell < size; cell++) {
    if (blocked.contains(cell)) {
      clear ^= 1 << cell;
    } else if ((cell % board.width + cell ~/ board.width).isEven) {
      even++;
    }
  }
  bool parity(int c) => (c % board.width + c ~/ board.width).isEven;
  final odd = size - blocked.length - even;
  if (parity(start) != parity(end)
      ? even != odd
      : parity(start)
      ? even != odd + 1
      : odd != even + 1) {
    return (count: 0, path: const []);
  }

  final adjacency = [
    for (var c = 0; c < size; c++)
      ((c % board.width > 0 ? 1 << (c - 1) : 0) |
              (c % board.width + 1 < board.width ? 1 << (c + 1) : 0) |
              (c >= board.width ? 1 << (c - board.width) : 0) |
              (c + board.width < size ? 1 << (c + board.width) : 0)) &
          clear,
  ];
  final path = <int>[];
  var witness = <int>[];
  var count = 0;
  void visit(int at, int left) {
    if (count == 2) return;
    if (at == end) {
      if (left == 0) {
        count++;
        if (count == 1) witness = [...path, at];
      }
      return;
    }
    var choices = adjacency[at] & left;
    if (choices == 0) return;
    final possible = left | 1 << at;
    var toCheck = left;
    while (toCheck != 0) {
      final bit = toCheck & -toCheck;
      toCheck ^= bit;
      final available = adjacency[bit.bitLength - 1] & possible;
      if (available == 0 ||
          bit != 1 << end && (available & (available - 1)) == 0) {
        return;
      }
    }
    path.add(at);
    while (choices != 0 && count < 2) {
      final bit = choices & -choices;
      choices ^= bit;
      visit(bit.bitLength - 1, left ^ bit);
    }
    path.removeLast();
  }

  visit(start, clear ^ (1 << start));
  return (count: count, path: count == 1 ? witness : const []);
}

enum _Tool { block, start, end }

NativeSpatialLesson _uniqueRouteLesson() {
  const board = (width: 3, height: 3, minimum: 2);
  SpatialLessonFrame frame(String description, Set<int> blocked) => (
    explanation: description,
    field: (context, side) => Center(
      child: _uniqueRouteField(
        context,
        board: board,
        side: (side - 12) / 3,
        blocks: blocked,
        start: 0,
        end: 2,
        path: countUniqueRoutes(board, blocked, 0, 2).path,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialUniqueLessonChoice'), {}),
    frame(L.t('spatialUniqueLessonBlock'), {1, 4}),
  ]);
}

Widget _uniqueRouteField(
  BuildContext context, {
  required UniqueRouteBoard board,
  required double side,
  required Set<int> blocks,
  required int? start,
  required int? end,
  required List<int> path,
  ValueChanged<int>? onTap,
}) {
  final colors = GamePlaySurface.boardOf(context);
  return SizedBox(
    width: side * board.width,
    height: side * board.height,
    child: CustomPaint(
      foregroundPainter: _UniqueRouteTrace(
        board.width,
        side,
        path,
        colors.link,
      ),
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: board.width,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemCount: board.width * board.height,
        itemBuilder: (context, cell) {
          final blocked = blocks.contains(cell);
          final order = path.indexOf(cell);
          final endpoint = cell == start || cell == end;
          final background = blocked
              ? colors.boardLineStrong
              : endpoint
              ? colors.selected
              : order >= 0
              ? Color.lerp(colors.cell, colors.link, .15)!
              : colors.cell;
          final ink = endpoint ? colors.onStrong : colors.onCell;
          return OutlinedButton(
            key: ValueKey('unique-route-cell-$cell'),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: background,
              disabledBackgroundColor: background,
              foregroundColor: ink,
              disabledForegroundColor: ink,
              side: BorderSide(
                color: endpoint ? colors.selected : colors.boardLine,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: onTap == null ? null : () => onTap(cell),
            child: blocked
                ? Icon(
                    Icons.close_rounded,
                    color: colors.cell,
                    size: side * .25,
                  )
                : endpoint
                ? Icon(
                    cell == start ? Icons.login_rounded : Icons.flag_rounded,
                    size: side * .32,
                    semanticLabel: cell == start
                        ? L.t('spatialUniqueStart')
                        : L.t('rbGoal'),
                  )
                : Text(order < 0 ? '' : '${order + 1}'),
          );
        },
      ),
    ),
  );
}

class _UniqueRouteTrace extends CustomPainter {
  const _UniqueRouteTrace(this.width, this.side, this.path, this.color);
  final int width;
  final double side;
  final List<int> path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = (side * .055).clamp(2.0, 5.0)
      ..strokeCap = StrokeCap.round;
    Offset center(int cell) =>
        Offset((cell % width + .5) * side, (cell ~/ width + .5) * side);
    for (var i = 1; i < path.length; i++) {
      final a = center(path[i - 1]), b = center(path[i]);
      canvas.drawLine(Offset.lerp(a, b, .25)!, Offset.lerp(a, b, .75)!, paint);
    }
  }

  @override
  bool shouldRepaint(_UniqueRouteTrace old) =>
      old.path != path ||
      old.width != width ||
      old.side != side ||
      old.color != color;
}

class UniqueRouteScreen extends StatefulWidget {
  const UniqueRouteScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<UniqueRouteScreen> createState() => _UniqueRouteScreenState();
}

class _UniqueRouteScreenState extends State<UniqueRouteScreen> {
  late final _ladder = LevelLadder(
    gameId: uniqueRouteLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: uniqueRouteBoards.length,
  );
  final _blocked = <int>{};
  int? _index;
  int? _startCell;
  int? _endCell;
  UniqueRouteResult? _result;
  _Tool _tool = _Tool.start;
  bool _won = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  UniqueRouteBoard get _board => uniqueRouteBoards[_index!];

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
      _blocked.clear();
      _startCell = null;
      _endCell = null;
      _tool = _Tool.start;
      _result = null;
      _settled = false;
      _won = false;
    });
  }

  Future<void> _paint(int cell) async {
    if (_won || cell == _startCell || cell == _endCell) return;
    setState(() {
      switch (_tool) {
        case _Tool.block:
          if (!_blocked.remove(cell)) _blocked.add(cell);
        case _Tool.start:
          _blocked.remove(cell);
          _startCell = cell;
          _tool = _endCell == null ? _Tool.end : _Tool.block;
        case _Tool.end:
          _blocked.remove(cell);
          _endCell = cell;
          _tool = _Tool.block;
      }
      final start = _startCell, end = _endCell;
      _result = start == null || end == null
          ? null
          : countUniqueRoutes(_board, _blocked, start, end);
      _won = _result?.count == 1 && _blocked.length == _board.minimum;
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  String _toolName(_Tool tool) => switch (tool) {
    _Tool.start => L.t('spatialUniqueStart'),
    _Tool.end => L.t('rbGoal'),
    _Tool.block => L.t('spatialUniqueBlock'),
  };

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialUniqueRules'),
    prepare: (level) => _start(level - 1),
    nativeLesson: _uniqueRouteLesson,
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: L.t('spatialUniqueRoute'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialUniqueRoute'),
        ruleKey: 'spatialUniqueRules',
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
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 228) / board.height,
              ),
            );
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      L.t('spatialUniqueRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    children: [
                      for (final tool in _Tool.values)
                        ChoiceChip(
                          key: ValueKey('unique-route-tool-${tool.name}'),
                          label: Text(_toolName(tool)),
                          selected: _tool == tool,
                          onSelected: _won
                              ? null
                              : (_) => setState(() => _tool = tool),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _uniqueRouteField(
                    context,
                    board: board,
                    side: side,
                    blocks: _blocked,
                    start: _startCell,
                    end: _endCell,
                    path: _result?.path ?? const [],
                    onTap: _won ? null : _paint,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${index + 1}/${uniqueRouteBoards.length} · '
                    '${L.t('spatialUniqueBlock')} ${_blocked.length}/${board.minimum}',
                  ),
                  if (_result case final result?)
                    Text(switch (result.count) {
                      0 => L.t('spatialUniqueNone'),
                      1 =>
                        _won
                            ? L.t('spatialUniqueOne')
                            : L.t('spatialUniqueTooManyBlocks'),
                      _ => L.t('spatialUniqueSeveral'),
                    }),
                ],
              ),
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

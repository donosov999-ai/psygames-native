import 'dart:async';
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
import 'grid_cuts.dart';

const digitReassemblyRoute = '/games/spatial-digit-reassembly';
const digitReassemblyKey = 'spatial_digit_reassembly';

typedef DigitCutBoard = ({
  int width,
  int height,
  Set<int> cells,
  int targetWidth,
  int targetHeight,
  Set<int> targetCells,
  int minimum,
});

// Authored rectangles and target silhouettes. The two missing source cells
// are kept out of both the editor's hit targets and the piece inventory.
const digitReassemblyBoards = <DigitCutBoard>[
  (
    width: 6,
    height: 7,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
    },
    targetWidth: 15,
    targetHeight: 5,
    targetCells: {
      0,
      1,
      2,
      8,
      9,
      10,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      25,
      29,
      30,
      31,
      32,
      34,
      36,
      38,
      40,
      42,
      43,
      44,
      45,
      49,
      50,
      51,
      53,
      54,
      55,
      59,
      60,
      61,
      62,
      72,
      73,
      74,
    },
    minimum: 6,
  ),
  (
    width: 6,
    height: 7,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      8,
      9,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
    },
    targetWidth: 15,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      24,
      25,
      29,
      32,
      34,
      36,
      38,
      40,
      44,
      45,
      46,
      47,
      49,
      50,
      51,
      53,
      54,
      55,
      57,
      58,
      59,
      60,
      74,
      75,
      76,
      77,
      87,
      88,
      89,
    },
    minimum: 6,
  ),
  (
    width: 4,
    height: 11,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      39,
      40,
      41,
      42,
      43,
    },
    targetWidth: 15,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      24,
      25,
      29,
      32,
      34,
      36,
      38,
      40,
      44,
      45,
      46,
      47,
      49,
      50,
      51,
      53,
      55,
      57,
      58,
      59,
      60,
      68,
      69,
      70,
      74,
      75,
      76,
      77,
      87,
      88,
      89,
    },
    minimum: 6,
  ),
  (
    width: 4,
    height: 11,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      39,
      41,
      42,
      43,
    },
    targetWidth: 15,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      24,
      25,
      29,
      32,
      34,
      36,
      38,
      40,
      44,
      45,
      46,
      47,
      49,
      51,
      53,
      54,
      55,
      57,
      58,
      59,
      60,
      64,
      65,
      66,
      74,
      75,
      76,
      77,
      87,
      88,
      89,
    },
    minimum: 6,
  ),
  (
    width: 4,
    height: 11,
    cells: {
      0,
      1,
      2,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      38,
      39,
      40,
      41,
      42,
      43,
    },
    targetWidth: 16,
    targetHeight: 5,
    targetCells: {
      0,
      1,
      2,
      4,
      5,
      6,
      7,
      13,
      14,
      15,
      18,
      20,
      23,
      25,
      26,
      27,
      31,
      32,
      33,
      34,
      36,
      39,
      41,
      43,
      45,
      46,
      47,
      48,
      52,
      53,
      54,
      55,
      57,
      58,
      59,
      63,
      64,
      65,
      66,
      77,
      78,
      79,
    },
    minimum: 6,
  ),
  (
    width: 5,
    height: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
    },
    targetWidth: 16,
    targetHeight: 5,
    targetCells: {
      0,
      1,
      2,
      4,
      5,
      6,
      7,
      9,
      10,
      11,
      13,
      14,
      15,
      18,
      20,
      23,
      25,
      27,
      31,
      32,
      33,
      34,
      36,
      39,
      41,
      43,
      45,
      46,
      47,
      48,
      52,
      55,
      57,
      59,
      63,
      64,
      65,
      66,
      68,
      69,
      70,
      71,
      73,
      74,
      75,
      77,
      78,
      79,
    },
    minimum: 6,
  ),
  (
    width: 4,
    height: 12,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      39,
      40,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
    },
    targetWidth: 16,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      4,
      5,
      6,
      7,
      13,
      14,
      15,
      18,
      20,
      23,
      25,
      26,
      27,
      31,
      34,
      36,
      39,
      41,
      43,
      47,
      48,
      49,
      50,
      52,
      55,
      57,
      58,
      59,
      61,
      62,
      63,
      64,
      68,
      69,
      70,
      71,
      79,
      80,
      81,
      82,
      93,
      94,
      95,
    },
    minimum: 6,
  ),
  (
    width: 5,
    height: 10,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
      44,
      45,
      46,
      47,
      48,
      49,
    },
    targetWidth: 16,
    targetHeight: 5,
    targetCells: {
      0,
      1,
      2,
      4,
      5,
      6,
      8,
      9,
      10,
      11,
      13,
      14,
      15,
      18,
      20,
      22,
      24,
      27,
      31,
      32,
      33,
      34,
      36,
      38,
      40,
      43,
      45,
      46,
      47,
      48,
      52,
      54,
      56,
      59,
      63,
      64,
      65,
      66,
      68,
      69,
      70,
      72,
      73,
      74,
      75,
      77,
      78,
      79,
    },
    minimum: 6,
  ),
  (
    width: 6,
    height: 7,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
    },
    targetWidth: 15,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      24,
      25,
      29,
      32,
      34,
      36,
      38,
      40,
      44,
      45,
      46,
      47,
      49,
      50,
      51,
      53,
      54,
      55,
      57,
      58,
      59,
      60,
      74,
      75,
      76,
      77,
      87,
      88,
      89,
    },
    minimum: 6,
  ),
  (
    width: 6,
    height: 7,
    cells: {
      0,
      1,
      2,
      3,
      4,
      5,
      7,
      8,
      9,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
      36,
      37,
      38,
      39,
      40,
      41,
    },
    targetWidth: 15,
    targetHeight: 6,
    targetCells: {
      0,
      1,
      2,
      12,
      13,
      14,
      17,
      19,
      20,
      21,
      23,
      24,
      25,
      29,
      32,
      34,
      36,
      38,
      40,
      44,
      45,
      46,
      47,
      49,
      50,
      51,
      53,
      54,
      55,
      57,
      58,
      59,
      60,
      74,
      75,
      76,
      77,
      87,
      88,
      89,
    },
    minimum: 6,
  ),
];

Map<int, Set<int>>? _pieces(
  Set<int> cells,
  List<int> paint,
  int width,
  int height,
  int minimum,
) {
  if (paint.length != width * height) return null;
  final parts = <int, Set<int>>{};
  for (final cell in cells) {
    final label = paint[cell];
    if (label < 1 || label > minimum) return null;
    parts.putIfAbsent(label, () => {}).add(cell);
  }
  if (parts.length != minimum) return null;
  if (parts.values.any((part) => !_connectedPiece(part, width, height))) {
    return null;
  }
  return parts;
}

bool _connectedPiece(Set<int> part, int width, int height) {
  if (part.isEmpty) return true;
  final seen = {part.first};
  final queue = [part.first];
  for (var i = 0; i < queue.length; i++) {
    final cell = queue[i], x = cell % width, y = cell ~/ width;
    for (final next in [
      if (x > 0) cell - 1,
      if (x + 1 < width) cell + 1,
      if (y > 0) cell - width,
      if (y + 1 < height) cell + width,
    ]) {
      if (part.contains(next) && seen.add(next)) queue.add(next);
    }
  }
  return seen.length == part.length;
}

bool digitReassemblySolved(
  DigitCutBoard board,
  List<int> source,
  List<int> target,
) {
  final old = _pieces(
    board.cells,
    source,
    board.width,
    board.height,
    board.minimum,
  );
  final placed = _pieces(
    board.targetCells,
    target,
    board.targetWidth,
    board.targetHeight,
    board.minimum,
  );
  if (old == null || placed == null) return false;
  return old.entries.every(
    (entry) =>
        normalizedCutShape(board.width, entry.value) ==
        normalizedCutShape(board.targetWidth, placed[entry.key]!),
  );
}

Color _tileInk(int tag) =>
    NumberTilePalette.chains[(tag - 1) % NumberTilePalette.chains.length];

Color _tileFill(GameColors roles, int tag, bool selected) => tag == 0
    ? roles.cell
    : Color.alphaBlend(
        _tileInk(tag).withValues(alpha: selected ? .48 : .29),
        roles.cell,
      );

Color _tileLabel(GameColors roles, int tag, bool selected) {
  final background = _tileFill(roles, tag, selected).computeLuminance();
  double contrast(Color ink) {
    final l = ink.computeLuminance();
    return (math.max(background, l) + .05) / (math.min(background, l) + .05);
  }

  return contrast(roles.onCell) >= contrast(roles.cell)
      ? roles.onCell
      : roles.cell;
}

Widget _digitPieceField(
  BuildContext context,
  int width,
  int rows,
  double unit,
  Set<int> cells,
  List<int> paint,
  bool assembling, {
  ValueChanged<int>? onTap,
  int? selected,
}) {
  if (unit <= 0) return const SizedBox.shrink();
  final roles = GamePlaySurface.boardOf(context);
  return SizedBox(
    width: width * unit,
    height: rows * unit,
    child: CustomPaint(
      painter: _DigitCutTiles(
        width,
        rows,
        unit,
        cells,
        List.of(paint),
        assembling,
        selected,
        roles,
      ),
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: width,
        ),
        itemCount: paint.length,
        itemBuilder: (context, cell) {
          if (!cells.contains(cell)) return const SizedBox.shrink();
          final tag = paint[cell];
          return Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey(
                'digit-reassembly-${assembling ? "target" : "source"}-$cell',
              ),
              onTap: onTap == null ? null : () => onTap(cell),
              child: Center(
                child: Text(
                  tag == 0 ? '' : '$tag',
                  style: TextStyle(
                    color: _tileLabel(roles, tag, selected == tag),
                    fontSize: (unit * .54).clamp(8, 20),
                    fontWeight: selected == tag
                        ? FontWeight.w900
                        : FontWeight.w700,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _DigitCutTiles extends CustomPainter {
  const _DigitCutTiles(
    this.width,
    this.rows,
    this.unit,
    this.cells,
    this.labels,
    this.target,
    this.selected,
    this.roles,
  );
  final int width, rows;
  final double unit;
  final Set<int> cells;
  final List<int> labels;
  final bool target;
  final int? selected;
  final GameColors roles;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint();
    if (!target) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)),
        pen..color = roles.cellAlt,
      );
    }
    for (final cell in cells) {
      final x = cell % width, y = cell ~/ width, tag = labels[cell];
      final box = Rect.fromLTWH(x * unit, y * unit, unit, unit);
      pen
        ..style = PaintingStyle.fill
        ..color = _tileFill(roles, tag, selected == tag);
      canvas.drawRect(box, pen);
    }
    for (final cell in cells) {
      final x = cell % width, y = cell ~/ width, tag = labels[cell];
      final box = Rect.fromLTWH(x * unit, y * unit, unit, unit);
      void edge(int neighbor, bool inside, Offset a, Offset b) {
        final outer = !inside || !cells.contains(neighbor);
        final boundary = outer || labels[neighbor] != tag;
        pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = boundary ? (tag == selected ? 2.2 : 1.45) : .55
          ..color = boundary
              ? tag == selected && tag != 0
                    ? _tileInk(tag)
                    : roles.boardLineStrong
              : roles.boardLine;
        canvas.drawLine(a, b, pen);
      }

      edge(cell - 1, x > 0, box.topLeft, box.bottomLeft);
      edge(cell + 1, x + 1 < width, box.topRight, box.bottomRight);
      edge(cell - width, y > 0, box.topLeft, box.topRight);
      edge(cell + width, y + 1 < rows, box.bottomLeft, box.bottomRight);
    }
  }

  @override
  bool shouldRepaint(_DigitCutTiles old) =>
      old.width != width ||
      old.rows != rows ||
      old.unit != unit ||
      old.cells != cells ||
      old.labels != labels ||
      old.target != target ||
      old.selected != selected ||
      old.roles != roles;
}

NativeSpatialLesson _digitReassemblyLesson() {
  SpatialLessonFrame frame(
    String explanation,
    int width,
    int height,
    List<int> paint,
    bool assembling,
  ) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: _digitPieceField(
        context,
        width,
        height,
        (side - 24) / 4,
        {
          for (var i = 0; i < paint.length; i++)
            if (paint[i] != 0) i,
        },
        paint,
        assembling,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialDigitLessonPiece'), 3, 2, [1, 1, 2, 1, 2, 2], false),
    frame(L.t('spatialDigitLessonRotate'), 2, 3, [1, 1, 2, 1, 2, 2], true),
  ]);
}

class DigitReassemblyScreen extends StatefulWidget {
  const DigitReassemblyScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<DigitReassemblyScreen> createState() => _DigitReassemblyScreenState();
}

class _DigitReassemblyScreenState extends State<DigitReassemblyScreen> {
  late final _ladder = LevelLadder(
    gameId: digitReassemblyKey,
    store: SharedLevelStore(widget.state),
    maxLevel: digitReassemblyBoards.length,
  );
  int? _index;
  late List<int> _source;
  late List<int> _target;
  final _history = <(bool, int, int)>[];
  final _zoom = TransformationController();
  int _color = 1;
  bool _assembling = false;
  bool _zoomed = false;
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
    _zoom.dispose();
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
    _zoom.value = Matrix4.identity();
    final board = digitReassemblyBoards[index];
    setState(() {
      _index = index;
      _source = List.filled(board.width * board.height, 0);
      _target = List.filled(board.targetWidth * board.targetHeight, 0);
      _color = 1;
      _history.clear();
      _assembling = _zoomed = _won = _settled = false;
    });
  }

  void _showTarget(bool target) {
    if (_assembling == target) return;
    _zoom.value = Matrix4.identity();
    setState(() {
      _assembling = target;
      _zoomed = false;
    });
  }

  void _change(DigitCutBoard board, int cell) {
    if (_won) return;
    final paint = _assembling ? _target : _source;
    setState(() {
      _history.add((_assembling, cell, paint[cell]));
      paint[cell] = paint[cell] == _color ? 0 : _color;
    });
    _completion.editAccepted();
    if (digitReassemblySolved(board, _source, _target)) unawaited(_finish());
  }

  void _undo() {
    if (_won || _history.isEmpty) return;
    final (target, cell, previous) = _history.removeLast();
    _showTarget(target);
    setState(() => (target ? _target : _source)[cell] = previous);
    _completion.editAccepted();
  }

  Future<void> _finish() async {
    if (_won) return;
    setState(() => _won = true);
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialDigitReassemblyRules'),
    nativeLesson: _digitReassemblyLesson,
    route: digitReassemblyRoute,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) => GameShell(
    title: L.t('spatialDigitReassembly'),
    onRules: () => showGameRules(
      context,
      title: L.t('spatialDigitReassembly'),
      ruleKey: 'spatialDigitReassemblyRules',
    ),
    hud: [
      if (_index case final index?) ...[
        spatialLevelHud(index, digitReassemblyBoards.length),
        HudItem(
          label: _assembling
              ? L.t('spatialDigitAssembly')
              : L.t('spatialDigitCut'),
          value: _phaseProgress(digitReassemblyBoards[index]),
          widthSample: '88/88',
          icon: _assembling ? Icons.grid_view_rounded : Icons.content_cut,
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
            playNext: () => _start(_completion.playingLevel - 1),
          )
        : null,
    field: (context, height) {
      final index = _index;
      if (index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final board = digitReassemblyBoards[index];
      final roles = GamePlaySurface.boardOf(context);
      final width = _assembling ? board.targetWidth : board.width;
      final rows = _assembling ? board.targetHeight : board.height;
      final cells = _assembling ? board.targetCells : board.cells;
      final paint = _assembling ? _target : _source;
      final parts = _visibleParts(cells, paint, board.minimum);
      final disconnected = {
        for (var i = 1; i <= board.minimum; i++)
          if (!_connectedPiece(parts[i]!, width, rows)) i,
      };
      final mismatch =
          !_won &&
          board.cells.every((c) => _source[c] != 0) &&
          board.targetCells.every((c) => _target[c] != 0);
      final cue = disconnected.isNotEmpty
          ? L.t('spatialDigitSplit')
          : mismatch
          ? L.t('spatialDigitFitPieces')
          : _assembling
          ? L.t('spatialDigitAssemblyHint')
          : L.t('spatialDigitCutHint');
      return LayoutBuilder(
        builder: (context, constraints) {
          final unit = math.max(
            0.0,
            math.min(
              39.0,
              math.min(
                (constraints.maxWidth - 18) / width,
                (height - 145) / rows,
              ),
            ),
          );
          final field = _digitPieceField(
            context,
            width,
            rows,
            unit,
            cells,
            paint,
            _assembling,
            selected: _color,
            onTap: _won ? null : (cell) => _change(board, cell),
          );
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 5,
                    children: [
                      ChoiceChip(
                        key: const Key('digit-reassembly-cut'),
                        label: Text(L.t('spatialDigitCut')),
                        selected: !_assembling,
                        onSelected: (_) => _showTarget(false),
                      ),
                      ChoiceChip(
                        key: const Key('digit-reassembly-assemble'),
                        label: Text(L.t('spatialDigitAssembly')),
                        selected: _assembling,
                        onSelected: (_) => _showTarget(true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_assembling && unit > 0)
                    SizedBox(
                      width: width * unit,
                      height: rows * unit,
                      child: InteractiveViewer(
                        key: const Key('digit-reassembly-target-view'),
                        transformationController: _zoom,
                        maxScale: 3,
                        onInteractionEnd: (_) {
                          final zoomed = _zoom.value.getMaxScaleOnAxis() > 1.02;
                          if (zoomed != _zoomed) {
                            setState(() => _zoomed = zoomed);
                          }
                        },
                        child: field,
                      ),
                    )
                  else
                    field,
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 3,
                    runSpacing: 2,
                    children: [
                      for (var i = 1; i <= board.minimum; i++)
                        ChoiceChip(
                          key: ValueKey('digit-reassembly-piece-$i'),
                          backgroundColor: _tileFill(roles, i, false),
                          selectedColor: _tileFill(roles, i, true),
                          side: BorderSide(
                            color: disconnected.contains(i)
                                ? roles.wrong
                                : _color == i
                                ? _tileInk(i)
                                : roles.boardLine,
                            width: _color == i || disconnected.contains(i)
                                ? 2
                                : 1,
                          ),
                          label: Text(
                            '$i · ${parts[i]!.length}',
                            style: TextStyle(
                              color: _tileLabel(roles, i, _color == i),
                            ),
                          ),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 1,
                          ),
                          visualDensity: VisualDensity.compact,
                          selected: _color == i,
                          onSelected: _won
                              ? null
                              : (_) => setState(() => _color = i),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: Text(
                      cue,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: disconnected.isNotEmpty || mismatch
                            ? roles.wrong
                            : roles.onCell,
                      ),
                    ),
                  ),
                ],
              ),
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
                key: const Key('digit-reassembly-undo'),
                icon: Icons.undo,
                label: L.t('btn_undo'),
                onPressed: _won || _history.isEmpty ? null : _undo,
              ),
              if (_assembling)
                AuxAction(
                  key: const Key('digit-reassembly-zoom'),
                  icon: _zoomed ? Icons.fit_screen : Icons.zoom_in_rounded,
                  label: _zoomed ? L.t('zoomFit') : L.t('zoomIn'),
                  onPressed: () {
                    _zoom.value = _zoomed
                        ? Matrix4.identity()
                        : Matrix4.diagonal3Values(2, 2, 1);
                    setState(() => _zoomed = !_zoomed);
                  },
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

  String _phaseProgress(DigitCutBoard board) {
    final cells = _assembling ? board.targetCells : board.cells;
    final paint = _assembling ? _target : _source;
    return '${cells.where((c) => paint[c] != 0).length}/${cells.length}';
  }

  Map<int, Set<int>> _visibleParts(
    Set<int> cells,
    List<int> paint,
    int count,
  ) => {
    for (var n = 1; n <= count; n++)
      n: {
        for (final c in cells)
          if (paint[c] == n) c,
      },
  };
}

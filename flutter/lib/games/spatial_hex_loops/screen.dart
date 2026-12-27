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

const honeycombLoopsRoute = '/games/spatial-honeycomb-loops';
const markedHexLoopRoute = '/games/spatial-marked-hex-loop';
const honeycombLoopsKey = 'spatial_honeycomb_loops';
const markedHexLoopKey = 'spatial_marked_hex_loop';

enum HexLoopMode { many, clockwise }

typedef HexLoopBoard = ({int width, int height, Map<int, int> clues});

const honeycombLoopBoards = <HexLoopBoard>[
  (
    width: 8,
    height: 6,
    clues: {
      1: 0,
      2: 0,
      42: 0,
      24: 0,
      4: 2,
      8: 0,
      0: 0,
      34: 0,
      26: 0,
      15: 1,
      43: 0,
      28: 2,
      3: 0,
      25: 0,
      44: 2,
      38: 6,
      41: 0,
      17: 0,
      32: 0,
      9: 0,
      7: 2,
      27: 1,
      16: 0,
      10: 0,
      18: 0,
      19: 2,
      22: 3,
      29: 3,
      47: 2,
      11: 1,
      13: 6,
      40: 0,
      36: 1,
      23: 2,
      35: 0,
      33: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      26: 2,
      5: 2,
      3: 2,
      11: 3,
      18: 3,
      15: 0,
      23: 0,
      43: 0,
      20: 6,
      36: 1,
      46: 0,
      4: 1,
      42: 0,
      45: 0,
      30: 0,
      41: 0,
      38: 0,
      6: 1,
      22: 1,
      35: 2,
      29: 2,
      34: 1,
      25: 1,
      7: 0,
      40: 0,
      44: 0,
      9: 6,
      31: 0,
      47: 0,
      33: 0,
      0: 2,
      39: 0,
      24: 2,
      14: 2,
      37: 0,
      32: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      31: 0,
      21: 6,
      34: 0,
      32: 0,
      7: 1,
      25: 1,
      44: 0,
      45: 0,
      38: 0,
      30: 2,
      3: 2,
      47: 0,
      46: 0,
      15: 2,
      9: 6,
      42: 0,
      35: 1,
      23: 1,
      24: 2,
      5: 1,
      18: 2,
      11: 1,
      40: 0,
      19: 1,
      37: 1,
      12: 2,
      26: 0,
      36: 2,
      6: 2,
      39: 0,
      43: 0,
      0: 2,
      41: 0,
      27: 2,
      4: 0,
      33: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      40: 0,
      27: 0,
      21: 1,
      6: 0,
      43: 2,
      33: 1,
      41: 0,
      7: 0,
      15: 0,
      2: 2,
      31: 2,
      42: 0,
      3: 1,
      46: 2,
      37: 6,
      5: 0,
      19: 1,
      20: 0,
      8: 2,
      17: 6,
      39: 1,
      0: 0,
      12: 0,
      14: 0,
      32: 2,
      13: 0,
      47: 0,
      35: 1,
      22: 2,
      4: 0,
      26: 2,
      1: 1,
      28: 2,
      11: 2,
      23: 1,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      9: 0,
      34: 6,
      0: 0,
      20: 3,
      12: 1,
      38: 0,
      23: 2,
      36: 1,
      29: 2,
      32: 1,
      18: 1,
      45: 0,
      10: 0,
      19: 2,
      16: 0,
      17: 0,
      31: 0,
      3: 0,
      14: 6,
      4: 0,
      40: 2,
      39: 0,
      1: 0,
      30: 1,
      8: 0,
      5: 2,
      44: 0,
      25: 2,
      37: 0,
      47: 0,
      43: 2,
      28: 3,
      46: 0,
      11: 0,
      2: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      30: 2,
      38: 1,
      2: 2,
      32: 0,
      25: 1,
      24: 0,
      17: 2,
      27: 3,
      5: 2,
      15: 0,
      34: 1,
      23: 0,
      21: 2,
      46: 0,
      8: 0,
      13: 1,
      20: 3,
      36: 6,
      42: 2,
      22: 1,
      47: 0,
      39: 0,
      41: 0,
      1: 0,
      26: 2,
      7: 0,
      9: 1,
      45: 2,
      33: 0,
      14: 0,
      6: 0,
      31: 0,
      11: 6,
      40: 0,
      16: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      44: 2,
      25: 2,
      14: 0,
      5: 0,
      42: 0,
      26: 1,
      19: 2,
      24: 1,
      33: 0,
      21: 0,
      6: 0,
      20: 0,
      43: 0,
      13: 0,
      40: 0,
      41: 0,
      12: 1,
      10: 6,
      4: 2,
      27: 0,
      38: 6,
      16: 2,
      1: 2,
      22: 1,
      36: 1,
      47: 2,
      15: 0,
      8: 1,
      0: 0,
      35: 0,
      34: 0,
      32: 0,
      23: 2,
      28: 0,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      0: 0,
      41: 2,
      32: 2,
      7: 0,
      44: 2,
      23: 2,
      14: 2,
      43: 1,
      26: 3,
      20: 3,
      11: 3,
      19: 0,
      2: 2,
      1: 0,
      42: 2,
      27: 3,
      16: 1,
      29: 4,
      47: 2,
      22: 2,
      8: 0,
      6: 2,
      40: 1,
      36: 3,
      38: 6,
      15: 0,
      18: 3,
      9: 2,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      1: 1,
      32: 2,
      3: 1,
      19: 1,
      20: 0,
      15: 0,
      21: 1,
      13: 0,
      41: 0,
      27: 0,
      2: 2,
      5: 0,
      22: 2,
      26: 2,
      42: 0,
      46: 2,
      6: 0,
      33: 1,
      4: 0,
      12: 0,
      14: 0,
      40: 0,
      0: 0,
      47: 0,
      28: 2,
      37: 6,
      39: 1,
      23: 1,
      34: 0,
      43: 2,
      7: 0,
      17: 6,
      8: 2,
      35: 1,
    },
  ),
  (
    width: 8,
    height: 6,
    clues: {
      30: 2,
      10: 6,
      26: 1,
      14: 0,
      31: 0,
      34: 1,
      5: 0,
      7: 0,
      0: 0,
      41: 0,
      40: 0,
      8: 1,
      20: 1,
      36: 6,
      22: 1,
      27: 2,
      4: 2,
      39: 0,
      21: 2,
      38: 1,
      45: 2,
      19: 2,
      16: 2,
      47: 0,
      13: 0,
      23: 0,
      15: 0,
      42: 2,
      6: 0,
      33: 0,
      24: 1,
      1: 2,
      46: 0,
    },
  ),
];
const markedLoopBoards = <HexLoopBoard>[
  (width: 4, height: 4, clues: {6: 1, 7: 1, 11: 1, 14: 3}),
  (width: 4, height: 4, clues: {6: 1, 9: 2, 4: 3}),
  (width: 5, height: 4, clues: {2: 2, 8: 1, 12: 3}),
  (width: 5, height: 5, clues: {2: 2, 4: 2, 14: 1, 18: 2, 21: 4, 6: 1}),
  (width: 5, height: 5, clues: {3: 2, 9: 5, 20: 2, 10: 1, 6: 2}),
  (width: 6, height: 5, clues: {3: 1, 4: 5, 27: 4, 13: 1, 8: 1}),
  (width: 6, height: 6, clues: {10: 3, 27: 1, 32: 5, 13: 3}),
  (width: 6, height: 6, clues: {9: 1, 10: 2, 22: 9}),
  (width: 7, height: 6, clues: {9: 8, 35: 2, 21: 2}),
  (width: 7, height: 7, clues: {4: 2, 6: 4, 33: 1, 39: 1, 45: 5, 28: 5}),
];

const _deltas = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)];

Iterable<int> hexLoopNeighbors(HexLoopBoard board, int cell) sync* {
  for (final (dx, dy) in _deltas) {
    final x = cell % board.width + dx, y = cell ~/ board.width + dy;
    if (x >= 0 && x < board.width && y >= 0 && y < board.height) {
      yield y * board.width + x;
    }
  }
}

bool solvedHexLoops(HexLoopMode mode, HexLoopBoard board, Set<int> selected) {
  if (selected.isEmpty ||
      selected.any((cell) => cell < 0 || cell >= board.width * board.height)) {
    return false;
  }
  final adjacency = {
    for (final cell in selected)
      cell: hexLoopNeighbors(board, cell).where(selected.contains).toList(),
  };
  if (adjacency.values.any((neighbors) => neighbors.length != 2)) return false;
  if (mode == HexLoopMode.many) {
    return board.clues.entries.every(
      (clue) =>
          !selected.contains(clue.key) &&
          hexLoopNeighbors(board, clue.key).where(selected.contains).length ==
              clue.value,
    );
  }
  if (!board.clues.keys.every(selected.contains)) return false;
  final start = selected.first;
  final sorted = [start, adjacency[start]!.first];
  var next = adjacency[sorted.last]!.firstWhere((c) => c != start);
  while (next != start) {
    sorted.add(next);
    next = adjacency[next]!.firstWhere(
      (cell) => cell != sorted[sorted.length - 2],
    );
  }
  if (sorted.length != selected.length) return false;
  var signedArea = 0;
  for (var i = 0; i < sorted.length; i++) {
    final a = sorted[i], b = sorted[(i + 1) % sorted.length];
    signedArea +=
        (a % board.width) * (b ~/ board.width) -
        (b % board.width) * (a ~/ board.width);
  }
  final order = signedArea > 0 ? sorted : sorted.reversed.toList();
  final clueIndices = [
    for (final (i, cell) in order.indexed)
      if (board.clues.containsKey(cell)) i,
  ];
  for (var i = 0; i < clueIndices.length; i++) {
    final from = clueIndices[i];
    final to = clueIndices[(i + 1) % clueIndices.length];
    final distance = (to - from + order.length - 1) % order.length + 1;
    if (distance != board.clues[order[from]]) return false;
  }
  return true;
}

Widget _hexLoopField(
  BuildContext context,
  HexLoopBoard board,
  Set<int> selected,
  double unit, {
  ValueChanged<int>? onTap,
}) {
  final theme = Theme.of(context).colorScheme;
  const spacing = .87;
  final columns = board.width + (board.height - 1) / 2;
  final rows = 1 + (board.height - 1) * spacing;
  return SizedBox(
    width: columns * unit,
    height: rows * unit,
    child: Stack(
      children: [
        for (var cell = 0; cell < board.width * board.height; cell++)
          Positioned(
            left: (cell % board.width + cell ~/ board.width / 2) * unit,
            top: (cell ~/ board.width) * spacing * unit,
            width: unit,
            height: unit,
            child: Padding(
              padding: const EdgeInsets.all(1.5),
              child: ClipPath(
                clipper: const _LoopHexClip(),
                child: Material(
                  color: selected.contains(cell)
                      ? theme.primaryContainer
                      : board.clues.containsKey(cell)
                      ? theme.inverseSurface
                      : theme.surfaceContainerHighest,
                  child: InkWell(
                    key: ValueKey('hex-loop-$cell'),
                    onTap: onTap == null || board.clues.containsKey(cell)
                        ? null
                        : () => onTap(cell),
                    child: Center(
                      child: Text(
                        board.clues[cell]?.toString() ??
                            (selected.contains(cell) ? '●' : ''),
                        style: TextStyle(
                          color:
                              board.clues.containsKey(cell) &&
                                  !selected.contains(cell)
                              ? theme.onInverseSurface
                              : theme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

NativeSpatialLesson _hexLoopLesson(HexLoopMode mode) {
  const plain = (width: 4, height: 3, clues: {1: 2});
  const marked = (width: 4, height: 3, clues: {0: 2, 4: 1});
  final board = mode == HexLoopMode.many ? plain : marked;
  SpatialLessonFrame frame(String explanation, Set<int> selected) => (
    explanation: explanation,
    field: (context, side) =>
        Center(child: _hexLoopField(context, board, selected, side / 5.3)),
  );
  return NativeSpatialLesson(
    mode == HexLoopMode.many
        ? [
            frame(L.t('spatialHoneycombLessonCount'), {4, 5}),
            frame(L.t('spatialHoneycombLessonClose'), {4, 5, 8}),
          ]
        : [
            frame(L.t('spatialMarkedLoopLessonStart'), {0, 4}),
            frame(L.t('spatialMarkedLoopLessonClockwise'), {0, 1, 4}),
          ],
  );
}

class HexLoopScreen extends StatefulWidget {
  const HexLoopScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final HexLoopMode mode;

  @override
  State<HexLoopScreen> createState() => _HexLoopScreenState();
}

class _HexLoopScreenState extends State<HexLoopScreen> {
  bool get _marked => widget.mode == HexLoopMode.clockwise;
  List<HexLoopBoard> get _boards =>
      _marked ? markedLoopBoards : honeycombLoopBoards;
  late final _ladder = LevelLadder(
    gameId: _marked ? markedHexLoopKey : honeycombLoopsKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _selected = <int>{};
  final _history = <int>[];
  int? _index;
  bool _won = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  bool _wrong = false;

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
      _selected.clear();
      if (_marked) _selected.addAll(_boards[index].clues.keys);
      _history.clear();
      _won = false;
      _settled = false;
      _wrong = false;
    });
  }

  void _toggle(int cell) {
    if (!_selected.remove(cell)) _selected.add(cell);
  }

  Future<void> _check() async {
    if (_won) return;
    final match = solvedHexLoops(widget.mode, _boards[_index!], _selected);
    setState(() {
      _won = match;
      _wrong = !match;
    });
    if (!match) return;
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _marked
        ? L.t('spatialMarkedHexLoopRules')
        : L.t('spatialHoneycombLoopsRules'),
    prepare: (level) => _start(level - 1),
    nativeLesson: () => _hexLoopLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: _marked
          ? L.t('spatialMarkedHexLoop')
          : L.t('spatialHoneycombLoops'),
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
        final board = _boards[index];
        return LayoutBuilder(
          builder: (context, constraints) {
            const spacing = .87;
            final columns = board.width + (board.height - 1) / 2;
            final rows = 1 + (board.height - 1) * spacing;
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / columns,
                (height - 166) / rows,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      _marked
                          ? L.t('spatialMarkedHexLoopRules')
                          : L.t('spatialHoneycombLoopsRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _hexLoopField(
                    context,
                    board,
                    _selected,
                    unit,
                    onTap: _won
                        ? null
                        : (cell) => setState(() {
                            _toggle(cell);
                            _completion.editAccepted();
                            _history.add(cell);
                            _wrong = false;
                          }),
                  ),
                  const SizedBox(height: 6),
                  Text('${L.t('level')} ${index + 1}/${_boards.length}'),
                  if (_wrong) Text(L.t('spatialCutCheckFailed')),
                  if (!_won)
                    FilledButton(
                      key: const ValueKey('hex-loop-check'),
                      onPressed: _check,
                      child: Text(L.t('check')),
                    ),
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
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty
                      ? null
                      : () => setState(() {
                          _toggle(_history.removeLast());
                          _wrong = false;
                        }),
                ),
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

class _LoopHexClip extends CustomClipper<Path> {
  const _LoopHexClip();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width / 2, 0)
    ..lineTo(size.width, size.height / 4)
    ..lineTo(size.width, size.height * 3 / 4)
    ..lineTo(size.width / 2, size.height)
    ..lineTo(0, size.height * 3 / 4)
    ..lineTo(0, size.height / 4)
    ..close();

  @override
  bool shouldReclip(_LoopHexClip oldClipper) => false;
}

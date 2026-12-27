import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../diogen/board_completion.dart';

const pinballRoute = '/games/spatial-pinball';
const pinballLevelKey = 'spatial_pinball';

typedef PinballBoard = ({
  int width,
  int height,
  List<int> points,
  Map<int, int> fixed,
  int target,
});
typedef BallRun = ({List<int> path, int? score});

const pinballBoards = <PinballBoard>[
  (
    width: 4,
    height: 4,
    points: [6, 0, 0, 6, 0, 0, 5, 0, 0, 0, 3, 0, 8, 3, 9, 8],
    fixed: {9: 2, 1: 1},
    target: 30,
  ),
  (
    width: 4,
    height: 4,
    points: [2, 0, 0, 7, 0, 0, 0, 6, 8, 0, 0, 0, 6, 5, 7, 8],
    fixed: {6: 1, 2: 1},
    target: 22,
  ),
  (
    width: 4,
    height: 4,
    points: [5, 0, 0, 0, 0, 0, 5, 0, 6, 0, 0, 2, 1, 3, 4, 7],
    fixed: {9: 1, 2: 1},
    target: 21,
  ),
  (
    width: 5,
    height: 4,
    points: [9, 0, 0, 2, 0, 2, 4, 0, 0, 5, 0, 0, 0, 0, 4, 9, 6, 1, 6, 6],
    fixed: {4: 2, 7: 1},
    target: 32,
  ),
  (
    width: 5,
    height: 4,
    points: [4, 0, 0, 0, 0, 3, 0, 0, 0, 7, 5, 0, 9, 0, 3, 7, 3, 3, 8, 2],
    fixed: {6: 1, 4: 1},
    target: 29,
  ),
  (
    width: 5,
    height: 4,
    points: [4, 0, 0, 0, 0, 0, 8, 0, 9, 5, 0, 1, 2, 0, 0, 1, 3, 1, 8, 5],
    fixed: {13: 2, 1: 1},
    target: 33,
  ),
  (
    width: 5,
    height: 5,
    points: [
      3,
      2,
      8,
      3,
      5,
      0,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
      9,
      0,
      6,
      0,
      1,
      0,
      9,
      3,
      9,
      3,
      5,
      9,
    ],
    fixed: {10: 1, 6: 1},
    target: 37,
  ),
  (
    width: 5,
    height: 5,
    points: [
      1,
      3,
      0,
      5,
      5,
      0,
      5,
      9,
      0,
      0,
      0,
      7,
      0,
      0,
      0,
      4,
      1,
      9,
      0,
      0,
      1,
      4,
      2,
      7,
      4,
    ],
    fixed: {18: 1, 5: 2},
    target: 31,
  ),
  (
    width: 5,
    height: 5,
    points: [
      7,
      1,
      2,
      0,
      7,
      0,
      8,
      4,
      9,
      0,
      0,
      6,
      0,
      9,
      0,
      0,
      0,
      4,
      0,
      0,
      2,
      8,
      3,
      1,
      1,
    ],
    fixed: {5: 1, 12: 1},
    target: 49,
  ),
  (
    width: 5,
    height: 5,
    points: [
      8,
      0,
      0,
      2,
      4,
      8,
      7,
      0,
      8,
      5,
      0,
      0,
      0,
      2,
      6,
      0,
      1,
      0,
      0,
      0,
      4,
      1,
      3,
      1,
      3,
    ],
    fixed: {1: 1, 15: 2},
    target: 26,
  ),
];

BallRun tracePinball(PinballBoard board, Map<int, int> mirrors, int column) {
  if (column < 0 ||
      column >= board.width ||
      mirrors.length != 3 ||
      mirrors.entries.any(
        (e) =>
            e.key < 0 ||
            e.key >= board.points.length ||
            board.points[e.key] != 0 ||
            board.fixed.containsKey(e.key) ||
            ![1, 2].contains(e.value),
      )) {
    return (path: const [], score: null);
  }
  var x = column, y = board.height - 1, dx = 0, dy = -1, score = 0;
  final path = <int>[];
  final visited = <(int, int, int)>{};
  while (x >= 0 && x < board.width && y >= 0 && y < board.height) {
    final cell = y * board.width + x;
    if (!visited.add((cell, dx, dy))) return (path: path, score: null);
    path.add(cell);
    score += board.points[cell];
    switch (board.fixed[cell] ?? mirrors[cell]) {
      case 1:
        (dx, dy) = (-dy, -dx);
      case 2:
        (dx, dy) = (dy, dx);
    }
    x += dx;
    y += dy;
  }
  return (path: path, score: score);
}

class PinballScreen extends StatefulWidget {
  const PinballScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<PinballScreen> createState() => _PinballScreenState();
}

class _PinballScreenState extends State<PinballScreen> {
  late final _ladder = LevelLadder(
    gameId: pinballLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: pinballBoards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _mirrors = <int, int>{};
  int _startColumn = 0;
  int? _index;
  BallRun? _run;
  bool _won = false;
  bool _settled = false;
  PinballBoard get _board => pinballBoards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _startColumn = 0;
      _mirrors.clear();
      _run = null;
      _won = false;
      _settled = false;
    });
  }

  void _mirror(int cell) {
    if (!_mirrors.containsKey(cell) && _mirrors.length == 3) return;
    setState(() {
      _run = null;
      switch (_mirrors[cell]) {
        case 1:
          _mirrors[cell] = 2;
        case 2:
          _mirrors.remove(cell);
        default:
          if (_mirrors.length < 3) _mirrors[cell] = 1;
      }
    });
    _completion.editAccepted();
  }

  Future<void> _shoot() async {
    final result = tracePinball(_board, _mirrors, _startColumn);
    setState(() {
      _run = result;
      _won = result.score == _board.target;
    });
    if (!_won) {
      await _completion.rejectBoard();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_completion.playingLevel - 1);
    } else {
      setState(() => _settled = true);
    }
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialPinballRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: L.t('spatialPinball'),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: index == null ? null : _completion.guestResult(context),
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final theme = Theme.of(context).colorScheme;
        final path = _run?.path ?? const <int>[];
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 170) / (board.height + .6),
              ),
            );
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        L.t('spatialPinballRules'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: unit * board.width,
                      height: unit * board.height,
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: board.width,
                          mainAxisSpacing: 2,
                          crossAxisSpacing: 2,
                        ),
                        itemCount: board.points.length,
                        itemBuilder: (context, cell) {
                          final points = board.points[cell];
                          final fixed = board.fixed[cell];
                          final mirror = fixed ?? _mirrors[cell];
                          return OutlinedButton(
                            key: ValueKey('pinball-mirror-$cell'),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              backgroundColor: path.contains(cell)
                                  ? theme.primaryContainer
                                  : theme.surface,
                              disabledBackgroundColor: path.contains(cell)
                                  ? theme.secondaryContainer
                                  : theme.surfaceContainerHighest,
                              disabledForegroundColor: fixed == null
                                  ? theme.onSurface
                                  : theme.primary,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(5),
                                ),
                              ),
                            ),
                            onPressed: _won || points != 0 || fixed != null
                                ? null
                                : () => _mirror(cell),
                            child: Text(
                              mirror == 1
                                  ? '/'
                                  : mirror == 2
                                  ? '\\'
                                  : points > 0
                                  ? '$points'
                                  : '·',
                              style: TextStyle(
                                color: _mirrors.containsKey(cell)
                                    ? theme.tertiary
                                    : null,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var c = 0; c < board.width; c++)
                          SizedBox(
                            width: unit,
                            height: unit * .6,
                            child: TextButton(
                              key: ValueKey('pinball-start-$c'),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: _won
                                  ? null
                                  : () {
                                      if (_startColumn == c) return;
                                      setState(() {
                                        _startColumn = c;
                                        _run = null;
                                      });
                                      _completion.editAccepted();
                                    },
                              child: Icon(
                                c == _startColumn
                                    ? Icons.arrow_upward
                                    : Icons.radio_button_unchecked,
                                size: 15,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '${L.t('level')} ${index + 1}/${pinballBoards.length} · '
                      '${L.t('spatialPinballMirrors')} ${_mirrors.length}/3 · ${_run?.score ?? '—'}/${board.target}',
                    ),
                    if (_run != null && _run?.score == null)
                      Text(L.t('navigatorDiceLoop')),
                    if (!_won)
                      FilledButton(
                        key: const ValueKey('pinball-shoot'),
                        onPressed: _mirrors.length == 3 ? _shoot : null,
                        child: Text(L.t('spatialPinballShoot')),
                      ),
                  ],
                ),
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
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shell/aux_action.dart';
import '../../../shell/game_play_surface.dart';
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

class RouteChallengeScreen extends StatefulWidget {
  const RouteChallengeScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final RouteChallenge mode;

  @override
  State<RouteChallengeScreen> createState() => _RouteChallengeScreenState();
}

class _RouteChallengeScreenState extends State<RouteChallengeScreen> {
  List<RouteChallengeBoard> get _boards => routeChallengeBoards[widget.mode]!;
  late final _ladder = LevelLadder(
    gameId: widget.mode.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  int? _index;
  int? _rejected;
  var _path = <RoutePosition>[];
  bool _settled = false;

  RouteChallengeBoard get _board => _boards[_index!];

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
      _path = [_boards[index].start];
      _rejected = null;
      _settled = false;
    });
  }

  Future<void> _pick(int cell) async {
    if (_board.won(_path) || cell == _path.last.cell) return;
    final move = _board.move(_path.last, cell);
    if (move == null) {
      setState(() => _rejected = cell);
      await _completion.rejectBoard();
      return;
    }
    setState(() {
      _path.add(move);
      _rejected = null;
    });
    if (!_board.won(_path)) {
      if (move.cell == _board.goal) {
        await _completion.rejectBoard();
      } else {
        _completion.editAccepted();
      }
      return;
    }
    final attempt = _path;
    await _completion.saveInlineWin(stars: 3);
    if (mounted && identical(attempt, _path)) {
      setState(() => _settled = true);
    }
  }

  NativeSpatialLesson _lesson() {
    final board = _boards.first;
    return NativeSpatialLesson([
      for (final count in [1, 2, board.solution.length])
        (
          explanation: count == board.solution.length
              ? "${L.t('spatialLabSolved')} ${L.t(widget.mode.rulesKey)}"
              : L.t(widget.mode.rulesKey),
          field: (_, side) => SizedBox(
            height: side,
            child: RouteChallengeField(
              board: board,
              path: board.solution.take(count).toList(growable: false),
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.mode;
    final title = L.t(mode.textKey);
    final ready = _index != null;
    final won = ready && _board.won(_path);
    return SpatialCourse(
      route: mode.route,
      ladder: _ladder,
      ready: ready,
      rule: L.t(mode.rulesKey),
      prepare: (level) => _start(level - 1),
      nativeLesson: _lesson,
      levelPreview: (level) => RouteChallengePreview(mode: mode, level: level),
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
                HudItem(
                  label: L.t('hud_moves'),
                  value: mode == RouteChallenge.leftOnly
                      ? '${_path.length - 1}/${_board.minimum}'
                      : '${_path.length - 1}',
                  widthSample: '99/99',
                  icon: Icons.route_outlined,
                ),
              ]
            : const [],
        field: (_, height) => ready
            ? RouteChallengeField(
                key: const Key('route-challenge-board'),
                board: _board,
                path: _path,
                rejected: _rejected,
                onTap: won ? null : (cell) => unawaited(_pick(cell)),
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
                    onPressed: won || _path.length <= 1
                        ? null
                        : () => setState(() {
                            _path.removeLast();
                            _rejected = null;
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
      ),
    );
  }
}

class RouteChallengePreview extends StatelessWidget {
  const RouteChallengePreview({super.key, required this.mode, this.level = 1});

  final RouteChallenge mode;
  final int level;

  @override
  Widget build(BuildContext context) {
    final boards = routeChallengeBoards[mode]!;
    final board = boards[(level - 1).clamp(0, boards.length - 1)];
    return SizedBox(
      height: 176,
      child: RouteChallengeField(board: board, path: [board.start]),
    );
  }
}

class RouteChallengeField extends StatelessWidget {
  const RouteChallengeField({
    super.key,
    required this.board,
    required this.path,
    this.rejected,
    this.onTap,
  });

  final RouteChallengeBoard board;
  final List<RoutePosition> path;
  final int? rejected;
  final ValueChanged<int>? onTap;
  static const _arrows = [
    Icons.arrow_upward,
    Icons.arrow_forward,
    Icons.arrow_downward,
    Icons.arrow_back,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final position = path.last;
    final visited = {for (final step in path) step.cell};
    final relative = board.mode == RouteChallenge.leftOnly;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math
            .min(
              (constraints.maxWidth - 12) / board.width,
              (constraints.maxHeight - 12) / board.height,
            )
            .clamp(0.0, 76.0);
        if (side <= 0) return const SizedBox.shrink();
        return Center(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Material(
              color: colors.boardLine,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: side * board.width,
                height: side * board.height,
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: board.width,
                  ),
                  itemCount: board.count,
                  itemBuilder: (context, cell) {
                    final floor = board.isFloor(cell);
                    final here = position.cell == cell;
                    final finish = board.goal == cell;
                    final fill = !floor
                        ? colors.boardLineStrong
                        : rejected == cell
                        ? colors.wrongFill
                        : here
                        ? colors.selected
                        : visited.contains(cell)
                        ? colors.cellAlt
                        : colors.cell;
                    final ink = here ? colors.onStrong : colors.onCell;
                    final content = !floor
                        ? null
                        : here || finish
                        ? Icon(
                            finish
                                ? Icons.flag_rounded
                                : relative
                                ? _arrows[position.heading]
                                : Icons.navigation_rounded,
                            color: ink,
                            size: side * .57,
                          )
                        : relative
                        ? null
                        : Text(
                            '${board.exits[cell]}',
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                    void tap() => onTap?.call(cell);
                    return Semantics(
                      button: floor && onTap != null,
                      onTap: floor && onTap != null ? tap : null,
                      label: L.f('diogenCell', {
                        'row': '${cell ~/ board.width + 1}',
                        'col': '${cell % board.width + 1}',
                        'value': finish
                            ? L.t('rbGoal')
                            : !floor
                            ? '×'
                            : relative && here
                            ? ['↑', '→', '↓', '←'][position.heading]
                            : relative
                            ? ''
                            : '${board.exits[cell]}',
                      }),
                      selected: here,
                      child: ExcludeSemantics(
                        child: Ink(
                          decoration: BoxDecoration(
                            color: fill,
                            border: Border.all(
                              color: colors.boardLine,
                              width: .5,
                            ),
                          ),
                          child: InkWell(
                            key: ValueKey('route-challenge-cell-$cell'),
                            onTap: onTap == null ? null : tap,
                            child: Center(child: content),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

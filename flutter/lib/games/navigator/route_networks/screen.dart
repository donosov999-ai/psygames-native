import 'dart:async';
import 'dart:math' as math;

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

class RouteNetworkScreen extends StatefulWidget {
  const RouteNetworkScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final NetworkMode mode;

  @override
  State<RouteNetworkScreen> createState() => _RouteNetworkScreenState();
}

class _RouteNetworkScreenState extends State<RouteNetworkScreen> {
  List<NetworkBoard> get _boards => networkBoards[widget.mode]!;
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
  var _studying = false;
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
      _studying = _boards[index] is ReverseRoute;
      _settled = false;
    });
  }

  Future<void> _pick(int action) async {
    if (_won || _studying) return;
    final board = _boards[_index!];
    final next = [..._actions, action];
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
            child: _NetworkField(
              board: board,
              studying: board is ReverseRoute && count == 0,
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
      levelPreview: (level) => RouteNetworkPreview(mode: mode, level: level),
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
            ? _NetworkField(
                key: const Key('route-network-board'),
                showLinks: true,
                studying: _studying,
                onRecall: () => setState(() => _studying = false),
                board: _boards[_index!],
                actions: _actions,
                rejected: _rejected,
                onPick: _won || _studying
                    ? null
                    : (action) => unawaited(_pick(action)),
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

class RouteNetworkPreview extends StatelessWidget {
  const RouteNetworkPreview({super.key, required this.mode, this.level = 1});
  final NetworkMode mode;
  final int level;

  @override
  Widget build(BuildContext context) {
    final boards = networkBoards[mode]!;
    return SizedBox(
      height: 176,
      child: _NetworkField(
        studying: mode == NetworkMode.reverse,
        board: boards[(level - 1).clamp(0, boards.length - 1)],
      ),
    );
  }
}

String _letter(int node) => String.fromCharCode(65 + node);

class _NetworkField extends StatelessWidget {
  const _NetworkField({
    super.key,
    required this.board,
    this.actions = const [],
    this.rejected,
    this.onPick,
    this.showLinks = false,
    this.studying = false,
    this.onRecall,
  });

  final NetworkBoard board;
  final List<int> actions;
  final int? rejected;
  final bool showLinks;
  final bool studying;
  final VoidCallback? onRecall;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final map = board;
    final move = studying && map is ReverseRoute
        ? NetworkMove(
            score: 0,
            target: map.outbound.length - 1,
            activeNodes: map.outbound,
          )
        : board.play(actions);
    final palette = GamePlaySurface.boardOf(context);
    final degreeLimit = map is PipeBudget ? map.degreeLimit : null;
    return Column(
      children: [
        if (map is RegionBorders)
          SizedBox(
            height: 64,
            width: 128,
            child: Column(
              children: [
                for (final row in map.map)
                  Expanded(
                    child: Row(
                      children: [
                        for (final letter in row.split(''))
                          Expanded(
                            child: ColoredBox(
                              color: _regionFill(palette, map.region(letter)),
                              child: Center(
                                child: FittedBox(
                                  child: Text(
                                    letter,
                                    style: TextStyle(
                                      color: palette.onCell,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1.45,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final size = constraints.biggest;
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _NetworkPainter(board, move, palette),
                        ),
                      ),
                      for (final (i, point) in board.points.indexed)
                        _node(context, size, i, point, move),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        Text(
          '${move.score} / ${move.target}'
          '${degreeLimit == null ? '' : '   ↔ ≤ $degreeLimit'}',
        ),
        if (board is ReverseRoute && showLinks)
          Visibility(
            visible: studying,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: FilledButton.tonal(
              key: const Key('network-start-recall'),
              onPressed: onRecall,
              child: Text(L.t('networkRecall')),
            ),
          ),
        if (board.selectLinks && showLinks)
          for (var start = 0; start < board.links.length; start += 5)
            Row(
              children: [
                for (
                  var index = start;
                  index < math.min(start + 5, board.links.length);
                  index++
                )
                  Expanded(child: _link(context, index, move)),
              ],
            ),
      ],
    );
  }

  static Color _regionFill(GameColors palette, int index) {
    final accents = [
      palette.correct, palette.hint, palette.selected,
      palette.warning, palette.link, palette.wrongInk,
    ];
    return Color.lerp(palette.cell, accents[index % accents.length], .34)!;
  }

  Widget _node(
    BuildContext context,
    Size size,
    int index,
    Point point,
    NetworkMove move,
  ) {
    final palette = GamePlaySurface.boardOf(context);
    final map = board;
    final blocked =
        map is LayerCrossing &&
        map.layers[index ~/ map.width][index % map.width] == '#';
    final active = move.activeNodes.contains(index);
    final failed = !board.selectLinks && rejected == index;
    final radius = _nodeRadius(board, size);
    final center = _at(size, point);
    final numbers = map is NumberedDrawing
        ? [
            for (final (i, point) in map.vertices.indexed)
              if (point == map.points[index]) i + 1,
          ].join('/')
        : null;
    final ordinal = studying && active
        ? move.activeNodes.indexOf(index) + 1
        : null;
    final icon = ordinal != null
        ? null
        : index == board.finish
        ? Icons.flag_outlined
        : index == board.start
        ? Icons.play_arrow
        : map is CheckpointRoute && map.checkpoint == index
        ? Icons.diamond_outlined
        : blocked
        ? Icons.close
        : null;
    final fill = failed
        ? palette.wrongFill
        : active
        ? palette.selectionFill
        : map is RegionBorders
        ? _regionFill(palette, index)
        : palette.cellAlt;
    final textColor = failed ? palette.wrongInk : palette.onCell;
    final button = Semantics(
      button: onPick != null && !board.selectLinks,
      label: _letter(index),
      child: Material(
        shape: CircleBorder(side: BorderSide(color: palette.boardLine)),
        color: fill,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('network-node-$index'),
          onTap: board.selectLinks || onPick == null
              ? null
              : () => onPick!(index),
          child: Center(
            child: icon == null
                ? Text(
                    numbers ?? ordinal?.toString() ?? _letter(index),
                    style: TextStyle(color: textColor, fontSize: radius),
                  )
                : Icon(icon, size: radius * 1.3, color: textColor),
          ),
        ),
      ),
    );
    return Positioned(
      left: center.dx - radius,
      top: center.dy - radius,
      width: radius * 2,
      height: radius * 2,
      child: button,
    );
  }

  Widget _link(BuildContext context, int index, NetworkMove move) {
    final link = board.links[index];
    final palette = GamePlaySurface.boardOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FilledButton.tonal(
        key: ValueKey('network-link-$index'),
        onPressed: onPick == null ? null : () => onPick!(index),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: rejected == index
              ? palette.wrongFill
              : move.usedLinks.contains(index)
              ? palette.selectionFill
              : null,
          foregroundColor: rejected == index
              ? palette.wrongInk
              : move.usedLinks.contains(index)
              ? palette.onCell
              : null,
        ),
        child: Text(
          '${_letter(link.a)}${_letter(link.b)}${link.value > 0 && board is! ComplementLinks ? ' · ${link.value}' : ''}',
        ),
      ),
    );
  }
}

Offset _at(Size size, Point point) =>
    Offset(point.x * size.width, point.y * size.height);

double _nodeRadius(NetworkBoard board, Size size) => board is LayerCrossing
    ? math.min(
        20,
        math.min(size.width / board.width, size.height / board.layers.length) *
            0.40,
      )
    : math.min(20, size.shortestSide * 0.11);

class _NetworkPainter extends CustomPainter {
  const _NetworkPainter(this.board, this.move, this.palette);
  final NetworkBoard board;
  final NetworkMove move;
  final GameColors palette;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = _nodeRadius(board, size);
    final use = Paint()
      ..color = palette.inkPlaced
      ..strokeWidth = 4;
    final rail = board is RailFlow;
    final complement = board is ComplementLinks;
    for (final (i, link) in board.links.indexed) {
      final used = move.usedLinks.contains(i);
      if ((board is RegionBorders || (complement && link.value == 0)) &&
          !used) {
        continue;
      }
      final a = _at(size, board.points[link.a]);
      final b = _at(size, board.points[link.b]);
      final vector = b - a;
      if (vector.distance == 0) continue;
      final normal = vector / vector.distance;
      final tip = b - normal * (radius + 3);
      final flow = rail ? move.flow[i] : 0;
      final line = Paint()
        ..color = used || flow > 0 ? palette.inkPlaced : palette.boardLineStrong
        ..strokeWidth = used || flow > 0 ? 3 : 1.5;
      if (link.value < 0) {
        final crossing = Offset.lerp(a, b, 0.5)!;
        final mark = Paint()
          ..color = palette.wrong
          ..strokeWidth = 3;
        canvas.drawLine(
          crossing - const Offset(4, 4),
          crossing + const Offset(4, 4),
          mark,
        );
        canvas.drawLine(
          crossing - const Offset(4, -4),
          crossing + const Offset(4, -4),
          mark,
        );
      } else {
        canvas.drawLine(a, b, line);
      }
      if (rail) {
        final side = Offset(-normal.dy, normal.dx);
        final wing = tip - normal * 8;
        canvas.drawLine(tip, wing + side * 5, line);
        canvas.drawLine(tip, wing - side * 5, line);
      }
      if (link.value > 0 && !complement) {
        final text = TextPainter(
          text: TextSpan(
            text: rail ? '$flow/${link.value}' : '${link.value}',
            style: TextStyle(
              color: palette.onCell,
              backgroundColor: palette.cell,
              fontSize: 12,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(
          canvas,
          Offset.lerp(a, b, 0.5)! - Offset(text.width / 2, text.height / 2),
        );
        text.dispose();
      }
    }
    for (var i = 1; i < move.activeNodes.length; i++) {
      canvas.drawLine(
        _at(size, board.points[move.activeNodes[i - 1]]),
        _at(size, board.points[move.activeNodes[i]]),
        use,
      );
    }
  }

  @override
  bool shouldRepaint(_NetworkPainter oldDelegate) =>
      oldDelegate.move != move ||
      oldDelegate.board != board ||
      oldDelegate.palette != palette;
}

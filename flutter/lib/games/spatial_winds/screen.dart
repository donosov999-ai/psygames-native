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
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../diogen/board_completion.dart';

const fourWindsRoute = '/games/spatial-four-winds';
const fourWindsLevelKey = 'spatial_four_winds';

typedef WindBoard = ({int width, int height, Map<int, int> clues});
typedef WindRay = ({int clue, int end});

const windBoards = <WindBoard>[
  (width: 3, height: 3, clues: {1: 4, 6: 1, 8: 1}),
  (width: 3, height: 3, clues: {0: 1, 1: 1, 8: 4}),
  (width: 4, height: 3, clues: {0: 1, 1: 1, 7: 3, 11: 3}),
  (width: 4, height: 3, clues: {2: 1, 5: 3, 8: 2, 10: 2}),
  (width: 4, height: 4, clues: {4: 2, 10: 3, 13: 4, 15: 3}),
  (width: 4, height: 4, clues: {1: 5, 8: 3, 10: 2, 11: 2}),
  (width: 4, height: 4, clues: {0: 3, 2: 3, 3: 3, 9: 3}),
  (width: 5, height: 4, clues: {1: 1, 4: 2, 8: 4, 11: 4, 17: 4}),
  (width: 5, height: 4, clues: {1: 6, 8: 2, 12: 2, 15: 2, 18: 3}),
  (width: 5, height: 4, clues: {1: 4, 6: 4, 13: 4, 16: 2, 18: 1}),
];

List<int>? windCells(WindBoard board, WindRay ray) {
  if (!board.clues.containsKey(ray.clue) ||
      ray.end < 0 ||
      ray.end >= board.width * board.height) {
    return null;
  }
  final x = ray.clue % board.width;
  final y = ray.clue ~/ board.width;
  final dx = ray.end % board.width - x;
  final dy = ray.end ~/ board.width - y;
  if ((dx == 0) == (dy == 0)) return null;
  final cells = <int>[];
  for (var n = 1; n <= dx.abs() + dy.abs(); n++) {
    final cell = (y + dy.sign * n) * board.width + x + dx.sign * n;
    if (board.clues.containsKey(cell)) return null;
    cells.add(cell);
  }
  return cells;
}

bool validWindRays(
  WindBoard board,
  List<WindRay> rays, {
  bool complete = false,
}) {
  final covered = <int>{};
  final totals = <int, int>{};
  for (final ray in rays) {
    final cells = windCells(board, ray);
    if (cells == null || cells.any(covered.contains)) return false;
    covered.addAll(cells);
    final length = (totals[ray.clue] ?? 0) + cells.length;
    if (length > board.clues[ray.clue]!) return false;
    totals[ray.clue] = length;
  }
  return !complete ||
      (covered.length + board.clues.length == board.width * board.height &&
          board.clues.entries.every(
            (entry) => totals[entry.key] == entry.value,
          ));
}

class FourWindsScreen extends StatefulWidget {
  const FourWindsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<FourWindsScreen> createState() => _FourWindsScreenState();
}

class _FourWindsScreenState extends State<FourWindsScreen> {
  late final _ladder = LevelLadder(
    gameId: fourWindsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: windBoards.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  final _history = <List<WindRay>>[];
  List<WindRay> _rays = [];
  int? _index;
  int? _selected;
  WindBoard get _board => windBoards[_index!];
  bool get _won => validWindRays(_board, _rays, complete: true);

  @override
  void initState() {
    super.initState();
    _load();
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
      _rays = [];
      _history.clear();
      _selected = null;
    });
  }

  List<WindRay>? _candidate(int cell) {
    final clue = _selected;
    if (clue == null || _board.clues.containsKey(cell)) return null;
    final ray = (clue: clue, end: cell);
    final cells = windCells(_board, ray);
    if (cells == null) return null;
    final sameDirection = _rays.where(
      (old) => old.clue == clue && windCells(_board, old)!.first == cells.first,
    );
    final revised = [
      for (final old in _rays)
        if (!sameDirection.contains(old)) old,
      if (!sameDirection.contains(ray)) ray,
    ];
    return validWindRays(_board, revised) ? revised : null;
  }

  Future<void> _press(int cell) async {
    if (_won) return;
    if (_board.clues.containsKey(cell)) {
      setState(() => _selected = _selected == cell ? null : cell);
      return;
    }
    final revised = _candidate(cell);
    if (revised == null) return;
    setState(() {
      _history.add(_rays);
      _rays = revised;
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_ladder.level - 1);
    } else {
      setState(() {});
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
    rule: L.t('spatialFourWindsRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _windLesson,
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final won = ready && _won;
    return GameShell(
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      title: L.t('spatialFourWinds'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialFourWinds'),
        ruleKey: 'spatialFourWindsRules',
      ),
      toolbar: won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (!ready) return const Center(child: CircularProgressIndicator());
        final board = _board;
        final covered = {for (final ray in _rays) ...windCells(board, ray)!};
        return LayoutBuilder(
          builder: (context, constraints) {
            final step = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / board.width,
                (height - 135) / board.height,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      L.t('spatialFourWindsRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  WindPuzzleField(
                    board: board,
                    rays: _rays,
                    selected: _selected,
                    step: step,
                    canPick: (cell) =>
                        !won &&
                        (board.clues.containsKey(cell) ||
                            _candidate(cell) != null),
                    onPick: _press,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${L.t('level')} ${_index! + 1}/${windBoards.length} · '
                    '${covered.length}/${board.width * board.height - board.clues.length}',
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
                      : () => setState(() => _rays = _history.removeLast()),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won ? null : () => _start(_index!),
                ),
              ],
            )
          : null,
    );
  }
}

class WindPuzzleField extends StatelessWidget {
  const WindPuzzleField({
    super.key,
    required this.board,
    required this.rays,
    required this.step,
    this.selected,
    this.canPick,
    this.onPick,
  });

  final WindBoard board;
  final List<WindRay> rays;
  final double step;
  final int? selected;
  final bool Function(int)? canPick;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final covered = {for (final ray in rays) ...windCells(board, ray)!};
    return SizedBox(
      width: board.width * step,
      height: board.height * step,
      child: CustomPaint(
        foregroundPainter: _RayPainter(
          List.of(rays),
          board.width,
          step,
          colors.link,
          colors.onCell,
          selected,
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
          itemBuilder: (_, cell) {
            final clue = board.clues[cell];
            final focused = selected == cell;
            final enabled = canPick?.call(cell) == true;
            final traced = covered.contains(cell);
            final fill = focused
                ? colors.selected
                : clue != null
                ? colors.cellAlt
                : traced
                ? Color.lerp(colors.cell, colors.link, .20)!
                : enabled
                ? Color.lerp(colors.cell, colors.link, .10)!
                : colors.cell;
            final ink = focused ? colors.onStrong : colors.onCell;
            final spent = rays
                .where((ray) => ray.clue == cell)
                .fold(0, (sum, ray) => sum + windCells(board, ray)!.length);
            return OutlinedButton(
              key: ValueKey('spatial-wind-$cell'),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: fill,
                foregroundColor: ink,
                disabledBackgroundColor: fill,
                disabledForegroundColor: ink,
                side: BorderSide(
                  width: focused ? 2 : 1,
                  color: focused ? colors.link : colors.boardLine,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: enabled && onPick != null ? () => onPick!(cell) : null,
              child: clue == null
                  ? enabled && !traced
                        ? Icon(Icons.circle, size: 5, color: colors.link)
                        : const SizedBox.shrink()
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.air_rounded,
                          size: (step * .28).clamp(10.0, 30.0),
                        ),
                        Text(
                          '$spent/$clue',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

NativeSpatialLesson _windLesson() {
  const board = (width: 3, height: 2, clues: {0: 3, 4: 1});
  const right = (clue: 0, end: 2),
      down = (clue: 0, end: 3),
      last = (clue: 4, end: 5);
  SpatialLessonFrame frame(String explanation, List<WindRay> rays, int clue) =>
      (
        explanation: explanation,
        field: (_, side) => Center(
          child: WindPuzzleField(
            board: board,
            rays: rays,
            selected: clue,
            step: side / 3,
          ),
        ),
      );
  return NativeSpatialLesson([
    frame(L.t('spatialWindLessonCount'), [right], 0),
    frame(L.t('spatialWindLessonSplit'), [right, down], 0),
    frame(L.t('spatialWindLessonFinish'), [right, down, last], 4),
  ]);
}

class _RayPainter extends CustomPainter {
  const _RayPainter(
    this.rays,
    this.width,
    this.step,
    this.color,
    this.focusColor,
    this.focus,
  );
  final List<WindRay> rays;
  final int width;
  final double step;
  final Color color;
  final Color focusColor;
  final int? focus;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = (step * .06).clamp(2.0, 5.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    Offset center(int cell) =>
        Offset((cell % width + .5) * step, (cell ~/ width + .5) * step);
    for (final ray in rays) {
      final from = center(ray.clue), to = center(ray.end);
      final along = (to - from) / (to - from).distance;
      final cross = Offset(-along.dy, along.dx);
      final head = to + along * (step * .13);
      final back = head - along * (step * .16);
      final start = from + along * (step * .50);
      paint.color = ray.clue == focus ? focusColor : color;
      canvas.drawLine(start, head, paint);
      canvas.drawPath(
        Path()
          ..moveTo(
            (back + cross * (step * .09)).dx,
            (back + cross * (step * .09)).dy,
          )
          ..lineTo(head.dx, head.dy)
          ..lineTo(
            (back - cross * (step * .09)).dx,
            (back - cross * (step * .09)).dy,
          ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RayPainter old) =>
      old.rays != rays ||
      old.width != width ||
      old.step != step ||
      old.color != color ||
      old.focusColor != focusColor ||
      old.focus != focus;
}

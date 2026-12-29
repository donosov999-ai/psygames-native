import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui show Picture, PictureRecorder;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_colors.dart';
import '../../shell/app_haptics.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/shared_state.dart';
import '../../shell/shared_level_store.dart';
import '../sorting_hub/procedural_course.dart';
import 'fruit.dart';
import 'fruit_screen.dart';
import 'model.dart';

class FallingBlocksScreen extends StatefulWidget {
  const FallingBlocksScreen({
    super.key,
    required this.state,
    required this.mode,
  });
  final SharedState state;
  final FallingMode mode;

  @override
  State<FallingBlocksScreen> createState() => _FallingBlocksScreenState();
}

class _FallingBlocksScreenState extends State<FallingBlocksScreen>
    with SingleTickerProviderStateMixin {
  late final _course = RankedSortingCourse.withLadder(
    widget.state,
    LevelLadder(
      gameId: widget.mode.id,
      store: SharedLevelStore(widget.state),
      maxLevel: widget.mode.goals.length,
      sessionType: 'falling_blocks',
      sessionMode: widget.mode.name,
      onEarnedVictoryCue: _feedback.victory,
    ),
  );
  late final _recordKey = SharedState.gamePreferenceKey(
    '${widget.mode.id}_record',
  );
  late final _motion = AnimationController(vsync: this);
  late final _feedback = AnswerFeedback(widget.state);
  late final _haptics = AppHaptics(widget.state);
  late FallingBoard _board;
  FallingTurn? _turn;
  var _lane = 2;
  bool _loaded = false;
  int get _goal => widget.mode.goalAt(_course.level);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = await _course.load();
    if (!mounted) return;
    _board = FallingBoard.restore(widget.mode, saved) ?? _fresh();
    _chooseLane();
    setState(() => _loaded = true);
    _checkResult();
  }

  FallingBoard _fresh() => FallingBoard.course(widget.mode, _course.level);

  void _chooseLane() {
    _lane = _lane.clamp(0, _board.maxLane);
    if (_board.landing(_lane) != null) return;
    for (var lane = 0; lane <= _board.maxLane; lane++) {
      if (_board.landing(lane) != null) {
        _lane = lane;
        return;
      }
    }
  }

  void _save(FallingBoard board) {
    _course.save(
      board.toJson(),
      record: () async {
        if (board.score > _best) {
          await widget.state.set(_recordKey, '${board.score}');
        }
      },
    );
  }

  void _checkResult() {
    final won = _board.score >= _goal;
    if (!won && !_board.over) return;
    final result = _course.finish(won: won, score: _board.score);
    setState(() {});
    unawaited(
      result.whenComplete(() {
        if (mounted) setState(() {});
      }),
    );
  }

  int get _best => int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0;

  void _restart() => _redeal();

  void _redeal({bool next = false, int? level}) {
    if (_turn != null || (_course.passed != null && !_course.settled)) return;
    if (level == null) {
      _course.begin(next: next);
    } else {
      _course.pick(level);
    }
    setState(() {
      _board = _fresh();
      _chooseLane();
    });
    _save(_board);
  }

  Future<void> _drop() async {
    if (_turn != null || _board.over || _course.passed != null) return;
    final turn = _board.drop(_lane);
    if (turn == null) return;
    _save(turn.next);
    final sand = widget.mode == FallingMode.sand;
    final reduceSandMotion =
        sand &&
        (MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.accessibleNavigationOf(context));
    if (!reduceSandMotion) {
      setState(() => _turn = turn);
      _motion.duration = sand
          ? SandPlayback(turn).duration
          : Duration(milliseconds: turn.settling.isEmpty ? 320 : 650);
      await _motion
          .forward(from: 0)
          .orCancel
          .onError<TickerCanceled>((_, _) {});
    }
    if (!mounted) return;
    setState(() {
      _board = turn.next;
      _turn = null;
      _chooseLane();
    });
    if (turn.bonus > 0) {
      unawaited(_feedback.show('fall', 'fall'));
    } else {
      unawaited(_haptics.hit());
    }
    _checkResult();
  }

  void _select(int lane) {
    if (_turn == null && !_board.over) {
      setState(() => _lane = lane.clamp(0, _board.maxLane));
    }
  }

  void _lesson() {
    final example = fallingSample(widget.mode);
    final lane = widget.mode == FallingMode.numbers ? 2 : 3;
    final turn = example.drop(lane)!;
    final sand = widget.mode == FallingMode.sand;
    LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('fallMode_${widget.mode.name}'),
          rule: L.t('fallRule_${widget.mode.name}'),
          steps: [
            LessonStep(text: L.t('fallTeachChoose')),
            LessonStep(text: L.t(sand ? 'fallTeachSand' : 'fallTeachNumbers')),
          ],
          board: (_, _, shown) => Center(
            child: AspectRatio(
              aspectRatio: example.mode.width / example.mode.height,
              child: FallingField(
                board: shown > 0 ? turn.next : example,
                lane: shown > 0 ? null : lane,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _motion.dispose();
    unawaited(_feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final board = _board;
    final turn = _turn;
    final mode = widget.mode;
    final colors = Theme.of(context).colorScheme;
    final ended = _course.passed != null;
    return GameShell(
      title: L.t('fallMode_${mode.name}'),
      onLesson: _lesson,
      playLevel: (level) async => _redeal(level: level),
      pauseActions: [
        if (turn == null)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.restart_alt,
            onPressed: _restart,
          ),
      ],
      hud: [
        HudItem(
          label: L.t('blockScore'),
          value: '${board.score} / $_goal',
          widthSample: mode == FallingMode.sand ? '8888 / 8888' : null,
          icon: Icons.stars_outlined,
        ),
        HudItem(
          label: L.t('hud_best'),
          value: '${max(_best, board.score)}',
          icon: Icons.emoji_events_outlined,
        ),
      ],
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const Key('fall-drop'),
            icon: Icons.arrow_downward,
            label: L.t('fallDrop'),
            onPressed: !ended && turn == null && board.landing(_lane) != null
                ? _drop
                : null,
          ),
        ],
      ),
      toolbar: _course.result(board.score, () => _redeal(next: true)),
      field: (_, height) => CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: min(
                352,
                max(190, (height - 104) * mode.width / mode.height),
              ),
            ),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(L.t('eyeStereoNext')),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 46,
                        height: 30,
                        child: CustomPaint(
                          painter: _NextPiece(mode, board.upcoming),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                AspectRatio(
                  key: const Key('fall-board'),
                  aspectRatio: mode.width / mode.height,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedBuilder(
                      animation: _motion,
                      builder: (_, _) => FallingField(
                        board: board,
                        lane: ended ? null : _lane,
                        turn: turn,
                        progress: _motion.value,
                        onSelect: turn == null && !ended ? _select : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

FallingBoard fallingSample(FallingMode mode) {
  const seed = 50;
  final sample = FallingBoard(mode, seed);
  final cells = sample.cells.toList();
  final bottom = (mode.height - 1) * mode.width;
  if (mode == FallingMode.numbers) {
    cells[bottom + 1] = 2;
    cells[bottom + 2] = sample.piece.value;
    cells[bottom + 3] = 8;
  } else {
    for (var row = mode.height - 5; row < mode.height; row++) {
      for (var x = 0; x < mode.width; x++) {
        if (x < 4 + (row - mode.height + 5) ||
            x >= 23 - (row - mode.height + 5)) {
          cells[row * mode.width + x] = x < 10 ? 3 : 2;
        }
      }
    }
  }
  return FallingBoard(mode, seed, cells: cells);
}

class FallingPreview extends StatelessWidget {
  const FallingPreview({super.key, required this.mode, this.level});
  final FallingMode mode;
  final int? level;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: AspectRatio(
        aspectRatio: mode.width / mode.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: mode == FallingMode.fruit
              ? FruitField(
                  board: level == null ? fruitSample() : fruitCourse(level!),
                )
              : FallingField(
                  board: level == null
                      ? fallingSample(mode)
                      : FallingBoard.course(mode, level!),
                  lane: null,
                ),
        ),
      ),
    ),
  );
}

class FallingField extends StatelessWidget {
  const FallingField({
    super.key,
    required this.board,
    this.lane,
    this.turn,
    this.progress = 0,
    this.onSelect,
  });
  final FallingBoard board;
  final int? lane;
  final FallingTurn? turn;
  final double progress;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      CustomPaint(
        painter: _FallingPainter(
          board,
          lane,
          turn,
          progress,
          Theme.of(context).colorScheme,
        ),
      ),
      if (onSelect != null)
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (var index = 0; index < board.mode.lanes; index++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: lane == index,
                    label: L.f('teachCol', {'n': '${index + 1}'}),
                    child: GestureDetector(
                      key: ValueKey('fall-lane-$index'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect!(index),
                    ),
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

/// Visual timing only. A clear gets a short separate beat while the gameplay
/// data and scoring keep the exact same settling order.
class SandPlayback {
  SandPlayback(this.turn)
    : _clears = {for (final clear in turn.sandClears) clear.frame: clear};

  final FallingTurn turn;
  final Map<int, SandClear> _clears;
  static const fallMs = 345;
  static const clearMs = 175;
  int get _stepMs => (240 ~/ max(1, turn.settling.length)).clamp(15, 42);
  Duration get duration => Duration(
    milliseconds:
        fallMs + _stepMs * turn.settling.length + clearMs * _clears.length,
  );

  ({double fall, int? frame, SandClear? clear, double flash}) sample(
    double progress,
  ) {
    var time = progress * duration.inMilliseconds;
    if (time < fallMs) {
      return (fall: time / fallMs, frame: null, clear: null, flash: 0);
    }
    time -= fallMs;
    for (var index = 0; index < turn.settling.length; index++) {
      if (_clears[index] case final clear?) {
        if (time < clearMs) {
          return (fall: 1, frame: index, clear: clear, flash: time / clearMs);
        }
        time -= clearMs;
      }
      if (time < _stepMs) return (fall: 1, frame: index, clear: null, flash: 0);
      time -= _stepMs;
    }
    return (fall: 1, frame: turn.settling.length - 1, clear: null, flash: 0);
  }
}

/// Fine rounded grains on top of a smooth bed. The logical cells do not
/// change; the outline interpolates their visible edges in the renderer.
abstract final class _SandTexture {
  static const _side = 8;
  static final _patterns = <(int, int), ui.Picture>{};

  static ui.Picture _pattern(Color tint, int seed) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint();
    for (var y = 0; y < _side; y++) {
      for (var x = 0; x < _side; x++) {
        final hash = ((x + y * 17 + seed * 131) * 0x119de1f3) & 0x7fffffff;
        final shade = ((hash ^ (hash >> 9)) % 13) - 6;
        final rx = ((hash >> 8) & 31) / 31;
        final ry = ((hash >> 16) & 31) / 31;
        paint.color = Color.lerp(
          tint,
          shade < 0 ? Colors.black : Colors.white,
          shade.abs() * (shade < 0 ? .052 : .034),
        )!;
        canvas.drawCircle(
          Offset(x + .28 + rx * .44, y + .28 + ry * .44),
          .22 + ((hash >> 22) & 7) * .021,
          paint,
        );
      }
    }
    return recorder.endRecording();
  }

  static void draw(
    Canvas canvas,
    Rect box,
    int color,
    int seed, {
    bool tile = false,
  }) {
    final palette = FallingPiecePalette.sand[color - 1];
    if (tile) canvas.drawRect(box, Paint()..color = palette);
    canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(box.width / _side, box.height / _side)
      ..drawPicture(
        _patterns.putIfAbsent((
          color,
          seed % 16,
        ), () => _pattern(palette, seed % 16)),
      )
      ..restore();
  }

  static void drawBed(
    Canvas canvas,
    List<int> cells,
    int w,
    double dx,
    double dy,
  ) {
    final occupied = <int>[
      for (final (index, cell) in cells.indexed)
        if (cell != 0) index,
    ];
    if (occupied.isEmpty) return;
    canvas.save();
    canvas.clipPath(_outline(occupied, (i) => cells[i] != 0, w, dx, dy));
    Rect boxAt(int i) => Rect.fromLTWH((i % w) * dx, (i ~/ w) * dy, dx, dy);
    // Backfill the rounded joins between colors; the overall silhouette
    // clips the underpaint, so it cannot reintroduce the grid at the edge.
    final paint = Paint();
    for (final i in occupied) {
      paint.color = FallingPiecePalette.sand[cells[i] - 1];
      canvas.drawRect(boxAt(i).inflate(max(dx, dy) * .26), paint);
    }
    for (var color = 1; color <= FallingPiecePalette.sand.length; color++) {
      final grains = <int>[
        for (final i in occupied)
          if (cells[i] == color) i,
      ];
      if (grains.isEmpty) continue;
      final outline = _outline(grains, (i) => cells[i] == color, w, dx, dy);
      canvas.drawPath(
        outline,
        Paint()..color = FallingPiecePalette.sand[color - 1],
      );
      canvas.save();
      canvas.clipPath(outline);
      for (final i in grains) {
        draw(canvas, boxAt(i), color, i * 23 + (i ~/ w) * 19);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  static Path _outline(
    List<int> grains,
    bool Function(int) contains,
    int w,
    double dx,
    double dy,
  ) {
    final stride = w + 1;
    final edges = <int, List<int>>{};
    void edge(int from, int to) => (edges[from] ??= []).add(to);
    for (final i in grains) {
      final x = i % w;
      final y = i ~/ w;
      final top = y * stride + x;
      final bottom = top + stride;
      if (i < w || !contains(i - w)) edge(top, top + 1);
      if (x == w - 1 || !contains(i + 1)) edge(top + 1, bottom + 1);
      if (y == FallingMode.sand.height - 1 || !contains(i + w)) {
        edge(bottom + 1, bottom);
      }
      if (x == 0 || !contains(i - 1)) edge(bottom, top);
    }
    int heading(int step) => step == 1
        ? 0
        : step == stride
        ? 1
        : step == -1
        ? 2
        : 3;
    int next(int from, int? previous) {
      final options = edges[from]!;
      var best = 0;
      if (previous != null && options.length > 1) {
        final incoming = heading(from - previous);
        int rank(int to) => switch ((heading(to - from) - incoming) % 4) {
          3 => 0, // Join grains that touch at a corner in the artwork only.
          0 => 1,
          1 => 2,
          _ => 3,
        };
        for (var i = 1; i < options.length; i++) {
          if (rank(options[i]) < rank(options[best])) best = i;
        }
      }
      final destination = options.removeAt(best);
      if (options.isEmpty) edges.remove(from);
      return destination;
    }

    Offset at(int vertex) =>
        Offset((vertex % stride) * dx, (vertex ~/ stride) * dy);
    final path = Path()..fillType = PathFillType.evenOdd;
    while (edges.isNotEmpty) {
      final start = edges.keys.first;
      var previous = start;
      var current = next(start, null);
      final loop = <int>[start];
      while (current != start) {
        loop.add(current);
        final to = next(current, previous);
        previous = current;
        current = to;
      }
      // Averaging adjacent steps turns a regular stair-step into a diagonal.
      // Short isolated grains keep their volume and just get rounded corners.
      final smooth = [
        for (var i = 0; i < loop.length; i++)
          if (loop.length <= 6)
            at(loop[i])
          else
            (at(loop[(i - 1) % loop.length]) +
                    at(loop[i]) * 2 +
                    at(loop[(i + 1) % loop.length])) *
                .25,
      ];
      for (var i = 0; i < smooth.length; i++) {
        final corner = smooth[i];
        final entry = Offset.lerp(
          corner,
          smooth[(i - 1) % smooth.length],
          .43,
        )!;
        final exit = Offset.lerp(corner, smooth[(i + 1) % smooth.length], .43)!;
        if (i == 0) {
          path.moveTo(entry.dx, entry.dy);
        } else {
          path.lineTo(entry.dx, entry.dy);
        }
        path.quadraticBezierTo(corner.dx, corner.dy, exit.dx, exit.dy);
      }
      path.close();
    }
    return path;
  }
}

void _drawTile(
  Canvas canvas,
  Rect box,
  FallingMode mode,
  int value, {
  double alpha = 1,
  bool ghost = false,
  int textureSeed = 0,
}) {
  final paint = Paint();
  final sand = mode == FallingMode.sand;
  final color = sand
      ? FallingPiecePalette.sand[value - 1]
      : FallingPiecePalette.numbers[(value.bitLength - 2) %
            FallingPiecePalette.numbers.length];
  paint.color = color.withValues(alpha: alpha);
  if (sand) {
    if (ghost) {
      canvas.drawRect(box, paint);
    } else {
      _SandTexture.draw(canvas, box, value, textureSeed, tile: true);
    }
  } else {
    final shape = RRect.fromRectAndRadius(
      box.deflate(box.width * .035),
      Radius.circular(box.width * .16),
    );
    if (ghost) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
    }
    canvas.drawRRect(shape, paint);
    if (!ghost) {
      final label = TextPainter(
        text: TextSpan(
          text: '$value',
          style: TextStyle(
            color: Colors.white,
            fontSize: box.width * (value < 1000 ? .43 : .26),
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: box.width);
      canvas.save();
      canvas.clipRect(box);
      label.paint(
        canvas,
        box.center - Offset(label.width / 2, label.height / 2),
      );
      canvas.restore();
    }
  }
}

class _NextPiece extends CustomPainter {
  const _NextPiece(this.mode, this.piece);
  final FallingMode mode;
  final FallingPiece piece;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = piece.cells.map((c) => c.x).reduce(max) + 1;
    final rows = piece.cells.map((c) => c.y).reduce(max) + 1;
    final unit = min(size.width / columns, size.height / rows);
    final offset = Offset(
      (size.width - columns * unit) / 2,
      (size.height - rows * unit) / 2,
    );
    for (final c in piece.cells) {
      _drawTile(
        canvas,
        Rect.fromLTWH(
          offset.dx + c.x * unit,
          offset.dy + c.y * unit,
          unit,
          unit,
        ),
        mode,
        piece.value,
        textureSeed: c.x * 23 + c.y * 19,
      );
    }
  }

  @override
  bool shouldRepaint(_NextPiece old) => old.piece != piece || old.mode != mode;
}

class _FallingPainter extends CustomPainter {
  const _FallingPainter(
    this.board,
    this.lane,
    this.turn,
    this.progress,
    this.colors,
  );
  final FallingBoard board;
  final int? lane;
  final FallingTurn? turn;
  final double progress;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final mode = board.mode;
    final dx = size.width / mode.width;
    final dy = size.height / mode.height;
    final paint = Paint()..color = colors.surfaceContainerLowest;
    canvas.drawRect(Offset.zero & size, paint);
    paint
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    if (mode == FallingMode.numbers) {
      for (var col = mode.grain; col < mode.width; col += mode.grain) {
        canvas.drawLine(
          Offset(col * dx, 0),
          Offset(col * dx, size.height),
          paint,
        );
      }
      for (var row = 1; row < mode.height; row++) {
        canvas.drawLine(
          Offset(0, row * dy),
          Offset(size.width, row * dy),
          paint,
        );
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(11),
        ),
        Paint()
          ..color = colors.primary.withValues(alpha: .48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    if (lane != null) {
      paint.color = colors.primary.withValues(
        alpha: mode == FallingMode.sand ? .05 : .1,
      );
      final span = (board.piece.cells.map((p) => p.x).reduce(max) + 1) * dx;
      canvas.drawRect(
        Rect.fromLTWH(lane! * mode.grain * dx, 0, span, size.height),
        paint,
      );
    }
    final sandFrame = mode == FallingMode.sand && turn != null
        ? SandPlayback(turn!).sample(progress)
        : null;
    final settled = sandFrame != null
        ? sandFrame.frame != null
        : turn != null && progress > .62 && turn!.settling.isNotEmpty;
    final frames = turn?.settling;
    final frame =
        sandFrame?.frame ??
        (settled ? (((progress - .62) / .38) * frames!.length).floor() : 0);
    final cells = settled
        ? frame >= frames!.length
              ? turn!.next.cells
              : frames[frame]
        : board.cells;
    if (mode == FallingMode.sand) {
      _SandTexture.drawBed(canvas, cells, mode.width, dx, dy);
    } else {
      for (final (index, value) in cells.indexed) {
        if (value == 0) continue;
        _drawTile(
          canvas,
          Rect.fromLTWH(
            (index % mode.width) * dx,
            (index ~/ mode.width) * dy,
            dx,
            dy,
          ),
          mode,
          value,
        );
      }
    }
    if (sandFrame?.clear case final clear?) {
      _drawSandClear(canvas, clear, sandFrame!.flash, dx, dy);
    }
    if (lane == null || settled) return;
    final shape = board.piece;
    final landing = turn?.landing ?? board.landing(lane!);
    if (landing == null) return;
    void figure(double y, {double alpha = 1, bool ghost = false}) {
      for (final p in shape.cells) {
        _drawTile(
          canvas,
          Rect.fromLTWH(
            (lane! * mode.grain + p.x) * dx,
            (y + p.y) * dy,
            dx,
            dy,
          ),
          mode,
          shape.value,
          alpha: alpha,
          ghost: ghost,
          textureSeed: p.x * 23 + p.y * 19,
        );
      }
    }

    if (turn == null) {
      figure(
        landing.toDouble(),
        alpha: mode == FallingMode.sand ? .19 : .33,
        ghost: true,
      );
      if (landing > 0) figure(0);
    } else {
      final travel =
          sandFrame?.fall ??
          (turn!.settling.isEmpty ? progress : min(1.0, progress / .62));
      figure(landing * Curves.easeIn.transform(travel));
    }
  }

  void _drawSandClear(
    Canvas canvas,
    SandClear clear,
    double phase,
    double dx,
    double dy,
  ) {
    final paint = Paint();
    final unit = min(dx, dy);
    for (final i in clear.grains) {
      final x = (i % board.mode.width) * dx;
      final y = (i ~/ board.mode.width) * dy;
      if (phase < .42) {
        paint.color = Colors.white.withValues(alpha: .94 * (1 - phase / .42));
        for (var n = 0; n < 18; n++) {
          final grain = (i * 7 + n * 17) % 36;
          final jitter = ((i * 13 + n * 31) % 23) / 23;
          canvas.drawCircle(
            Offset(
              x + dx * (grain % 6 + .25 + jitter * .5) / 6,
              y + dy * (grain ~/ 6 + .75 - jitter * .5) / 6,
            ),
            unit * (.035 + jitter * .039),
            paint,
          );
        }
      }
      for (var n = 0; n < 5; n++) {
        final seed = (i * 53 + n * 91 + i * n * 17) & 255;
        final drift = ((seed % 11) - 5) * phase * .26;
        final rise = (1 + seed % 4) * phase * .7;
        paint.color = Colors.white.withValues(
          alpha: (1 - phase) * (.46 + n * .11),
        );
        canvas.drawCircle(
          Offset(
            x + dx * ((seed % 5 + .5) / 5 + drift),
            y + dy * (((seed >> 3) % 5 + .5) / 5 - rise),
          ),
          unit * (.045 + (seed % 7) * .007),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FallingPainter old) =>
      old.board != board ||
      old.lane != lane ||
      old.turn != turn ||
      old.progress != progress ||
      old.colors != colors;
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course_setup.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/trail_checkpoint.dart';
import 'board.dart';
import 'levels.dart';

const arrowClearanceRoute = '/games/arrow-clearance';
const arrowClearanceKey = 'arrow_clearance';
const arrowClearanceLookKey = '${SharedState.prefix}arrow_clearance_look';

enum _ArrowClearanceLook { arrows, snakes }

class ArrowClearanceScreen extends StatefulWidget {
  const ArrowClearanceScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<ArrowClearanceScreen> createState() => _ArrowClearanceScreenState();
}

class _ArrowClearanceScreenState extends State<ArrowClearanceScreen>
    with SingleTickerProviderStateMixin {
  late final _profile = widget.state.activeProfile;
  late final _store = SharedLevelStore(widget.state, profile: _profile);
  late final _resume = ResumeStore(
    widget.state,
    arrowClearanceKey,
    1,
    profile: _profile,
  );
  late final _hosted = GamePreset.isTransit || GamePreset.isWarmup;
  late final _trail = SpatialTrailCheckpoint.capture(widget.state);
  late final _quick = _hosted || GamePreset.autostart;
  late final _ladder = LevelLadder(
    gameId: arrowClearanceKey,
    store: _store,
    maxLevel: clearanceLevels.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  final _zoom = TransformationController();
  late final _look = ValueNotifier(
    widget.state.get(arrowClearanceLookKey) == _ArrowClearanceLook.snakes.name
        ? _ArrowClearanceLook.snakes
        : _ArrowClearanceLook.arrows,
  );
  bool _savingLook = false;
  final _history = <int>[];
  int _level = 1, _errors = 0;
  int? _selectedLevel, _blocked, _blocking, _hinted, _flying;
  bool _ready = false, _started = false, _settling = false, _complete = false;
  bool _usedHint = false;
  Future<void> _pending = Future.value();

  ClearanceBoard get _board => clearanceLevels[_level - 1];
  Set<int> get _remaining => _board.all..removeAll(_history);
  int get _stars => math.max<int>(1, 3 - _errors - (_usedHint ? 1 : 0));
  bool get _locked => _flying != null || _settling || _complete;

  @override
  void initState() {
    super.initState();
    _started = _quick;
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    _level = _completion.playingLevel;
    {
      final saved = _hosted ? _trail?.read() : await _resume.load();
      final level = saved?['level'];
      final moves = saved?['moves'];
      final errors = saved?['errors'];
      if (!mounted) return;
      if (level == _level &&
          moves is List &&
          moves.every((v) => v is int) &&
          errors is int &&
          errors >= 0 &&
          _board.validHistory(moves.cast<int>())) {
        _history.addAll(moves.cast<int>());
        _errors = errors;
        _usedHint = saved?['hint'] == true;
        if (saved?['lesson'] == true) LessonUsed.mark();
      }
    }
    if (!mounted) return;
    setState(() => _ready = true);
    if (_remaining.isEmpty) {
      // A completed snapshot may survive an interruption before credit.
      await _finish();
    }
  }

  void _transient() {
    _blocked = _blocking = _hinted = null;
  }

  Future<void> _save() {
    final snapshot = <String, Object?>{
      'level': _level,
      'moves': [..._history],
      'errors': _errors,
      'hint': _usedHint,
    };
    if (_hosted) {
      _trail?.write(snapshot);
      return Future.value();
    }
    // Serialize writes so a quick undo or restart cannot restore an older tap.
    final write = _pending.then((_) => _resume.save(snapshot));
    _pending = write.catchError((Object _) {});
    return _pending;
  }

  Future<void> _start(int level) async {
    if (_settling || _flying != null) return;
    setState(() => _settling = true);
    if (!_hosted && _ladder.level != level) await _ladder.pick(level);
    if (!mounted) return;
    _completion.reset();
    _zoom.value = Matrix4.identity();
    setState(() {
      _level = level;
      _started = true;
      _complete = _settling = _usedHint = false;
      _errors = 0;
      _history.clear();
      _transient();
    });
    await _save();
  }

  void _rules() => unawaited(
    showGameRules(
      context,
      title: L.t('arrowClearanceTitle'),
      ruleKey: 'arrowClearanceRules',
    ),
  );

  Future<void> _chooseLook(_ArrowClearanceLook look) async {
    if (_look.value == look || _savingLook) return;
    _savingLook = true;
    try {
      await widget.state.set(arrowClearanceLookKey, look.name);
      if (mounted) setState(() => _look.value = look);
    } on StateError {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(L.t('arrowClearanceLookSaveError'))),
        );
      }
    } finally {
      _savingLook = false;
    }
  }

  Widget _lookSettings() => ValueListenableBuilder(
    valueListenable: _look,
    builder: (_, look, _) => SetupChoice<_ArrowClearanceLook>(
      label: L.t('arrowClearanceLook'),
      value: look,
      options: [
        (
          _ArrowClearanceLook.arrows,
          L.t('arrowClearanceLookArrows'),
          'arrow-clearance-look-arrows',
        ),
        (
          _ArrowClearanceLook.snakes,
          L.t('arrowClearanceLookSnakes'),
          'arrow-clearance-look-snakes',
        ),
      ],
      onPick: (style) => unawaited(_chooseLook(style)),
    ),
  );

  Widget _passiveBoard(
    ClearanceBoard board,
    Set<int> visible, {
    int? blocked,
    int? blocking,
    int? hinted,
  }) => LayoutBuilder(
    builder: (context, box) {
      final unit = math.min(
        (box.maxWidth - 8) / board.width,
        (box.maxHeight - 8) / board.height,
      );
      if (unit <= 0) return const SizedBox.shrink();
      return Center(
        child: CustomPaint(
          size: Size(unit * board.width, unit * board.height),
          painter: _RibbonPainter(
            board,
            visible,
            GamePlaySurface.boardOf(context),
            _look.value,
            GameColors.snakeTrail(Theme.of(context).brightness),
            unit,
            blocked: blocked,
            blocking: blocking,
            hinted: hinted,
            progress: 0,
            onArrow: null,
          ),
        ),
      );
    },
  );

  void _lesson() {
    final board = clearanceLevels.first;
    final remaining = board.all;
    final occupants = board.occupiedBy(remaining);
    final blocked = remaining.firstWhere(
      (id) => board.blocker(id, occupants) != null,
    );
    final safe = board.blocker(blocked, occupants)!;
    SpatialLessonFrame frame(
      String explanation,
      Set<int> visible, {
      int? blocked,
      int? blocking,
      int? hinted,
    }) => (
      explanation: explanation,
      field: (_, side) => SizedBox.square(
        dimension: side,
        child: _passiveBoard(
          board,
          visible,
          blocked: blocked,
          blocking: blocking,
          hinted: hinted,
        ),
      ),
    );
    NativeSpatialLesson([
      frame(
        L.t('arrowClearanceBlocked'),
        remaining,
        blocked: blocked,
        blocking: board.blocker(blocked, occupants),
      ),
      frame(L.t('arrowClearanceHinted'), remaining, hinted: safe),
      frame(L.t('arrowClearanceLessonExit'), {...remaining}..remove(safe)),
    ]).open(
      context,
      title: L.t('arrowClearanceTitle'),
      rule: L.t('arrowClearanceRules'),
    );
  }

  Future<void> _attempt(int id) async {
    if (_locked || !_remaining.contains(id)) return;
    final blocker = _board.blocker(id, _board.occupiedBy(_remaining));
    if (blocker != null) {
      setState(() {
        _errors++;
        _hinted = null;
        _blocked = id;
        _blocking = blocker;
      });
      unawaited(_completion.rejectBoard());
      await _save();
      return;
    }
    setState(() {
      _transient();
      _history.add(id);
      _flying = id;
    });
    _completion.editAccepted();
    unawaited(_save());
    try {
      if (!MediaQuery.disableAnimationsOf(context)) {
        await _animation.forward(from: 0).orCancel;
      }
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() => _flying = null);
    if (_remaining.isEmpty) await _finish();
  }

  Future<void> _finish() async {
    if (_settling || _complete) return;
    setState(() => _settling = true);
    await _pending;
    if (!mounted) return;
    final prior = !_hosted
        ? (await _store.readStars(arrowClearanceKey))[_level]
        : null;
    if (!mounted) return;
    if (prior != null && _stars <= prior) {
      _completion.restoreInlineWin(_level, prior);
    } else {
      await _completion.saveInlineWin(stars: _stars);
    }
    if (!mounted) return;
    _trail?.clear();
    // Keep the finished snapshot until the player starts the next board.
    setState(() {
      _complete = true;
      _settling = false;
    });
  }

  void _undo() {
    if (_locked || _history.isEmpty) return;
    setState(() {
      _history.removeLast();
      _transient();
    });
    _completion.editAccepted();
    unawaited(_save());
  }

  void _hint() {
    if (_locked) return;
    final occupants = _board.occupiedBy(_remaining);
    final safe = _remaining
        .where((id) => _board.blocker(id, occupants) == null)
        .firstOrNull;
    if (safe == null) return;
    setState(() {
      _transient();
      _hinted = safe;
      _usedHint = true;
    });
    unawaited(_save());
  }

  @override
  void dispose() {
    _animation.dispose();
    _zoom.dispose();
    _look.dispose();
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = L.t('arrowClearanceTitle');
    if (!_started) {
      final level = _selectedLevel ?? _level;
      final preview = clearanceLevels[level - 1];
      return SpatialCourseSetup(
        title: title,
        route: arrowClearanceRoute,
        ladder: _ladder,
        level: level,
        rule: L.t('arrowClearanceRules'),
        ready: _ready,
        onPick: (level) => setState(() => _selectedLevel = level),
        onStart: () {
          final next = _selectedLevel ?? _level;
          if (next != _level) {
            unawaited(_start(next));
          } else {
            setState(() => _started = true);
          }
        },
        onRules: _rules,
        onLesson: _lesson,
        settings: _lookSettings(),
        preview: ExcludeSemantics(child: _passiveBoard(preview, preview.all)),
      );
    }
    return GameShell(
      title: title,
      onRules: _rules,
      levelMap: !_hosted && _ready,
      playLevel: _hosted ? null : _start,
      onLesson: _lesson,
      pauseSettings: _lookSettings(),
      auroraTransparentField: true,
      hud: [
        HudItem(
          label: L.t('level'),
          value: '$_level/${clearanceLevels.length}',
          widthSample: '${clearanceLevels.length}/${clearanceLevels.length}',
          meaning: HudMeaning.level,
        ),
        if (_ready)
          HudItem(
            label: L.t('hcLeft'),
            value: '${_remaining.length}',
            widthSample: '${_board.ribbons.length}',
          ),
      ],
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () {
            if (!_locked) unawaited(_start(_level));
          },
        ),
      ],
      field: (context, height) {
        if (!_ready) return const Center(child: CircularProgressIndicator());
        return _field(context);
      },
      toolbar: _complete
          ? _completion.inlineResult(
              context,
              playNext: () => unawaited(
                _start(math.min(_level + 1, clearanceLevels.length)),
              ),
            )
          : null,
      auxRow: !_ready || _complete
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: !_locked && _history.isNotEmpty ? _undo : null,
                ),
                AuxAction(
                  icon: Icons.lightbulb_outline,
                  label: L.t('btn_hint'),
                  onPressed: _locked ? null : _hint,
                ),
                AuxAction(
                  icon: Icons.fit_screen,
                  label: L.t('arrowClearanceFit'),
                  onPressed: () => _zoom.value = Matrix4.identity(),
                ),
              ],
            ),
    );
  }

  Widget _field(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final board = _board;
      final occupancy = board.occupiedBy(_remaining);
      final unit = math.min(
        (constraints.maxWidth - 8) / board.width,
        (constraints.maxHeight - 8) / board.height,
      );
      if (unit <= 0) return const SizedBox.shrink();
      final roles = GamePlaySurface.boardOf(context);
      return InteractiveViewer(
        transformationController: _zoom,
        minScale: 1,
        maxScale: 3,
        alignment: Alignment.center,
        child: Center(
          child: SizedBox(
            width: board.width * unit,
            height: board.height * unit,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (_, _) => GestureDetector(
                key: const Key('arrow-clearance-board'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final x = (details.localPosition.dx / unit).floor();
                  final y = (details.localPosition.dy / unit).floor();
                  if (x < 0 || x >= board.width || y < 0 || y >= board.height) {
                    return;
                  }
                  final id = occupancy[y * board.width + x];
                  if (id != null) unawaited(_attempt(id));
                },
                child: CustomPaint(
                  painter: _RibbonPainter(
                    board,
                    _remaining,
                    roles,
                    _look.value,
                    GameColors.snakeTrail(Theme.of(context).brightness),
                    unit,
                    blocked: _blocked,
                    blocking: _blocking,
                    hinted: _hinted,
                    flying: _flying,
                    progress: Curves.easeInCubic.transform(_animation.value),
                    onArrow: _locked ? null : (id) => unawaited(_attempt(id)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter(
    this.board,
    this.remaining,
    this.roles,
    this.look,
    this.snake,
    this.unit, {
    this.blocked,
    this.blocking,
    this.hinted,
    this.flying,
    required this.progress,
    required this.onArrow,
  });

  final ClearanceBoard board;
  final Set<int> remaining;
  final GameColors roles;
  final _ArrowClearanceLook look;
  final Color snake;
  final double unit, progress;
  final int? blocked, blocking, hinted, flying;
  final ValueChanged<int>? onArrow;

  Offset _center(int cell) {
    final (x, y) = board.position(cell);
    return Offset((x + .5) * unit, (y + .5) * unit);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.5), const Radius.circular(12)),
      Paint()..color = roles.cell,
    );
    final dots = Paint()..color = roles.boardLine.withValues(alpha: .58);
    for (var y = 0; y < board.height; y++) {
      for (var x = 0; x < board.width; x++) {
        canvas.drawCircle(
          Offset((x + .5) * unit, (y + .5) * unit),
          (unit * .026).clamp(.6, 1.2),
          dots,
        );
      }
    }
    int? collision;
    if (blocked ?? hinted case final selected?) {
      final guide = Paint()
        ..color = blocked != null
            ? roles.wrong.withValues(alpha: .62)
            : roles.hint.withValues(alpha: .66);
      final obstacle = blocking == null ? null : board.ribbons[blocking!];
      for (final cell in board.exitRay(selected)) {
        if (obstacle?.contains(cell) ?? false) {
          collision = cell;
          break;
        }
        canvas.drawCircle(_center(cell), unit * .065, guide);
      }
    }
    for (final id in remaining) {
      final color = id == blocked
          ? roles.wrong
          : id == hinted
          ? roles.hint
          : look == _ArrowClearanceLook.snakes
          ? snake
          : roles.onCell;
      _drawRibbon(canvas, id, color, 0);
    }
    if (collision case final cell?) {
      _drawBarrier(canvas, cell, board.direction(blocked!));
    }
    if (flying case final id?) {
      _drawRibbon(
        canvas,
        id,
        look == _ArrowClearanceLook.snakes ? snake : roles.hint,
        progress,
      );
    }
    canvas.restore();
  }

  void _drawBarrier(Canvas canvas, int cell, RibbonCell heading) {
    final (x, y) = heading;
    final side = Offset(-y.toDouble(), x.toDouble());
    final center = _center(cell);
    final a = center - side * (unit * .22);
    final b = center + side * (unit * .22);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..color = roles.cell
      ..strokeWidth = unit * .13;
    canvas.drawLine(a, b, paint);
    paint
      ..color = roles.wrong
      ..strokeWidth = unit * .065;
    canvas.drawLine(a, b, paint);
  }

  void _drawRibbon(Canvas canvas, int id, Color color, double motion) {
    final cells = board.ribbons[id];
    final (dx, dy) = board.direction(id);
    final direction = Offset(dx.toDouble(), dy.toDouble());
    final shaft = Path()
      ..moveTo(_center(cells.last).dx, _center(cells.last).dy);
    for (final cell in cells.reversed.skip(1)) {
      final p = _center(cell);
      shaft.lineTo(p.dx, p.dy);
    }
    final head = _center(cells.first);
    final distance =
        motion * (board.exitRay(id).length + cells.length + 2) * unit;
    if (distance > 0) {
      final out = head + direction * (distance + unit);
      shaft.lineTo(out.dx, out.dy);
    }
    final metric = shaft.computeMetrics().single;
    final originalLength = (cells.length - 1) * unit;
    final end = originalLength + distance;
    final front = head + direction * distance;
    final side = Offset(-direction.dy, direction.dx);
    Offset point(double along, double across) =>
        front + (direction * along + side * across) * unit;
    if (look == _ArrowClearanceLook.arrows) {
      canvas.drawPath(
        metric.extractPath(distance, end),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(2.3, unit * .14)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        Path()..addPolygon([
          point(-.13, .19),
          point(.22, 0),
          point(-.13, -.19),
        ], true),
        Paint()..color = color,
      );
      return;
    }
    final thickness = math.max(2.3, unit * .18);
    final tailLength = unit * .28;
    final tail = metric.getTangentForOffset(distance)!;
    final tailJoin = tail.position + tail.vector * tailLength;
    final tailSide = Offset(-tail.vector.dy, tail.vector.dx) * (thickness / 2);
    final roundedA = tail.position + tailSide * .31;
    final roundedB = tail.position - tailSide * .31;
    final tailCap = tail.position - tail.vector * (unit * .07);
    final tailShape = Path()
      ..moveTo(roundedA.dx, roundedA.dy)
      ..lineTo(tailJoin.dx + tailSide.dx, tailJoin.dy + tailSide.dy)
      ..lineTo(tailJoin.dx - tailSide.dx, tailJoin.dy - tailSide.dy)
      ..lineTo(roundedB.dx, roundedB.dy)
      ..quadraticBezierTo(tailCap.dx, tailCap.dy, roundedA.dx, roundedA.dy)
      ..close();
    // The tail can round a corner during exit. Follow the actual path there.
    final taperFits =
        (metric.getTangentForOffset(distance + tailLength)!.position - tailJoin)
            .distanceSquared <
        unit * unit * .001;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final bodyFrom = taperFits ? distance + tailLength : distance;
    canvas.drawPath(metric.extractPath(bodyFrom, end), stroke);
    if (taperFits) canvas.drawPath(tailShape, Paint()..color = color);
    final neckA = point(-.17, .075);
    final neckB = point(-.17, -.075);
    final cheekA = point(-.07, .205);
    final cheekB = point(-.07, -.205);
    final jawA = point(.085, .16);
    final jawB = point(.085, -.16);
    final tip = point(.32, 0);
    final headShape = Path()
      ..moveTo(neckA.dx, neckA.dy)
      ..quadraticBezierTo(cheekA.dx, cheekA.dy, jawA.dx, jawA.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(jawB.dx, jawB.dy)
      ..quadraticBezierTo(cheekB.dx, cheekB.dy, neckB.dx, neckB.dy)
      ..close();
    canvas.drawPath(headShape, Paint()..color = color);
    // The two eyes are deliberately behind the pointed nose; neither the
    // hue nor the eyes alone are needed to read the movement direction.
    double contrast(Color ink) {
      final a = ink.computeLuminance(), b = color.computeLuminance();
      return (math.max(a, b) + .05) / (math.min(a, b) + .05);
    }

    final eye = Paint()
      ..color = contrast(roles.cell) > contrast(roles.onCell)
          ? roles.cell
          : roles.onCell;
    for (final offset in [-.054, .054]) {
      canvas.drawCircle(point(.09, offset), math.max(.63, unit * .027), eye);
    }
  }

  String _pieceName(int id) {
    final args = {'n': '${id + 1}'};
    return look == _ArrowClearanceLook.snakes
        ? L.f('arrowClearanceSnake', args)
        : L.f('arrowClearanceRibbon', args);
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (_) => [
        for (final id in remaining)
          CustomPainterSemantics(
            rect: Rect.fromCenter(
              center: _center(board.ribbons[id].first),
              width: unit,
              height: unit,
            ),
            properties: SemanticsProperties(
              label:
                  '${_pieceName(id)} ${switch (board.direction(id)) {
                    (1, 0) => '→',
                    (-1, 0) => '←',
                    (0, 1) => '↓',
                    _ => '↑',
                  }}',
              textDirection: TextDirection.ltr,
              button: true,
              onTap: onArrow == null ? null : () => onArrow!(id),
            ),
          ),
      ];

  @override
  bool shouldRepaint(_RibbonPainter oldDelegate) => true;
}

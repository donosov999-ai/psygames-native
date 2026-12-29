import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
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
import 'model.dart';

class FruitScreen extends StatefulWidget {
  const FruitScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<FruitScreen> createState() => _FruitScreenState();
}

class _FruitScreenState extends State<FruitScreen>
    with SingleTickerProviderStateMixin {
  late final _course = RankedSortingCourse.withLadder(
    widget.state,
    LevelLadder(
      gameId: FallingMode.fruit.id,
      store: SharedLevelStore(widget.state),
      maxLevel: FallingMode.fruit.goals.length,
      sessionType: 'falling_blocks',
      sessionMode: FallingMode.fruit.name,
      onEarnedVictoryCue: _feedback.victory,
    ),
  );
  late final _recordKey = SharedState.gamePreferenceKey(
    '${FallingMode.fruit.id}_record',
  );
  late final _motion = AnimationController(vsync: this);
  late final _feedback = AnswerFeedback(widget.state);
  late final _haptics = AppHaptics(widget.state);
  late FruitAttempt _attempt;
  FruitBoard get _board => _attempt.board;
  FruitTurn? _turn;
  double _aim = fruitWidth / 2;
  bool _loaded = false;
  int get _goal => FallingMode.fruit.goalAt(_course.level);
  bool get _canAct => _turn == null && _course.passed == null;
  bool get _canRescue => _attempt.canSweep || _attempt.canUndo;

  int get _best => int.tryParse(widget.state.get(_recordKey) ?? '') ?? 0;

  FruitBoard _fresh() => fruitCourse(_course.level);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final saved = await _course.load();
    if (!mounted) return;
    _attempt = FruitAttempt.restore(saved) ?? FruitAttempt(_fresh());
    setState(() => _loaded = true);
    _checkResult();
  }

  void _save(FruitAttempt attempt) {
    _course.save(
      attempt.toJson(),
      record: () async {
        if (attempt.board.score > _best) {
          await widget.state.set(_recordKey, '${attempt.board.score}');
        }
      },
    );
  }

  void _checkResult({bool finishFullCrate = false}) {
    final won = _board.score >= _goal;
    if (!won && !_board.over) return;
    if (!won && _canRescue && !finishFullCrate) return;
    final result = _course.finish(won: won, score: _board.score);
    setState(() {});
    unawaited(
      result.whenComplete(() {
        if (mounted) setState(() {});
      }),
    );
  }

  Future<void> _drop() async {
    if (!_canAct) return;
    final turn = _board.drop(_aim);
    if (turn == null) return;
    final merged = turn.board.score > _board.score;
    await _playTurn(turn, _attempt.afterDrop(turn.board), merged: merged);
  }

  Future<void> _sweep() async {
    if (!_canAct || !_attempt.canSweep) return;
    final turn = _board.sweep();
    if (turn == null) return;
    final next = _attempt.afterSweep(turn.board);
    if (next == null) return;
    await _playTurn(turn, next, merged: false);
  }

  void _undo() {
    if (!_canAct) return;
    final next = _attempt.undo();
    if (next == null) return;
    setState(() => _attempt = next);
    _save(next);
    unawaited(_haptics.hit());
    _checkResult();
  }

  Future<void> _playTurn(
    FruitTurn turn,
    FruitAttempt next, {
    required bool merged,
  }) async {
    _save(next);
    if (!MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context)) {
      setState(() => _turn = turn);
      _motion.duration = Duration(
        milliseconds: (turn.frames.length * 16).clamp(390, 1900),
      );
      try {
        await _motion.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _attempt = next;
      _turn = null;
    });
    if (merged) {
      unawaited(_feedback.show('fruit', 'fruit'));
    } else {
      unawaited(_haptics.hit());
    }
    _checkResult();
  }

  void _restart() => _redeal();

  void _redeal({bool next = false, int? level}) {
    if (_turn != null || (_course.passed != null && !_course.settled)) return;
    if (level == null) {
      _course.begin(next: next);
    } else {
      _course.pick(level);
    }
    setState(() {
      _attempt = FruitAttempt(_fresh());
      _aim = fruitWidth / 2;
    });
    _save(_attempt);
  }

  void _lesson() {
    final sample = fruitSample();
    final after = sample.drop(150)!.board;
    final cleared = sample.sweep()!.board;
    LessonUsed.mark();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonPlayerScreen(
          title: L.t('fallMode_fruit'),
          rule: L.t('fallRule_fruit'),
          steps: [
            LessonStep(text: L.t('fallTeachChoose')),
            LessonStep(text: L.t('fallTeachFruit')),
            LessonStep(text: L.t('fruitAidLesson')),
          ],
          board: (_, _, shown) => Center(
            child: AspectRatio(
              aspectRatio: fruitWidth / fruitHeight,
              child: FruitField(
                board: switch (shown) {
                  0 => sample,
                  1 => after,
                  _ => cleared,
                },
                aim: shown == 0 ? 150 : null,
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
    final active = !_board.over && _canAct;
    final rescue = _board.over && _canAct && _canRescue;
    return GameShell(
      title: L.t('fallMode_fruit'),
      onLesson: _lesson,
      playLevel: (level) async => _redeal(level: level),
      hud: [
        HudItem(
          label: L.t('blockScore'),
          value: '${_board.score} / $_goal',
          widthSample: '888 / 888',
          icon: Icons.stars_outlined,
        ),
        HudItem(
          label: L.t('hud_best'),
          value: '${math.max(_best, _board.score)}',
          widthSample: '88888',
          icon: Icons.emoji_events_outlined,
        ),
      ],
      pauseActions: [
        if (_turn == null)
          PauseAction(
            label: L.t('restart'),
            icon: Icons.restart_alt,
            onPressed: _restart,
          ),
      ],
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const Key('fruit-drop'),
            icon: rescue ? Icons.flag_outlined : Icons.arrow_downward,
            label: L.t(rescue ? 'abilityLifeDecline' : 'fallDrop'),
            onPressed: rescue
                ? () => _checkResult(finishFullCrate: true)
                : active
                ? _drop
                : null,
          ),
          AuxAction(
            key: const Key('fruit-undo'),
            icon: Icons.undo,
            label: L.t('btn_undo'),
            count: _attempt.undoUsed ? 0 : 1,
            onPressed: _canAct && _attempt.canUndo ? _undo : null,
          ),
          AuxAction(
            key: const Key('fruit-sweep'),
            icon: Icons.cleaning_services_rounded,
            label: L.t('fruitSweep'),
            count: _attempt.sweepUsed ? 0 : 1,
            onPressed: _canAct && _attempt.canSweep ? _sweep : null,
          ),
        ],
      ),
      toolbar: _course.result(_board.score, () => _redeal(next: true)),
      field: (_, height) => CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(
                412,
                math.max(
                  188,
                  (height - (rescue ? 103 : 94)) * fruitWidth / fruitHeight,
                ),
              ),
            ),
            child: Column(
              children: [
                if (rescue)
                  Text(
                    L.t('fruitOverflow'),
                    key: const Key('fruit-overflow'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge,
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(L.t('eyeStereoNext')),
                      for (final kind in _board.upcoming)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 6),
                          child: _FruitChip(kind: kind, size: 33),
                        ),
                    ],
                  ),
                const SizedBox(height: 7),
                AspectRatio(
                  aspectRatio: fruitWidth / fruitHeight,
                  child: AnswerMark(
                    feedback: _feedback,
                    value: 'fruit',
                    child: AnimatedBuilder(
                      animation: _motion,
                      builder: (_, _) => FruitField(
                        key: const Key('fruit-board'),
                        board: _board,
                        aim: active ? _aim : null,
                        turn: _turn,
                        progress: _motion.value,
                        onAim: active ? (x) => setState(() => _aim = x) : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const _FruitEvolution(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FruitField extends StatelessWidget {
  const FruitField({
    super.key,
    required this.board,
    this.aim,
    this.turn,
    this.progress = 0,
    this.onAim,
  });

  final FruitBoard board;
  final double? aim;
  final FruitTurn? turn;
  final double progress;
  final ValueChanged<double>? onAim;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const shape = BorderRadius.vertical(
      top: Radius.circular(17),
      bottom: Radius.circular(26),
    );
    final fruits = _visibleFruits();
    final sparks = _visibleMerges();
    final dropX = aim == null ? null : board.aim(aim!);
    final guideEnd = dropX == null ? null : _dropGuideEnd(dropX);
    final select = onAim;
    return LayoutBuilder(
      builder: (_, bounds) {
        final sx = bounds.maxWidth / fruitWidth;
        final sy = bounds.maxHeight / fruitHeight;
        Widget piece(int kind, double x, double y, double angle, {Key? key}) {
          final r = fruitRadii[kind];
          return Positioned(
            key: key,
            left: (x - r) * sx,
            top: (y - r) * sy,
            width: r * 2 * sx,
            height: r * 2 * sy,
            child: Transform.rotate(
              angle: angle,
              child: _FruitSprite(kind: kind),
            ),
          );
        }

        final painted = ClipRRect(
          borderRadius: shape,
          child: CustomPaint(
            painter: _CratePainter(dropX, guideEnd, colors),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (dropX != null) piece(board.ready, dropX, 26, 0),
                for (final fruit in fruits)
                  piece(
                    fruit.kind,
                    fruit.x,
                    fruit.y,
                    fruit.angle,
                    key: ValueKey(fruit.id),
                  ),
                for (final (fruit, age) in sparks)
                  Positioned(
                    key: ValueKey('fruit-merge-flash-${fruit.id}'),
                    left: (fruit.x - fruitRadii[fruit.kind] - 12) * sx,
                    top: (fruit.y - fruitRadii[fruit.kind] - 12) * sy,
                    width: (fruitRadii[fruit.kind] + 12) * 2 * sx,
                    height: (fruitRadii[fruit.kind] + 12) * 2 * sy,
                    child: CustomPaint(
                      painter: _MergeFlash(age, colors.tertiary),
                    ),
                  ),
              ],
            ),
          ),
        );
        if (select == null) return painted;
        void position(Offset p) => select(p.dx * fruitWidth / bounds.maxWidth);
        final current = board.aim(aim ?? fruitWidth / 2);
        final right = board.aim(current + 16);
        final left = board.aim(current - 16);
        String percent(double x) => '${(x / fruitWidth * 100).round()}%';
        return Semantics(
          slider: true,
          label: '${L.t('fruitAim')}, ${L.t('fruitKind_${board.ready}')}',
          value: percent(current),
          increasedValue: right == current ? null : percent(right),
          decreasedValue: left == current ? null : percent(left),
          onIncrease: right == current ? null : () => select(right),
          onDecrease: left == current ? null : () => select(left),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => position(d.localPosition),
            onHorizontalDragStart: (d) => position(d.localPosition),
            onHorizontalDragUpdate: (d) => position(d.localPosition),
            child: painted,
          ),
        );
      },
    );
  }

  double _dropGuideEnd(double x) {
    final radius = fruitRadii[board.ready];
    var stop = fruitHeight - radius;
    for (final fruit in board.fruits) {
      final reach = radius + fruitRadii[fruit.kind];
      final dx = (x - fruit.x).abs();
      if (dx >= reach) continue;
      final contact = fruit.y - math.sqrt(reach * reach - dx * dx);
      stop = math.min(stop, contact);
    }
    return stop;
  }

  Iterable<Fruit> _visibleFruits() sync* {
    final frames = turn?.frames;
    if (frames == null || frames.isEmpty) {
      yield* board.fruits;
      return;
    }
    final time = progress * (frames.length - 1);
    final next = {for (final f in frames[time.ceil()]) f.id: f};
    final fraction = time % 1;
    for (final fruit in frames[time.floor()]) {
      final after = next[fruit.id] ?? fruit;
      yield (
        id: fruit.id,
        kind: fruit.kind,
        x: ui.lerpDouble(fruit.x, after.x, fraction)!,
        y: ui.lerpDouble(fruit.y, after.y, fraction)!,
        angle: ui.lerpDouble(fruit.angle, after.angle, fraction)!,
      );
    }
  }

  Iterable<(Fruit, double)> _visibleMerges() sync* {
    final frames = turn?.frames;
    if (frames == null || frames.length < 2) return;
    final time = progress * (frames.length - 1);
    const trail = 9;
    for (
      var i = math.max(1, time.floor() - trail + 1);
      i <= time.floor();
      i++
    ) {
      final previous = {for (final fruit in frames[i - 1]) fruit.id};
      for (final fruit in frames[i]) {
        if (!previous.contains(fruit.id)) yield (fruit, (time - i) / trail);
      }
    }
  }
}

class _CratePainter extends CustomPainter {
  const _CratePainter(this.dropX, this.guideEnd, this.colors);
  final double? dropX, guideEnd;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / fruitWidth, size.height / fruitHeight);
    const bounds = Rect.fromLTRB(0, 12, fruitWidth, fruitHeight);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 34),
          const Offset(0, fruitHeight),
          [
            colors.surfaceContainerLow,
            Color.lerp(colors.surfaceContainer, colors.primaryContainer, .34)!,
          ],
        ),
    );
    final rail = Path()
      ..moveTo(3.5, 15)
      ..lineTo(3.5, fruitHeight - 24)
      ..quadraticBezierTo(3.5, fruitHeight - 3.5, 25, fruitHeight - 3.5)
      ..lineTo(fruitWidth - 25, fruitHeight - 3.5)
      ..quadraticBezierTo(
        fruitWidth - 3.5,
        fruitHeight - 3.5,
        fruitWidth - 3.5,
        fruitHeight - 24,
      )
      ..lineTo(fruitWidth - 3.5, 15);
    final border = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 15),
        const Offset(0, fruitHeight),
        [
          colors.primary.withValues(alpha: .66),
          colors.primaryContainer,
          colors.primary,
        ],
        const [0, .65, 1],
      )
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawPath(rail, border);
    final limit = Paint()
      ..color = colors.tertiary.withValues(alpha: .56)
      ..strokeWidth = 1.5;
    for (var x = 8.0; x < fruitWidth - 10; x += 12) {
      canvas.drawLine(Offset(x, fruitLimit), Offset(x + 5, fruitLimit), limit);
    }
    if (dropX case final at? when guideEnd != null) {
      final guide = Paint()..color = colors.primary.withValues(alpha: .48);
      for (var y = 43.0; y < guideEnd!; y += 10) {
        canvas.drawCircle(Offset(at, y), 1.6, guide);
      }
    }
  }

  @override
  bool shouldRepaint(_CratePainter oldDelegate) =>
      dropX != oldDelegate.dropX ||
      guideEnd != oldDelegate.guideEnd ||
      colors != oldDelegate.colors;
}

class _MergeFlash extends CustomPainter {
  const _MergeFlash(this.age, this.color);
  final double age;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final alpha = (1 - age).clamp(0.0, 1.0);
    for (var i = 0; i < 5; i++) {
      final angle = i * (2 * math.pi / 5) - math.pi / 2;
      final at =
          center +
          Offset(math.cos(angle), math.sin(angle)) *
              (size.shortestSide * (.22 + age * .24));
      final r = (i.isEven ? 6.0 : 4.0) * (1 - age * .4);
      final star = Path()
        ..moveTo(at.dx, at.dy - r)
        ..lineTo(at.dx + r * .28, at.dy - r * .28)
        ..lineTo(at.dx + r, at.dy)
        ..lineTo(at.dx + r * .28, at.dy + r * .28)
        ..lineTo(at.dx, at.dy + r)
        ..lineTo(at.dx - r * .28, at.dy + r * .28)
        ..lineTo(at.dx - r, at.dy)
        ..lineTo(at.dx - r * .28, at.dy - r * .28)
        ..close();
      canvas.drawPath(star, Paint()..color = color.withValues(alpha: alpha));
    }
  }

  @override
  bool shouldRepaint(_MergeFlash oldDelegate) =>
      age != oldDelegate.age || color != oldDelegate.color;
}

class _FruitSprite extends StatelessWidget {
  const _FruitSprite({required this.kind});
  final int kind;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/fruit_merge/fruit-$kind.webp',
    excludeFromSemantics: true,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
  );
}

class _FruitChip extends StatelessWidget {
  const _FruitChip({required this.kind, required this.size});
  final int kind;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: L.t('fruitKind_$kind'),
    child: SizedBox.square(
      dimension: size,
      child: _FruitSprite(kind: kind),
    ),
  );
}

class _FruitEvolution extends StatelessWidget {
  const _FruitEvolution();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final arrow = ExcludeSemantics(
      child: Icon(
        Directionality.of(context) == TextDirection.rtl
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded,
        color: colors.onSurfaceVariant,
        size: 9,
      ),
    );
    Widget stage(int i, double size) => Tooltip(
      excludeFromSemantics: true,
      message: L.t('fruitKind_$i'),
      child: _FruitChip(kind: i, size: size),
    );
    return Semantics(
      key: const Key('fruit-evolution'),
      container: true,
      label: L.t('fruitEvolution'),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: SingleChildScrollView(
          key: const Key('fruit-evolution-scroll'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < fruitRadii.length - 1; i++) ...[
                stage(i, 23.0 + i),
                arrow,
              ],
              DecoratedBox(
                key: const Key('fruit-evolution-final'),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      stage(8, 37),
                      const SizedBox(width: 4),
                      ExcludeSemantics(
                        child: Text(
                          L.t('fruitKind_8'),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

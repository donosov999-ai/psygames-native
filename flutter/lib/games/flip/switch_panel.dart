import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/hinted_board.dart';
import '../spatial_hub/native_lesson.dart';

const switchPanelRoute = '/games/flip-switch-panel';
const switchPanelLevelKey = 'flip_switch_panel';

typedef SwitchPanelLevel = ({int size, int start, int minimum});

const switchPanelLevels = <SwitchPanelLevel>[
  (size: 3, start: 0x16d, minimum: 1),
  (size: 3, start: 0x38, minimum: 2),
  (size: 3, start: 0x0, minimum: 3),
  (size: 4, start: 0xff81, minimum: 2),
  (size: 4, start: 0xee1, minimum: 3),
  (size: 4, start: 0xca11, minimum: 4),
  (size: 5, start: 0x1bdd2f7, minimum: 3),
  (size: 5, start: 0x1f6b1e7, minimum: 4),
  (size: 5, start: 0x1bdedf2, minimum: 5),
  (size: 5, start: 0x1f7fbb5, minimum: 5),
  (size: 5, start: 0x1f309df, minimum: 5),
  (size: 5, start: 0x010a77d, minimum: 5),
  (size: 5, start: 0x1efff7c, minimum: 6),
  (size: 5, start: 0x0aedfc7, minimum: 6),
  (size: 5, start: 0x11994b7, minimum: 6),
  (size: 5, start: 0x15a0180, minimum: 6),
  (size: 5, start: 0x03fdf76, minimum: 7),
  (size: 5, start: 0x1b286fc, minimum: 7),
  (size: 5, start: 0x00c6ab7, minimum: 7),
  (size: 5, start: 0x01a005b, minimum: 7),
  (size: 5, start: 0x1a36ff9, minimum: 8),
  (size: 5, start: 0x1d1dae6, minimum: 8),
  (size: 5, start: 0x06267a2, minimum: 8),
  (size: 5, start: 0x10c1169, minimum: 8),
];

int switchPanelMove(int size, int from, int to) {
  final cells = size * size;
  if (from < 0 || from >= cells || to < 0 || to >= cells) return 0;
  final dx = to % size - from % size;
  final dy = to ~/ size - from ~/ size;
  if ((dx.abs() != 2 && dy.abs() != 2) ||
      !{0, 2}.contains(dx.abs()) ||
      !{0, 2}.contains(dy.abs())) {
    return 0;
  }
  return (1 << from) | (1 << ((from + to) ~/ 2)) | (1 << to);
}

int switchPanelStars(SwitchPanelLevel level, int moves) {
  if (moves == level.minimum) return 3;
  return moves <= level.minimum + 2 ? 2 : 1;
}

class SwitchPanelScreen extends StatefulWidget {
  const SwitchPanelScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<SwitchPanelScreen> createState() => _SwitchPanelScreenState();
}

class SwitchPanelField extends StatelessWidget {
  const SwitchPanelField({
    super.key,
    required this.size,
    required this.bits,
    required this.side,
    this.selected,
    this.highlight = const {},
    this.onTap,
  });

  final int size, bits;
  final double side;
  final int? selected;
  final Set<int> highlight;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final glass = ChromePalette.of(dark);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final glyphSize = (side / size * .40).clamp(17.0, 32.0).toDouble();
    return SizedBox.square(
      dimension: side,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: size,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: size * size,
        itemBuilder: (_, index) {
          final lit = bits & (1 << index) != 0;
          final active = selected == index;
          final endpoint =
              selected != null && switchPanelMove(size, selected!, index) != 0;
          final focus = highlight.contains(index);
          return Semantics(
            button: onTap != null,
            toggled: lit,
            selected: active,
            label: '${index ~/ size + 1}, ${index % size + 1}',
            child: OutlinedButton(
              key: ValueKey('switch-panel-$index'),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: colors.cellAlt,
                disabledBackgroundColor: colors.cellAlt,
                foregroundColor: colors.notesInk,
                disabledForegroundColor: colors.notesInk,
                side: BorderSide(
                  color: active || endpoint || focus
                      ? colors.selected
                      : colors.boardLine,
                  width: active
                      ? 3
                      : endpoint || focus
                      ? 2
                      : 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onTap == null ? null : () => onTap!(index),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: lit ? 1 : 0),
                duration: duration,
                curve: Curves.easeOutCubic,
                builder: (context, strength, _) => SizedBox.expand(
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        key: ValueKey('switch-panel-glow-$index'),
                        opacity: strength,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: RadialGradient(
                              center: const Alignment(0, -.12),
                              radius: .67,
                              colors: [
                                glass.goldSoft.withValues(
                                  alpha: dark ? .62 : .82,
                                ),
                                glass.gold.withValues(alpha: dark ? .22 : .28),
                                glass.gold.withValues(alpha: 0),
                              ],
                              stops: const [0, .55, 1],
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: SizedBox.square(
                          dimension: glyphSize,
                          child: CustomPaint(
                            painter: _BulbPainter(
                              strength: strength,
                              stroke: Color.lerp(
                                colors.notesInk,
                                dark
                                    ? glass.goldSoft
                                    : ChromePilot.victorySparkEdge,
                                strength,
                              )!,
                              center: dark
                                  ? ChromePilot.victorySparkGlint
                                  : glass.ringFillTop,
                              gold: glass.gold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BulbPainter extends CustomPainter {
  const _BulbPainter({
    required this.strength,
    required this.stroke,
    required this.center,
    required this.gold,
  });

  final double strength;
  final Color stroke, center, gold;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 28, size.height / 28);
    final glass = Path()
      ..moveTo(10.5, 20)
      ..lineTo(10.5, 18)
      ..cubicTo(10.5, 16, 6.5, 14.5, 6.5, 10)
      ..cubicTo(6.5, .8, 21.5, .8, 21.5, 10)
      ..cubicTo(21.5, 14.5, 17.5, 16, 17.5, 18)
      ..lineTo(17.5, 20)
      ..close();
    if (strength > 0) {
      canvas.drawPath(
        glass,
        Paint()
          ..shader = RadialGradient(
            colors: [
              center.withValues(alpha: strength),
              gold.withValues(alpha: strength),
            ],
          ).createShader(const Rect.fromLTWH(5, 2, 18, 17)),
      );
    }
    final ink = Paint()
      ..color = stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(glass, ink);
    canvas.drawLine(const Offset(10.8, 23), const Offset(17.2, 23), ink);
    canvas.drawLine(const Offset(12, 26), const Offset(16, 26), ink);
    if (strength > 0) {
      final filament = Path()
        ..moveTo(11.8, 15)
        ..lineTo(13, 12)
        ..lineTo(15, 12)
        ..lineTo(16.2, 15);
      ink.color = stroke.withValues(alpha: .85 * strength);
      ink.strokeWidth = 1.2;
      canvas.drawPath(filament, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BulbPainter old) =>
      old.strength != strength ||
      old.stroke != stroke ||
      old.center != center ||
      old.gold != gold;
}

NativeSpatialLesson _switchLesson() {
  const start = 0x1f8, a = 0, b = 2;
  return NativeSpatialLesson([
    (
      explanation: L.t('spatialSwitchLessonEnds'),
      field: (_, side) => Center(
        child: SwitchPanelField(
          size: 3,
          bits: start,
          side: side,
          selected: a,
          highlight: const {a, b},
        ),
      ),
    ),
    (
      explanation: L.t('spatialSwitchLessonFlip'),
      field: (_, side) => Center(
        child: SwitchPanelField(
          size: 3,
          bits: start ^ switchPanelMove(3, a, b),
          side: side,
          highlight: const {0, 1, 2},
        ),
      ),
    ),
  ]);
}

class _SwitchPanelScreenState extends State<SwitchPanelScreen> {
  late final _ladder = LevelLadder(
    gameId: switchPanelLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: switchPanelLevels.length,
  );
  final List<int> _history = [];
  late int _bits;
  int _level = 0;
  int? _from;
  bool _ready = false;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);

  SwitchPanelLevel get _spec => switchPanelLevels[_level];
  bool get _won => _bits == (1 << (_spec.size * _spec.size)) - 1;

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
    if (!mounted) return;
    _start(_ladder.level - 1);
    setState(() => _ready = true);
  }

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _level = level;
      _bits = _spec.start;
      _history.clear();
      _from = null;
      _settled = false;
    });
  }

  Future<void> _press(int cell) async {
    if (_won) return;
    final from = _from;
    final move = from == null ? 0 : switchPanelMove(_spec.size, from, cell);
    setState(() {
      _from = from == cell || move != 0 ? null : cell;
      if (move != 0) {
        _history.add(_bits);
        _bits ^= move;
        _completion.editAccepted();
      }
    });
    if (!_won) return;
    await _completion.saveInlineWin(
      stars: switchPanelStars(_spec, _history.length),
    );
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: L.t('flipSwitchPanelRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _switchLesson,
  );

  GameShell _game(BuildContext context) {
    return GameShell(
      title: L.t('flipSwitchPanel'),
      auroraTransparentField: true,
      onRules: () => showGameRules(
        context,
        title: L.t('flipSwitchPanel'),
        ruleKey: 'flipSwitchPanelRules',
      ),
      hud: [
        if (_ready) ...[
          HudItem(
            label: L.t('level'),
            value: '${_level + 1}/${switchPanelLevels.length}',
            icon: Icons.stacked_bar_chart,
            meaning: HudMeaning.level,
          ),
          HudItem(
            label: L.t('trafficJamMoves'),
            value: '${_history.length}/${_spec.minimum}',
            icon: Icons.swap_horiz,
            widthSample: '888/88',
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
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (!_ready) return const Center(child: CircularProgressIndicator());
        final size = _spec.size;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(size == 3 ? 246.0 : 340.0, constraints.maxWidth - 24),
            );
            return SpatialHintedBoard(
              hint: L.t('flipSwitchPanelHint'),
              hintKey: const ValueKey('switch-panel-inline-rule'),
              board: SwitchPanelField(
                key: const ValueKey('switch-panel-field'),
                size: size,
                bits: _bits,
                selected: _from,
                side: side,
                onTap: _won ? null : _press,
              ),
            );
          },
        );
      },
      auxRow: _ready
          ? AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _history.isEmpty || _won
                      ? null
                      : () => setState(() {
                          _bits = _history.removeLast();
                          _from = null;
                        }),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(_level),
                ),
              ],
            )
          : null,
    );
  }
}

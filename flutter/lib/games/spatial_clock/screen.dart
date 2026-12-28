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
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../diogen/board_completion.dart';

const clockSectorsRoute = '/games/spatial-clock-sectors';
const clockSectorsLevelKey = 'spatial_clock_sectors';

typedef ClockWindow = ({int start, int end, int target});

const clockWindows = <ClockWindow>[
  (start: 25907, end: 25919, target: 5856),
  (start: 18273, end: 18297, target: 930),
  (start: 9686, end: 9734, target: 12108),
  (start: 12310, end: 12400, target: 16146),
  (start: 28151, end: 28331, target: 11462),
  (start: 22715, end: 23075, target: 10504),
  (start: 13193, end: 13913, target: 2378),
  (start: 8184, end: 9384, target: 374),
  (start: 31300, end: 33700, target: 650),
  (start: 9390, end: 12990, target: 650),
];

const ticksPerTurn = 43200;
const ticksPerDegree = 120;

List<int> clockHandAngles(int seconds) => [
  seconds % ticksPerTurn,
  (seconds % 3600) * 12,
  (seconds % 60) * 720,
];

int sectorDeviation(int seconds) {
  final hands = clockHandAngles(seconds)..sort();
  const target = ticksPerTurn ~/ 3;
  return (hands[1] - hands[0] - target).abs() +
      (hands[2] - hands[1] - target).abs() +
      (ticksPerTurn - hands[2] + hands[0] - target).abs();
}

bool clockSectorsSolved(ClockWindow window, int seconds) =>
    seconds >= window.start &&
    seconds <= window.end &&
    sectorDeviation(seconds) == window.target;

String _time(int seconds) => [
  seconds ~/ 3600,
  seconds ~/ 60 % 60,
  seconds % 60,
].map((part) => part.toString().padLeft(2, '0')).join(':');

class ClockSectorsScreen extends StatefulWidget {
  const ClockSectorsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<ClockSectorsScreen> createState() => _ClockSectorsScreenState();
}

class _ClockSectorsScreenState extends State<ClockSectorsScreen> {
  late final _ladder = LevelLadder(
    gameId: clockSectorsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: clockWindows.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  int? _index;
  int _seconds = 0;
  int? _best;
  int? _scrubStart;
  bool _won = false;
  ClockWindow get _window => clockWindows[_index!];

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
      _seconds = _window.start;
      _best = null;
      _scrubStart = null;
      _won = false;
    });
  }

  void _cancelScrub() {
    final start = _scrubStart;
    _scrubStart = null;
    if (start != null && !_won) setState(() => _seconds = start);
  }

  Future<void> _commit(int seconds, int previous) async {
    if (_won) return;
    final nextSeconds = seconds.clamp(_window.start, _window.end);
    if (nextSeconds == previous && !clockSectorsSolved(_window, nextSeconds)) {
      return;
    }
    final error = sectorDeviation(nextSeconds);
    setState(() {
      _seconds = nextSeconds;
      _best = math.min(_best ?? error, error);
      _won = clockSectorsSolved(_window, nextSeconds);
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
    rule: L.t('spatialClockSectorsRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _clockLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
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
      title: L.t('spatialClockSectors'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialClockSectors'),
        ruleKey: 'spatialClockSectorsRules',
      ),
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final window = _window;
        final colors = GamePlaySurface.boardOf(context);
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(constraints.maxWidth - 58, height - 308),
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      L.t('spatialClockSectorsRules'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 5),
                    ClockSectorsFace(seconds: _seconds, side: side),
                    Listener(
                      onPointerCancel: (_) => _cancelScrub(),
                      child: Slider(
                        key: const ValueKey('spatial-clock-slider'),
                        min: window.start.toDouble(),
                        max: window.end.toDouble(),
                        divisions: window.end - window.start,
                        value: _seconds.toDouble(),
                        label: _time(_seconds),
                        activeColor: colors.selected,
                        inactiveColor: colors.boardLine,
                        thumbColor: colors.selected,
                        onChangeStart: _won
                            ? null
                            : (_) => _scrubStart = _seconds,
                        onChanged: _won
                            ? null
                            : (value) {
                                if (_scrubStart != null) {
                                  setState(() => _seconds = value.round());
                                }
                              },
                        onChangeEnd: _won
                            ? null
                            : (value) {
                                final previous = _scrubStart;
                                _scrubStart = null;
                                if (previous != null) {
                                  _commit(value.round(), previous);
                                }
                              },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_time(window.start)),
                        Text(_time(window.end)),
                      ],
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        for (final delta in [-60, -1, 1, 60])
                          TextButton(
                            key: ValueKey('spatial-clock-step-$delta'),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.selected,
                            ),
                            onPressed:
                                _won ||
                                    (_seconds + delta).clamp(
                                          window.start,
                                          window.end,
                                        ) ==
                                        _seconds
                                ? null
                                : () => _commit(_seconds + delta, _seconds),
                            child: Text(
                              delta > 0 ? '+$delta' : '−${delta.abs()}',
                            ),
                          ),
                      ],
                    ),
                    _ClockReading(
                      label: L.t('spatialClockError'),
                      value:
                          '${(sectorDeviation(_seconds) / ticksPerDegree).toStringAsFixed(2)}°',
                      colors: colors,
                    ),
                    if (_best != null && !_won)
                      Text(
                        '${L.t('spatialClockBest')} ${(_best! / ticksPerDegree).toStringAsFixed(2)}°',
                      ),
                    Text('${L.t('level')} ${index + 1}/${clockWindows.length}'),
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
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class ClockSectorsFace extends StatelessWidget {
  const ClockSectorsFace({
    super.key,
    required this.seconds,
    required this.side,
  });

  final int seconds;
  final double side;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _time(seconds),
          key: const ValueKey('spatial-clock-time'),
          style: theme.textTheme.headlineSmall?.copyWith(
            color: colors.onCell,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        SizedBox.square(
          dimension: side,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _ClockFace(clockHandAngles(seconds), colors),
              ),
              if (side >= 140)
                ExcludeSemantics(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      for (final (number, position)
                          in const <(String, Alignment)>[
                            ('12', Alignment(0, -.79)),
                            ('3', Alignment(.79, 0)),
                            ('6', Alignment(0, .79)),
                            ('9', Alignment(-.79, 0)),
                          ])
                        Align(
                          alignment: position,
                          child: Text(
                            number,
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.onCell,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClockReading extends StatelessWidget {
  const _ClockReading({
    required this.label,
    required this.value,
    required this.colors,
  });
  final String label, value;
  final GameColors colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: colors.cell,
      border: Border.all(color: colors.boardLine),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: [
          Text(label),
          Text(
            value,
            style: TextStyle(
              color: colors.inkPlaced,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );
}

NativeSpatialLesson _clockLesson() {
  const start = 3 * 3600, next = start + 20;
  String errorAt(int seconds) =>
      (sectorDeviation(seconds) / ticksPerDegree).toStringAsFixed(2);
  SpatialLessonFrame frame(String text, int seconds) => (
    explanation: text,
    field: (_, side) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClockSectorsFace(seconds: seconds, side: math.max(0, side - 100)),
          Text('${L.t('spatialClockError')} ${errorAt(seconds)}°'),
        ],
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialClockLessonRead'), start),
    frame(
      L.f('spatialClockLessonCompare', {
        'before': errorAt(start),
        'after': errorAt(next),
      }),
      next,
    ),
  ]);
}

class _ClockFace extends CustomPainter {
  const _ClockFace(this.angles, this.colors);
  final List<int> angles;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    if (radius <= 0) return;
    final dial = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(center, radius, Paint()..color = colors.cell);
    final outline = Paint()
      ..color = colors.boardLineStrong
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final handColors = [colors.onCell, colors.link, colors.highlight];
    final sectors = angles.indexed.toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    const toRadians = 2 * math.pi / ticksPerTurn;
    for (var i = 0; i < sectors.length; i++) {
      final (hand, start) = sectors[i];
      final end = i == 2 ? sectors.first.$2 + ticksPerTurn : sectors[i + 1].$2;
      canvas.drawArc(
        dial,
        start * toRadians - math.pi / 2,
        (end - start) * toRadians,
        true,
        Paint()..color = handColors[hand].withValues(alpha: .12),
      );
    }
    canvas.drawCircle(center, radius, outline);
    for (var index = 0; index < 12; index++) {
      final angle = index * math.pi / 6;
      final unit = Offset(math.sin(angle), -math.cos(angle));
      canvas.drawLine(
        center + unit * (radius - 8),
        center + unit * radius,
        outline,
      );
    }
    for (final (index, ticks) in angles.indexed) {
      final angle = ticks * math.pi * 2 / ticksPerTurn;
      final unit = Offset(math.sin(angle), -math.cos(angle));
      final paint = Paint()
        ..color = handColors[index]
        ..strokeWidth = [4.5, 3.4, 2.2][index]
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        center,
        center + unit * radius * [.55, .74, .86][index],
        paint,
      );
    }
    canvas.drawCircle(center, 4, Paint()..color = colors.onCell);
  }

  @override
  bool shouldRepaint(_ClockFace old) =>
      old.angles != angles || old.colors != colors;
}

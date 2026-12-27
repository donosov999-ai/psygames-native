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
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  int? _index;
  int _seconds = 0;
  int? _best;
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
      _won = false;
    });
  }

  void _go(int seconds) {
    final next = seconds.clamp(_window.start, _window.end);
    if (next == _seconds) return;
    setState(() => _seconds = next);
    _completion.editAccepted();
  }

  Future<void> _check() async {
    if (_won || _completion.checking) return;
    final error = sectorDeviation(_seconds);
    setState(() {
      _best = math.min(_best ?? error, error);
      _won = clockSectorsSolved(_window, _seconds);
    });
    if (!_won) {
      await _completion.rejectBoard();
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
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final window = _window;
        return LayoutBuilder(
          builder: (context, constraints) {
            final side = math.max(
              0.0,
              math.min(constraints.maxWidth - 24, height - 225),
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
                    Slider(
                      key: const ValueKey('spatial-clock-slider'),
                      min: window.start.toDouble(),
                      max: window.end.toDouble(),
                      divisions: window.end - window.start,
                      value: _seconds.toDouble(),
                      label: _time(_seconds),
                      onChanged: _won ? null : (value) => _go(value.round()),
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
                            onPressed: _won
                                ? null
                                : () => _go(_seconds + delta),
                            child: Text(
                              delta > 0 ? '+$delta' : '−${delta.abs()}',
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '${L.t('spatialClockError')} ${(sectorDeviation(_seconds) / ticksPerDegree).toStringAsFixed(2)}°',
                    ),
                    if (_best != null && !_won)
                      Text(
                        '${L.t('spatialClockBest')} ${(_best! / ticksPerDegree).toStringAsFixed(2)}°',
                      ),
                    Text('${L.t('level')} ${index + 1}/${clockWindows.length}'),
                    if (!_won)
                      FilledButton(
                        key: const ValueKey('spatial-clock-check'),
                        onPressed: _check,
                        child: Text(L.t('spatialPuzzleCheck')),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_time(seconds), style: theme.textTheme.headlineSmall),
        SizedBox.square(
          dimension: side,
          child: CustomPaint(
            painter: _ClockFace(
              clockHandAngles(seconds),
              theme.colorScheme.onSurface,
              [
                theme.colorScheme.primary,
                theme.colorScheme.tertiary,
                theme.colorScheme.error,
              ],
            ),
          ),
        ),
      ],
    );
  }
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
  const _ClockFace(this.angles, this.ink, this.colors);
  final List<int> angles;
  final Color ink;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    if (radius <= 0) return;
    final outline = Paint()
      ..color = ink
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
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
        ..color = colors[index]
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center, center + unit * (radius - 10), paint);
    }
    canvas.drawCircle(center, 3, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_ClockFace old) =>
      old.angles != angles || old.ink != ink || old.colors != colors;
}

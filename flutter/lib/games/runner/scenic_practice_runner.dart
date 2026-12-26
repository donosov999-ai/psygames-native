import 'dart:math' as math;

import 'package:practice_kit/practice_kit.dart';

import '../pause/eye_gym.dart';
import '../pause/trail_source.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'road_theme.dart';
import 'runner_cues.dart';

typedef ScenicMarker = ({double x, double y, double diameter});

/// The terrain follows the practice clock; there is no steering requirement,
/// score penalty or fake completion before the original program is finished.
abstract class ScenicPracticeRunner
    with RunnerCueSource
    implements LanePilotRun, RunnerInputGate {
  ScenicPracticeRunner(this.id);
  final int id;
  static const _speed = 1.6;
  late final List<int> ends;
  int _count = 0;
  @override
  late RoadCourse course;
  @override
  late RoadState road;
  @override
  RunnerQuestion? get question => null;
  @override
  RoadEvent? get lastAnswer => null;
  @override
  bool get inputUnlocked => false;

  int get elapsedMs => (road.elapsed * 1000).round().clamp(0, ends.last);
  int get secondsLeft => ((ends.last - elapsedMs) / 1000).ceil();
  ScenicMarker? get marker;

  void resetPractice();
  void updatePractice(int elapsedMs);
  bool get practiceDone;

  @override
  int get score => _count;
  @override
  int get goal => possible;
  @override
  int get possible => ends.length;
  @override
  double get progress => elapsedMs / ends.last;
  @override
  RunnerPhase get phase => switch (road.status) {
    RoadStatus.ready => RunnerPhase.ready,
    RoadStatus.running => RunnerPhase.running,
    RoadStatus.paused => RunnerPhase.paused,
    RoadStatus.won => RunnerPhase.passed,
    RoadStatus.failed => RunnerPhase.missed,
  };

  @override
  void restart() {
    _count = 0;
    clearCues();
    resetPractice();
    // Non-terminal checkpoints: the original session, not collision count,
    // decides when to finish the practice.
    course = RoadCourse(
      levelId: id,
      seed: id,
      mode: 'journey',
      speed: _speed,
      rows: [
        for (final (i, ms) in ends.indexed)
          RoadRow.of(
            kind: 'gate',
            id: i,
            z: ms / 1000 * _speed,
            rules: const [RoadRule.any],
            checkpoint: true,
          ),
      ],
    );
    road = roadInitial(course);
  }

  @override
  void choose(int lane) {}
  @override
  void steer(int delta) {}
  @override
  void resume() => road = roadResume(road);
  @override
  void pause() => road = roadPause(road);

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || !seconds.isFinite || seconds <= 0) {
      return;
    }
    road = roadAdvanceFrame(road, seconds, course);
    updatePractice(elapsedMs);
    while (_count < ends.length && elapsedMs >= ends[_count]) {
      emitCue(RunnerCueKind.checkpoint, value: ++_count);
    }
    if (practiceDone) {
      road = road.copy()..status = RoadStatus.won;
      emitCue(RunnerCueKind.won);
    }
  }
}

class EyePracticeRunner extends ScenicPracticeRunner {
  EyePracticeRunner() : super(757) {
    final config = eyeGymLevel(1);
    steps = List.unmodifiable(eyeSteps('full', config.scale));
    speed = config.speed;
    var total = 0;
    ends = List.unmodifiable([
      for (final step in steps) total += step.dur * 1000,
    ]);
    restart();
  }

  late final List<EyeStep> steps;
  late final double speed;
  late EyeGymRun run;
  EyeStep get step => steps[run.position.index];
  bool get palming => step.pattern == 'palming';
  bool get farFocus => step.pattern == 'focus';

  @override
  ScenicMarker? get marker {
    if (palming || farFocus) return null;
    final pos = run.position;
    final dot = eyeDotFor(
      step.pattern,
      pos.local,
      pos.localSec,
      1,
      1,
      0,
      0,
      speed,
    );
    return (x: dot.x * .62, y: -dot.y * .39 - .05, diameter: dot.size);
  }

  @override
  void resetPractice() => run = EyeGymRun(
    steps: steps,
    level: 1,
    byLevel: true,
    speed: speed,
    now: 0,
  );
  @override
  void updatePractice(int elapsedMs) => run.tick(elapsedMs);
  @override
  bool get practiceDone => run.done;
}

class PausePracticeRunner extends ScenicPracticeRunner {
  PausePracticeRunner(this.engine, {required String locale}) : super(758) {
    plan = relaxationSoloPlan(
      engine,
      set: 'relaxation',
      program: 'pmr-groups',
      durationMs: 120000,
      locale: locale,
    );
    final marks = objects(
      plan['timeline'],
    ).map((step) => step['endMs'] as int).toSet().toList()..sort();
    if (marks.isEmpty || marks.last != 120000) {
      throw StateError('Incomplete pause timeline');
    }
    ends = List.unmodifiable(marks);
    restart();
  }

  final Practices engine;
  late final Json plan;
  late Json _session;
  int? _cueMs;
  Json? _cue;
  Json get cue {
    final ms = elapsedMs;
    if (ms != _cueMs) {
      final found = objects(engine.frame(plan, ms)['cues']);
      _cue = found.isEmpty ? <String, Object?>{} : found.first;
      _cueMs = ms;
    }
    return _cue!;
  }

  @override
  ScenicMarker get marker {
    final p = (cue['progress'] as num?)?.toDouble() ?? 0;
    final phase = math.sin(p * math.pi);
    return (
      x: 0.0,
      y: -.08,
      diameter: cue['channel'] == 'tension' ? 26 + phase * 20 : 30.0,
    );
  }

  @override
  void resetPractice() {
    _session = sessionAction(newSession(plan), 'start', 0);
    _cueMs = null;
  }

  @override
  void updatePractice(int elapsedMs) =>
      _session = sessionAction(_session, 'tick', elapsedMs);
  @override
  bool get practiceDone => _session['phase'] == 'completed';
}

const eyePracticeTheme = RunnerRoadTheme(
  track: 0x495a6d,
  trackAlternate: 0x404f64,
  gate: 0x7da7b3,
  gateSign: 0x365e69,
  horizon: 0xead7ed,
  zenith: 0x72839d,
  haze: 0xa5b6c6,
  trail: 0x9debcf,
  quietCheckpoints: true,
);
const pausePracticeTheme = RunnerRoadTheme(
  track: 0x6c6155,
  trackAlternate: 0x564c43,
  gate: 0xb19676,
  gateSign: 0x5d4432,
  horizon: 0xf8e0c4,
  zenith: 0x92817f,
  haze: 0xc7aa9d,
  trail: 0xf2c9a4,
  quietCheckpoints: true,
);

import 'package:practice_kit/practice_kit.dart';

import '../languages/json_asset.dart';
import '../pause/breathing.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// A time-based, hands-optional trail. Its course and HUD share one clock,
/// derived from the same packaged stages as the stand-alone practice.
class BreathRunner with RunnerCueSource implements LanePilotRun {
  BreathRunner(Practices practices)
    : _steps = List.unmodifiable(
        objects(
          practices.program(
            'breathing',
            breathTechFor('extexhale').program,
          )['steps'],
        ).map(
          (step) => (id: step['id'] as String, ms: step['durationMs'] as int),
        ),
      ) {
    if (_steps.isEmpty || _steps.any((s) => s.ms <= 0)) {
      throw StateError('Empty or invalid breathing cycle');
    }
    restart();
  }

  static Future<Practices> load() async =>
      Practices(await loadJsonAsset(practiceCatalogAsset) as Json);

  final List<({String id, int ms})> _steps;
  static const double _speed = 3.5;
  int get cycleMs => _steps.fold(0, (total, step) => total + step.ms);
  int get durationMs => cycleMs * possible;
  @override
  late RoadState road;
  @override
  late RoadCourse course;

  @override
  RunnerQuestion? get question => null;
  @override
  RoadEvent? get lastAnswer => null;
  @override
  int get possible => breathCycleOptions.first;
  @override
  int get goal => possible;
  @override
  int get score => road.gates;
  @override
  double get progress => (road.elapsed * 1000 / durationMs).clamp(0, 1);
  @override
  RunnerPhase get phase => switch (road.status) {
    RoadStatus.ready => RunnerPhase.ready,
    RoadStatus.running => RunnerPhase.running,
    RoadStatus.paused => RunnerPhase.paused,
    RoadStatus.won => RunnerPhase.passed,
    RoadStatus.failed => RunnerPhase.missed,
  };

  ({String id, double progress, int leftSeconds}) get cue {
    var localMs = (road.elapsed * 1000).round() % cycleMs;
    for (final step in _steps) {
      if (localMs < step.ms) {
        return (
          id: step.id,
          progress: localMs / step.ms,
          leftSeconds: ((step.ms - localMs) / 1000).ceil(),
        );
      }
      localMs -= step.ms;
    }
    throw StateError('Invalid breathing phase');
  }

  @override
  void restart() {
    clearCues();
    course = RoadCourse(
      levelId: 740,
      seed: 740,
      speed: _speed,
      lateralSpeed: 1.3,
      gates: possible,
      rows: [
        for (var cycle = 1; cycle <= possible; cycle++)
          RoadRow.of(
            kind: 'gate',
            id: cycle - 1,
            z: cycle * cycleMs / 1000 * _speed,
            rules: const [RoadRule.any],
            checkpoint: true,
          ),
      ],
    );
    road = roadInitial(course);
  }

  @override
  void resume() => road = roadResume(road);
  @override
  void pause() => road = roadPause(road);
  @override
  void choose(int lane) => road = roadSetTarget(road, (lane - 1).toDouble());
  @override
  void steer(int delta) => road = roadChangeLane(road, delta);

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || seconds <= 0 || !seconds.isFinite) {
      return;
    }
    final before = score;
    road = roadAdvanceFrame(road, seconds, course);
    for (var cycle = before + 1; cycle <= score; cycle++) {
      emitCue(RunnerCueKind.checkpoint, value: cycle);
    }
    if (phase == RunnerPhase.passed) emitCue(RunnerCueKind.won);
  }
}

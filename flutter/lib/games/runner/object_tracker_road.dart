import 'dart:math' as math;

import '../object_tracker/model.dart' as tracker;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum TrackingStage { preview, moving, recall, verdict }

typedef TrackingOrb = ({
  double x,
  double y,
  bool marked,
  bool picked,
  String label,
});

/// The first native tracking trial, with independent travel and world clocks.
/// No labels or identifying cues survive into the moving phase.
class ObjectTrackerRoad extends BoardPathRunner {
  ObjectTrackerRoad() : super(837) {
    restart();
  }

  static const firstSeed = 'object-tracker-1';
  static const labels = ['A', 'B', 'C', 'D'];
  static const startLabel = '▶', sendLabel = '✓';
  static const startLane = 2, sendLane = 4;
  late tracker.ObjectTrackerRound trial;
  late tracker.TrackerWorld world;
  TrackingStage stage = TrackingStage.preview;
  final selected = <String>{};
  tracker.ObjectTrackerMetrics? metrics;
  bool stepwise = false;
  double _carryMs = 0;

  int? get selectedIndex {
    if (selected.isEmpty) return null;
    return world.objects.indexWhere((object) => selected.contains(object.id));
  }

  List<TrackingOrb> get visibleOrbs => [
    for (final (i, object) in world.objects.indexed)
      (
        x: object.x,
        y: object.y,
        marked:
            (stage == TrackingStage.preview ||
                stage == TrackingStage.verdict) &&
            trial.targetIds.contains(object.id),
        picked: selected.contains(object.id),
        label: stage == TrackingStage.recall || stage == TrackingStage.verdict
            ? labels[i]
            : '',
      ),
  ];

  @override
  int get score => metrics?.hits ?? selected.length;
  @override
  int get possible => trial.targetCount;
  @override
  int get goal => possible;
  @override
  double get progress => switch (stage) {
    TrackingStage.preview => 0,
    TrackingStage.moving => world.timeMs / trial.durationMs * .8,
    TrackingStage.recall => .8 + .19 * selected.length / trial.targetCount,
    TrackingStage.verdict => 1,
  };
  @override
  bool get inputUnlocked => stage != TrackingStage.moving;

  void setStepwise(bool value) {
    if (!canEdit || stage != TrackingStage.preview) return;
    stepwise = value;
  }

  @override
  void resetBoard() {
    resetClock();
    trial = tracker.generateObjectTrackerRound(firstSeed, 1);
    world = trial.initialWorld.copy();
    selected.clear();
    metrics = null;
    _carryMs = 0;
    stage = TrackingStage.preview;
  }

  @override
  List<String> get gates => [
    for (var i = 0; i <= sendLane; i++)
      switch (stage) {
        TrackingStage.preview when i == startLane => startLabel,
        TrackingStage.recall when i < world.objects.length => labels[i],
        TrackingStage.recall when i == sendLane && selected.isNotEmpty =>
          sendLabel,
        _ => BoardPathRunner.blank,
      },
  ];

  @override
  RunnerQuestion nextStation() => RunnerQuestion(
    '',
    gates,
    -1,
    answerMask: [
      for (final (lane, label) in gates.indexed)
        if (label != BoardPathRunner.blank) 1 << lane,
    ].fold<int>(0, (mask, bit) => mask | bit),
  );

  @override
  RoadStatus? submitGate(int lane) {
    switch (stage) {
      case TrackingStage.preview when lane == startLane:
        stage = TrackingStage.moving;
        _carryMs = 0;
        return null;
      case TrackingStage.recall when lane == sendLane && selected.isNotEmpty:
        final result = tracker.scoreObjectTrackerCompletion(
          trial,
          selected.toList(growable: false),
          durationMs: world.timeMs.round(),
          closeApproaches: world.closeApproaches,
        );
        metrics = result;
        stage = TrackingStage.verdict;
        return finish(tracker.isPassed(result));
      case TrackingStage.recall when lane >= 0 && lane < world.objects.length:
        final id = world.objects[lane].id;
        if (!selected.remove(id) && selected.length < trial.targetCount) {
          selected.add(id);
        }
        emitCue(RunnerCueKind.boardMove);
        return null;
      default:
        return null;
    }
  }

  void stepMotion() {
    if (phase == RunnerPhase.running &&
        stepwise &&
        stage == TrackingStage.moving) {
      _move(250);
    }
  }

  void _move(double ms) {
    world = tracker.advanceTrackerWorld(trial, world, ms);
    if (world.timeMs >= trial.durationMs) {
      stage = TrackingStage.recall;
      _carryMs = 0;
      refreshGateChoices();
    }
  }

  @override
  bool tick(double seconds) {
    if (stage != TrackingStage.moving) return true;
    if (!stepwise) {
      _carryMs += seconds * 1000;
      while (stage == TrackingStage.moving) {
        final step = math.min(16.0, trial.durationMs - world.timeMs);
        if (_carryMs + 1e-8 < step) break;
        _carryMs -= step;
        _move(step);
      }
    }
    return false;
  }
}

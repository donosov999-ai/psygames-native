import 'dart:collection';

import 'pilot_run.dart';
import 'road.dart';

/// A live board publishes one station at a time. Keeping the course identity
/// stable means the native road retains its camera, clock, and scene assets.
abstract class LiveLaneRun implements LanePilotRun {
  LiveLaneRun(this.levelId);

  final int levelId;
  final List<RoadRow> _rows = [];
  @override
  late RoadState road;
  @override
  late RoadCourse course;
  @override
  RoadEvent? lastAnswer;

  /// Publish a station after construction or after a committed crossing.
  /// Null means that no station is pending; [commitCrossing] supplies the
  /// terminal verdict rather than inferring it from a fixed route length.
  RunnerQuestion? nextStation();
  RunnerQuestion? _question;
  @override
  RunnerQuestion? get question => _question;

  RoadStatus? commitCrossing(int lane);
  void resetBoard();

  double get firstGate => 30;
  double get stationGap => 34;
  double get roadSpeed => 6;
  double travelForStation(int index) => index == 0 ? firstGate : stationGap;

  void _appendNext() {
    final next = _question = nextStation();
    if (next == null) return;
    final index = _rows.length;
    final z = (_rows.isEmpty ? 0.0 : _rows.last.z) + travelForStation(index);
    _rows.add(_stationRow(index, next, z));
  }

  RoadRow _stationRow(int index, RunnerQuestion next, double z) => RoadRow.of(
    kind: 'answer',
    id: index,
    z: z,
    prompt: next.prompt,
    options: next.choices,
    correct: next.correctLane,
    answerMask: next.answerMask,
    reward: 1,
  );

  /// Revise only the next, uncommitted station (e.g. a new pouring source).
  /// Past rows and the road clock never move.
  void replaceStation(RunnerQuestion next) {
    if (road.status != RoadStatus.running || question == null) return;
    _rows[road.nextRow] = _stationRow(
      road.nextRow,
      next,
      _rows[road.nextRow].z,
    );
    _question = next;
  }

  /// A real deadline passed before the avatar reached the pending gate.
  /// Recycle the unvisited row instead of recording a fake crossing, and
  /// place the next choice a full travel interval from the current camera.
  void timeoutStation(RoadStatus? result) {
    if (road.status != RoadStatus.running || _question == null) return;
    lastAnswer = null;
    if (result != null) {
      _question = null;
      road = road.copy()..status = result;
      return;
    }
    final next = _question = nextStation();
    if (next == null) {
      road = road.copy()..status = RoadStatus.failed;
      return;
    }
    _rows[road.nextRow] = _stationRow(road.nextRow, next, road.z + stationGap);
    road = roadSetTarget(road, road.x);
  }

  @override
  void restart() {
    resetBoard();
    _rows.clear();
    _appendNext();
    course = RoadCourse(
      levelId: levelId,
      seed: levelId,
      mode: 'journey',
      speed: roadSpeed,
      rows: UnmodifiableListView(_rows),
    );
    road = roadInitial(course);
    lastAnswer = null;
  }

  @override
  RunnerPhase get phase => switch (road.status) {
    RoadStatus.ready => RunnerPhase.ready,
    RoadStatus.running => RunnerPhase.running,
    RoadStatus.paused => RunnerPhase.paused,
    RoadStatus.won => RunnerPhase.passed,
    RoadStatus.failed => RunnerPhase.missed,
  };

  @override
  void resume() {
    if (question != null) road = roadResume(road);
  }

  @override
  void pause() => road = roadPause(road);
  @override
  void choose(int lane) {
    final count = question?.choices.length ?? 3;
    if (lane < 0 || lane >= count) return;
    road = roadSetTarget(
      road,
      count > 3 ? roadGateX(lane, count) : (lane - 1).toDouble(),
    );
  }

  @override
  void steer(int delta) {
    final count = question?.choices.length ?? 3;
    if (count <= 3) {
      road = roadChangeLane(road, delta);
    } else {
      choose((roadGateIndex(road.target, count) + delta).clamp(0, count - 1));
    }
  }

  @override
  void advance(double seconds) {
    final previous = road.nextRow;
    road = roadAdvanceFrame(road, seconds, course);
    if (previous == road.nextRow || question == null) return;
    final crossing = road.events.last;
    lastAnswer = crossing;
    final result = commitCrossing(crossing.gateIndex ?? crossing.lane! + 1);
    if (result == null) {
      _appendNext();
      if (question == null) road.status = RoadStatus.failed;
    } else {
      _question = null;
      road.status = result;
    }
  }
}

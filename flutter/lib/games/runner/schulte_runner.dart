import 'dart:math';

import '../schulte/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The full fixed 5×5 table is the prompt. The player locates a number,
/// selects its row, then physically crosses one of all five column gates.
/// No narrower selection or highlighted answer does the searching for them.
class SchulteRunner extends LiveLaneRun with RunnerCueSource {
  SchulteRunner(this.seed) : super(745) {
    restart();
  }

  final int seed;
  late SchulteGame _table;
  var _departed = false;
  int? row;

  @override
  double get firstGate => 12;
  @override
  double get stationGap => 12;
  @override
  double get roadSpeed => 10;
  static const columns = ['A', 'B', 'C', 'D', 'E'];
  int get size => _table.size;
  int? get target => _table.done ? null : _table.target as int;
  int get errors => _table.errors;
  bool get canSelect => phase == RunnerPhase.running && !_departed;
  bool get canChoose => phase == RunnerPhase.running && row != null;
  List<int> get cells => List.unmodifiable(_table.items.cast<int>());
  @override
  int get score => _table.index;
  @override
  int get goal => possible;
  @override
  int get possible => size * size;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    _table = SchulteGame(level: 1, alphabet: '', rnd: Random(seed));
    _departed = false;
    row = null;
    clearCues();
  }

  @override
  RunnerQuestion nextStation() {
    _departed = false;
    row = null;
    return RunnerQuestion('$target', const ['—', '—', '—', '—', '—'], -1);
  }

  void selectRow(int index) {
    if (!canSelect || index < 0 || index >= size) return;
    row = index;
    final correct = _table.items.indexOf(_table.target) - index * size;
    replaceStation(
      RunnerQuestion(
        '$target',
        columns,
        correct >= 0 && correct < size ? correct : -1,
      ),
    );
  }

  @override
  void choose(int lane) {
    if (!canChoose || lane < 0 || lane >= size) return;
    _departed = true;
    super.choose(lane);
  }

  @override
  void advance(double seconds) {
    if (_departed) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final result = _table.press(row! * size + lane);
    emitCue(
      result == PressResult.miss
          ? RunnerCueKind.gateWrong
          : RunnerCueKind.gateCorrect,
    );
    if (result != PressResult.finished) return null;
    final passed = errors <= schulteLevelErrorsAllowed;
    emitCue(passed ? RunnerCueKind.won : RunnerCueKind.lost);
    return passed ? RoadStatus.won : RoadStatus.failed;
  }
}

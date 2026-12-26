import 'dart:math';

import '../stroop/model.dart';
import '../stroop/screen.dart' show stroopPassAccuracy;
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Four genuine colour gates; no option is removed based on the correct one.
/// Uses the source score/window, but deliberately reports no reaction metric:
/// steering to a road position is different from a direct button press.
class StroopRunner extends LiveLaneRun with RunnerCueSource {
  StroopRunner(this.seed, {required this.label}) : super(746) {
    restart();
  }

  final int seed;
  final String Function(StroopColor) label;
  late StroopGame _game;
  static final settings = StroopLevel.of(1);
  static const _speed = 8.0;
  static final _gate = settings.windowMs * _speed / 1000;
  var _aimed = false;
  int? _choice;
  double _elapsed = 0;
  @override
  double get firstGate => _gate;
  @override
  double get stationGap => _gate;
  @override
  double get roadSpeed => _speed;
  @override
  int get goal => (possible * stroopPassAccuracy).ceil();
  @override
  int get possible => _game.trialsTotal;
  @override
  int get score => _game.hits;
  @override
  double get progress => (score + _game.errors) / possible;
  StroopTrial? get stimulus => _game.awaitingResponse ? _game.trial : null;
  int get misses => _game.misses;
  List<StroopColor> get palette => _game.palette;
  int? get currentChoice => _choice;

  @override
  void resetBoard() {
    _elapsed = 0;
    _game = StroopGame(
      level: 1,
      mode: 'ink',
      rnd: Random(seed),
      nowMs: () => (_elapsed * 1000).round(),
    );
    _aimed = false;
    _choice = null;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    _aimed = false;
    _choice = null;
    if (!_game.nextTrial()) return null;
    return RunnerQuestion(
      label(_game.trial!.word),
      palette.map(label).toList(),
      palette.indexWhere((c) => c.name == _game.correctName),
    );
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running || lane < 0 || lane >= palette.length) {
      return;
    }
    _aimed = true;
    _choice = lane;
    super.choose(lane);
  }

  @override
  void steer(int delta) => choose(
    ((_choice ?? (delta < 0 ? 2 : 1)) + delta).clamp(0, palette.length - 1),
  );

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || seconds <= 0 || !seconds.isFinite) {
      return;
    }
    final row = road.nextRow;
    super.advance(seconds);
    if (row != road.nextRow && phase == RunnerPhase.running) {
      road = roadSetTarget(road, 0);
    }
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    _elapsed = road.elapsed;
    final verdict = _aimed
        ? _game.answer(palette[lane], elapsedMs: settings.windowMs)
        : _game.timeout();
    emitCue(
      verdict == StroopOutcome.hit
          ? RunnerCueKind.gateCorrect
          : RunnerCueKind.gateWrong,
    );
    if (!_game.finished) return null;
    final passed = score >= goal;
    emitCue(passed ? RunnerCueKind.won : RunnerCueKind.lost);
    return passed ? RoadStatus.won : RoadStatus.failed;
  }
}

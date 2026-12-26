import '../sort_tubes/level_bank.dart';
import '../sort_tubes/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Rules and board come from the standalone game, including partial pours.
class WaterRunner extends LiveLaneRun with RunnerCueSource {
  WaterRunner(this.level, {int roadId = 731}) : super(roadId) {
    if (level.hiddenLevel ||
        level.hidden.isNotEmpty ||
        level.moveLimit != 0 ||
        level.field.length != 5 ||
        level.field.opensAt?.any((n) => n > 0) == true ||
        level.field.sealed != 0 ||
        level.field.isSolved) {
      throw ArgumentError('Expected the five visible tubes of the intro level');
    }
    restart();
    if (question == null) throw ArgumentError('No opening pour');
  }

  static Future<TubeLevel> loadLevel() async =>
      (await loadTubeLevelBank()).bank.byLevel(1);
  final TubeLevel level;
  late TubeField _field;
  final _history = <({TubeField field, int from})>[];
  int? _source;
  bool _otherGates = false;
  List<int> _targets = const [];
  ({int from, int to, int amount})? lastPour;

  TubeField get field => _field;
  int? get source => _source;
  int? get carriedColor =>
      _source == null ? null : topColor(_field.tubes[_source!]);
  List<int> get targets => _targets;
  bool get hasMoreGates => _source != null && _receivers(_source!).length > 3;
  bool get canUndo => _history.isNotEmpty && phase == RunnerPhase.running;
  @override
  int get score => _field.doneCount();
  @override
  int get goal => level.colors;
  @override
  int get possible => goal;
  @override
  double get progress => score / goal;

  static String tubeName(int index) => String.fromCharCode(65 + index);

  List<int> _receivers(int source) => [
    for (var to = 0; to < _field.length; to++)
      if (canPour(_field, source, to)) to,
  ];

  bool canSelect(int index) =>
      index >= 0 && index < _field.length && _receivers(index).isNotEmpty;

  @override
  void resetBoard() {
    _field = level.freshField();
    _history.clear();
    _source = null;
    _otherGates = false;
    _targets = const [];
    lastPour = null;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    final current = _source;
    if (current == null || !canSelect(current)) {
      _source = null;
      _otherGates = false;
      for (var i = 0; i < _field.length; i++) {
        if (canSelect(i)) {
          _source = i;
          break;
        }
      }
    }
    if (_source == null) {
      _targets = const [];
      return null;
    }
    return _makeQuestion();
  }

  RunnerQuestion _makeQuestion() {
    final from = _source!;
    final legal = _receivers(from);
    final shown =
        legal.length > 3
              ? legal.skip(_otherGates ? 1 : 0).take(3).toList()
              : [
                  ...legal,
                  ...[
                    for (var i = 0; i < _field.length; i++)
                      if (i != from && !legal.contains(i)) i,
                  ].take(3 - legal.length),
                ]
          ..sort();
    _targets = List.unmodifiable(shown);
    var mask = 0;
    for (final (lane, to) in shown.indexed) {
      if (legal.contains(to)) mask |= 1 << lane;
    }
    return RunnerQuestion(
      '${tubeName(from)} →',
      shown.map(tubeName).toList(),
      shown.indexWhere(legal.contains),
      answerMask: mask,
    );
  }

  void selectSource(int index) {
    if (phase != RunnerPhase.running || index == _source || !canSelect(index)) {
      return;
    }
    _source = index;
    _otherGates = false;
    replaceStation(_makeQuestion());
  }

  void cycleGates() {
    if (phase != RunnerPhase.running || !hasMoreGates) return;
    _otherGates = !_otherGates;
    replaceStation(_makeQuestion());
  }

  void undoPour() {
    if (!canUndo) return;
    final previous = _history.removeLast();
    _field = previous.field;
    _source = previous.from;
    _otherGates = false;
    lastPour = null;
    lastAnswer = null;
    replaceStation(_makeQuestion());
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final from = _source!, to = _targets[lane];
    final after = pour(_field, from, to);
    if (after == null) {
      lastPour = null;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    final amount = after.tubes[to].length - _field.tubes[to].length;
    _history.add((field: _field, from: from));
    // Unlike the standalone animation, keep solved tubes in place under their
    // original letters. They are inert on this introductory board.
    _field = after;
    lastPour = (from: from, to: to, amount: amount);
    _otherGates = false;
    emitCue(RunnerCueKind.gateCorrect, value: amount);
    if (after.isSolved) {
      emitCue(RunnerCueKind.won);
      return RoadStatus.won;
    }
    if (!Iterable<int>.generate(_field.length).any(canSelect)) {
      emitCue(RunnerCueKind.lost);
      return RoadStatus.failed;
    }
    return null;
  }
}

import 'dart:math';

import '../find_differences/model.dart' as differences;
import '../kids_find/model.dart' as odd;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// A staged row and a world-space column gate address one position on the
/// still-visible source board. Blank lanes never submit a nonexistent cell.
abstract class SearchBoardRoad extends BoardPathRunner {
  SearchBoardRoad(super.levelId);

  int? selectedRow;
  int get rowCount;
  int get columnCount;
  bool get reviewing;
  int? cellAt(int row, int column);
  bool acceptsCell(int id);
  bool matchesCell(int id);
  RoadStatus? submitCell(int id);
  @override
  bool get inputUnlocked => !reviewing;

  void selectRow(int row) {
    if (!canEdit || !inputUnlocked || row < 0 || row >= rowCount) return;
    selectedRow = row;
    refreshGateChoices();
  }

  int? gateCell(int lane) {
    final row = selectedRow;
    if (row == null || reviewing || lane < 0 || lane >= columnCount) {
      return null;
    }
    final id = cellAt(row, lane);
    return id != null && acceptsCell(id) ? id : null;
  }

  String cellName(int row, int column) =>
      '${String.fromCharCode(65 + column)}${row + 1}';

  @override
  List<String> get gates => [
    for (var i = 0; i < columnCount; i++)
      if (gateCell(i) != null)
        cellName(selectedRow!, i)
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    var mask = 0;
    for (var lane = 0; lane < columnCount; lane++) {
      if (gateCell(lane) case final cell? when matchesCell(cell)) {
        mask |= 1 << lane;
      }
    }
    return RunnerQuestion('', gates, -1, answerMask: mask);
  }

  @override
  RoadStatus? submitGate(int lane) {
    final id = gateCell(lane);
    return id == null ? null : submitCell(id);
  }
}

/// The introductory odd-one-out score is decided after all five real
/// boards. A wrong choice marks the same board; it does not consume it.
class OddFindRoad extends SearchBoardRoad {
  OddFindRoad(this.seed) : super(833) {
    restart();
  }

  final int seed;
  late Random _rng;
  late odd.FindBoard board;
  int correct = 0, errors = 0;
  int? wrongAt;
  double _reviewLeft = 0, _wrongLeft = 0;

  @override
  int get rowCount => board.side;
  @override
  int get columnCount => board.side;
  @override
  bool get reviewing => _reviewLeft > 0;
  @override
  int get score => correct;
  @override
  int get possible => odd.findBoards;
  @override
  int get goal => possible;
  @override
  double get progress => correct / possible;

  @override
  void resetBoard() {
    resetClock();
    _rng = Random(seed);
    correct = errors = 0;
    _deal();
  }

  void _deal() {
    board = odd.FindBoard.deal(1, _rng);
    selectedRow = null;
    wrongAt = null;
    _reviewLeft = _wrongLeft = 0;
  }

  @override
  int cellAt(int row, int column) => row * board.side + column;
  @override
  bool acceptsCell(int id) => true;
  @override
  bool matchesCell(int id) => id == board.target;

  @override
  RoadStatus? submitCell(int id) {
    if (!matchesCell(id)) {
      errors++;
      wrongAt = id;
      _wrongLeft = .35;
      emitCue(RunnerCueKind.gateWrong);
    } else {
      correct++;
      wrongAt = null;
      _wrongLeft = 0;
      _reviewLeft = .45;
      emitCue(RunnerCueKind.gateCorrect);
    }
    return null;
  }

  @override
  bool tick(double seconds) {
    if (!reviewing) {
      if (_wrongLeft > 0 && (_wrongLeft -= seconds) <= 0) wrongAt = null;
      return true;
    }
    _reviewLeft -= seconds;
    if (_reviewLeft <= 1e-8) {
      _reviewLeft = 0;
      if (correct == possible) {
        timeoutStation(finish(errors <= odd.findErrorsAllowed));
      } else {
        _deal();
        refreshGateChoices();
      }
    }
    return false;
  }
}

/// Fixed design size for the runner's paired location boards. At this size
/// the source generator places the 12 first-level shapes in a 4×3 grid and
/// retains its real jitter, sprite, scaling and rotation differences.
class DifferencesRoad extends SearchBoardRoad {
  DifferencesRoad(this.seed) : super(834) {
    restart();
  }

  final int seed;
  static const width = 320.0, height = 240.0;
  final params = differences.levelParams(1);
  late differences.Rng _rng;
  late List<differences.Shape> original, comparison;
  late Map<(int, int), int> _cells;
  late Set<int> differenceIds;
  final found = <int>{};
  late double remaining;
  int round = 1, cleared = 0, mistakes = 0;
  int? wrongAt;
  double _reviewLeft = 0, _wrongLeft = 0;
  bool? lastRoundCleared;

  @override
  int get rowCount => 3;
  @override
  int get columnCount => 4;
  @override
  bool get reviewing => _reviewLeft > 0;
  @override
  int get score => cleared;
  @override
  int get goal => params.rounds;
  @override
  int get possible => goal;
  @override
  double get progress => cleared / goal;

  @override
  void resetBoard() {
    resetClock();
    _rng = Random(seed).nextDouble;
    round = 1;
    cleared = mistakes = 0;
    _deal();
  }

  void _deal() {
    original = differences.generateScene(
      width,
      height,
      params.objectCount,
      params.spriteAlphabet,
      _rng,
    );
    final changed = differences.withDifference(
      original,
      params.diffCount,
      params.spriteAlphabet,
      _rng,
      subtlety: params.subtlety,
    );
    comparison = changed.shapes;
    differenceIds = changed.diffIdx.toSet();
    _cells = {
      for (final (id, shape) in original.indexed)
        (shape.y ~/ (height / rowCount), shape.x ~/ (width / columnCount)): id,
    };
    remaining = params.roundTimeSec.toDouble();
    selectedRow = null;
    wrongAt = null;
    lastRoundCleared = null;
    _reviewLeft = _wrongLeft = 0;
    found.clear();
  }

  @override
  int? cellAt(int row, int column) => _cells[(row, column)];
  @override
  bool acceptsCell(int id) => !found.contains(id);
  @override
  bool matchesCell(int id) => differenceIds.contains(id);

  void _endRound(bool ok) {
    lastRoundCleared = ok;
    _reviewLeft = .7;
    _wrongLeft = 0;
    wrongAt = null;
    if (ok) cleared++;
    emitCue(ok ? RunnerCueKind.checkpoint : RunnerCueKind.gateWrong);
  }

  @override
  RoadStatus? submitCell(int id) {
    if (!matchesCell(id)) {
      mistakes++;
      wrongAt = id;
      _wrongLeft = .35;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    found.add(id);
    wrongAt = null;
    if (found.length == differenceIds.length) {
      _endRound(true);
    } else {
      emitCue(RunnerCueKind.gateCorrect);
    }
    return null;
  }

  @override
  bool tick(double seconds) {
    if (reviewing) {
      _reviewLeft -= seconds;
      if (_reviewLeft <= 1e-8) {
        _reviewLeft = 0;
        if (round == params.rounds) {
          timeoutStation(finish(cleared == goal));
        } else {
          round++;
          _deal();
          refreshGateChoices();
        }
      }
      return false;
    }
    if (_wrongLeft > 0 && (_wrongLeft -= seconds) <= 0) wrongAt = null;
    remaining = max(0, remaining - seconds);
    if (remaining > 1e-8) return true;
    remaining = 0;
    aimedGate = null;
    _endRound(false);
    timeoutStation(null);
    return false;
  }
}

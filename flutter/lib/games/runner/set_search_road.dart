import 'dart:math';

import '../set_game/model.dart' as match;
import 'road.dart';
import 'runner_cues.dart';
import 'search_board_roads.dart';

/// Six real SET tables from the introductory level. On each table the
/// player can take or return a chosen card through a coordinate gate.
class SetSearchRoad extends SearchBoardRoad {
  SetSearchRoad(this.seed) : super(835) {
    restart();
  }

  final int seed;
  final params = match.levelParams(1);
  late match.Rng _rng;
  late List<match.SetCard> table;
  final picked = <int>[];
  int round = 1, hits = 0, errors = 0;
  double _hold = 0;
  bool? lastRight;

  @override
  int get rowCount => match.setBoardSize ~/ match.setColumns;
  @override
  int get columnCount => match.setColumns;
  @override
  bool get reviewing => _hold > 0;
  @override
  int get score => hits;
  @override
  int get goal => possible - match.setErrorsAllowed;
  @override
  int get possible => params.trials;
  @override
  double get progress => (hits + errors) / possible;

  @override
  void resetBoard() {
    resetClock();
    _rng = Random(seed).nextDouble;
    round = 1;
    hits = errors = 0;
    _deal();
  }

  void _deal() {
    table = match.buildBoard(_rng);
    picked.clear();
    selectedRow = null;
    _hold = 0;
    lastRight = null;
  }

  @override
  int cellAt(int row, int column) => row * columnCount + column;
  @override
  bool acceptsCell(int id) => id >= 0 && id < table.length;
  @override
  bool matchesCell(int id) =>
      picked.contains(id) ||
      picked.length < 2 ||
      match.isSet(table[picked[0]], table[picked[1]], table[id]);

  @override
  RoadStatus? submitCell(int id) {
    if (picked.remove(id)) {
      emitCue(RunnerCueKind.boardMove);
      return null;
    }
    picked.add(id);
    if (picked.length < 3) {
      emitCue(RunnerCueKind.boardMove);
      return null;
    }
    final ok = lastRight = match.isSet(
      table[picked[0]],
      table[picked[1]],
      table[picked[2]],
    );
    if (ok) {
      hits++;
    } else {
      errors++;
    }
    _hold = .7;
    emitCue(ok ? RunnerCueKind.checkpoint : RunnerCueKind.gateWrong);
    return null;
  }

  @override
  bool tick(double seconds) {
    if (!reviewing) return true;
    _hold -= seconds;
    if (_hold <= 1e-8) {
      _hold = 0;
      if (round >= possible) {
        timeoutStation(finish(errors <= match.setErrorsAllowed));
      } else {
        round++;
        _deal();
        refreshGateChoices();
      }
    }
    return false;
  }
}

import 'dart:math';

import '../submarines/model.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'search_board_roads.dart';

/// The original sea, shot budget and end condition; the two halves of a
/// row are selectable banks of three world-space gates.
class SubmarinesRoad extends SearchBoardRoad {
  SubmarinesRoad(this.seed) : super(841) {
    restart();
  }

  final int seed;
  late SubBoard board;

  int get size => board.level.size;
  int get shots => board.sea.shots.length;
  int get points =>
      board.sea.done ? (board.budget - shots) * 10 + 100 : score * 20;
  Set<Cell> get sunkCells => {
    for (final name in board.sea.sunk) ...board.sea.ships[name]!,
  };

  @override
  int get rowCount => size * 2;
  @override
  int get columnCount => 3;
  @override
  bool get reviewing => false;
  @override
  int get score => board.sea.sunk.length;
  @override
  int get goal => possible;
  @override
  int get possible => board.level.fleet.length;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    board = SubBoard.deal(1, Random(seed));
    selectedRow = null;
  }

  Cell coord(int id) => (id ~/ size, id % size);

  @override
  int cellAt(int row, int column) =>
      (row ~/ 2) * size + (row % 2) * columnCount + column;

  @override
  String cellName(int row, int column) =>
      '${String.fromCharCode(65 + (row % 2) * columnCount + column)}${row ~/ 2 + 1}';

  @override
  bool acceptsCell(int id) => !board.sea.shots.containsKey(coord(id));

  @override
  bool matchesCell(int id) => true; // no gate telegraphs an undiscovered ship

  @override
  RoadStatus? submitCell(int id) {
    if (!acceptsCell(id)) return null;
    final (row, col) = coord(id);
    final (shot, _) = board.sea.fire(row, col);
    if (board.sea.done) return finish(shots <= board.budget);
    if (shots >= board.budget) return finish(false);
    // Missing is normal reconnaissance in the source game, not a penalty cue.
    if (shot != ShotResult.miss) emitCue(RunnerCueKind.gateCorrect);
    return null;
  }
}

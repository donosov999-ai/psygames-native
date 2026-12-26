import 'dart:math';

import '../monster_traits/model.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'search_board_roads.dart';

/// Source rule at level 1: a true complete set wins immediately; one
/// extra monster ends the turn, including the exact misses/extras verdict.
class MonsterTraitRoad extends SearchBoardRoad {
  MonsterTraitRoad(this.seed) : super(838) {
    restart();
  }

  final int seed;
  late TraitRound deal;
  final selected = <int>{};
  ({Set<int> missed, Set<int> extras})? grade;

  Monster? get aimedMonster {
    if (aimedGate case final gate? when gateCell(gate) != null) {
      return deal.cards[gateCell(gate)!];
    }
    return null;
  }

  @override
  int get rowCount => 2;
  @override
  int get columnCount => 3;
  @override
  bool get reviewing => false;
  @override
  int get score => selected.length;
  @override
  int get goal => possible;
  @override
  int get possible => deal.cards.length;
  @override
  double get progress => phase == RunnerPhase.passed ? 1 : score / possible;

  @override
  void resetBoard() {
    resetClock();
    deal = TraitRound.deal(1, Random(seed));
    selectedRow = null;
    selected.clear();
    grade = null;
  }

  @override
  int cellAt(int row, int column) => row * columnCount + column;
  @override
  bool acceptsCell(int id) => id >= 0 && id < deal.cards.length;

  // Do not expose which cards are targets before a committed crossing.
  @override
  bool matchesCell(int id) => true;

  void clearMarks() {
    if (!canEdit) return;
    selected.clear();
  }

  @override
  RoadStatus? submitCell(int id) {
    if (!selected.remove(id)) selected.add(id);
    final result = deal.grade(selected);
    if (result.extras.isNotEmpty || result.missed.isEmpty) {
      grade = result;
      return finish(result.extras.isEmpty && result.missed.isEmpty);
    }
    emitCue(RunnerCueKind.boardMove);
    return null;
  }
}

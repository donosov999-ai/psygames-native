import 'dart:math';

import '../hidden_character/model.dart';
import 'board_path_runner.dart';
import 'runner_cues.dart';
import 'road.dart';

/// The original first-level oracle filters the original eight suspects.
/// Page controls stage a station; only crossing asks or makes a guess.
class HiddenCharacterRoad extends BoardPathRunner {
  HiddenCharacterRoad(this.seed) : super(839) {
    restart();
  }

  final int seed;
  static const suspectsPerRow = 4;
  late HiddenRound deal;
  int? pickRow, picked;

  @override
  int get possible => deal.suspects.length;
  @override
  int get goal => possible;
  @override
  int get score =>
      deal.won == true ? possible : possible - deal.remaining.length;
  @override
  double get progress => score / possible;

  int get stars => deal.won != true
      ? 0
      : switch (deal.mistakes) {
          0 => 3,
          1 => 2,
          _ => 1,
        };

  static String suspectName(int index) => String.fromCharCode(65 + index);

  void selectQuestions() {
    if (!canEdit) return;
    pickRow = null;
    refreshGateChoices();
  }

  void selectSuspects(int row) {
    if (!canEdit || row < 0 || row * suspectsPerRow >= possible) return;
    pickRow = row;
    refreshGateChoices();
  }

  Question? questionAt(int lane) {
    if (pickRow != null || lane < 0 || lane >= deal.questions.length) {
      return null;
    }
    final q = deal.questions[lane];
    return deal.wasAskedQuestion(q) ? null : q;
  }

  int? suspectAt(int lane) {
    final row = pickRow;
    if (row == null || lane < 0 || lane >= suspectsPerRow) return null;
    final suspect = row * suspectsPerRow + lane;
    return deal.remaining.contains(suspect) ? suspect : null;
  }

  @override
  List<String> get gates => pickRow == null
      ? [
          for (var lane = 0; lane < deal.questions.length; lane++)
            questionAt(lane) == null ? BoardPathRunner.blank : '?${lane + 1}',
        ]
      : [
          for (var lane = 0; lane < suspectsPerRow; lane++)
            if (suspectAt(lane) case final index?)
              suspectName(index)
            else
              BoardPathRunner.blank,
        ];

  @override
  void resetBoard() {
    resetClock();
    deal = HiddenRound.deal(1, Random(seed));
    pickRow = picked = null;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (questionAt(lane) case final q?) {
      // Both yes and no are successful questions, not answer judgements.
      deal.askQuestion(q);
      emitCue(RunnerCueKind.boardMove);
      if (deal.questions.every(deal.wasAskedQuestion)) {
        pickRow = deal.remaining.first ~/ suspectsPerRow;
      }
      return null;
    }
    if (suspectAt(lane) case final index?) {
      picked = index;
      return finish(deal.pick(index));
    }
    return null;
  }
}

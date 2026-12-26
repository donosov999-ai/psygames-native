import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../mnemonics/model.dart' as mnemo;
import '../targets/model.dart' as targets;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum TargetsRoadStage { gap, response, feedback }

/// A matching square or the physical centre bypass answers one live source
/// stimulus. Steering time affects road points, not exported reaction data.
class TargetsRoad extends BoardPathRunner {
  TargetsRoad(this.seed) : super(824) {
    restart();
  }

  final int seed;
  static final params = targets.TargetsLevel.of(1);
  late targets.TargetsGame _game;
  TargetsRoadStage stage = TargetsRoadStage.gap;
  double _until = 0;
  targets.TargetsOutcome? feedback;
  int hits = 0, correctRejections = 0, balance = 0;
  int bypasses = 0;

  @override
  double get stationGap => 5.5;
  @override
  double get roadSpeed => 11;
  @override
  int get score => hits + correctRejections;
  @override
  int get possible => targets.roundsPerLevel;
  @override
  int get goal => possible - (2 + params.lifeBonus);
  @override
  double get progress => roundsCompleted / possible;
  int get roundsCompleted => hits + correctRejections + _game.errors;
  int get remainingLives => _game.lives;
  int get omissions => _game.omissions;
  int get commissions => _game.commissions;
  int get sourceScore => _game.score;
  bool get showing => stage == TargetsRoadStage.response;
  double get remaining => showing ? max(0, _until - elapsed) : 0;
  targets.TargetsRound? get stimulus => showing ? _game.current : null;
  String? get avatarColor => stimulus?.roadMatchColor;
  int? get avatarSymbol => avatarColor == null ? null : symbolOf(avatarColor!);
  static int rgbOf(String color) => int.parse(color.substring(1), radix: 16);
  static int symbolOf(String color) => targets.targetColors.indexOf(color) + 1;

  @override
  void resetBoard() {
    resetClock();
    _game = targets.TargetsGame(
      startLevel: 1,
      singleLevel: true,
      rnd: Random(seed),
      nowMs: () => (elapsed * 1000).round(),
    );
    hits = correctRejections = balance = bypasses = 0;
    stage = TargetsRoadStage.gap;
    feedback = null;
    _until = targets.targetsFirstGapMs / 1000;
  }

  @override
  bool get inputUnlocked => showing;
  @override
  List<String> get gates {
    final round = stimulus;
    if (round == null) return List.filled(3, BoardPathRunner.blank);
    String tile(int i) {
      final color = round.squares[i];
      return roadColorAnswer(rgbOf(color), symbolOf(color));
    }

    return [tile(0), roadUnderpassAnswer, tile(1)];
  }

  @override
  RunnerQuestion nextStation() {
    final round = stimulus;
    var mask = 0;
    if (round != null) {
      if (round.isTarget) {
        if (round.squares[0] == round.roadMatchColor) mask |= 1;
        if (round.squares[1] == round.roadMatchColor) mask |= 4;
      } else {
        mask = 2;
      }
    }
    return RunnerQuestion('', gates, -1, answerMask: mask);
  }

  RoadStatus? _nextRoundOrFinish() {
    _game.advance();
    if (_game.over) return finish(_game.lives > 0);
    stage = TargetsRoadStage.gap;
    feedback = null;
    _until = elapsed + targets.targetsGapMs / 1000;
    return null;
  }

  RoadStatus? _settle(targets.TargetsOutcome outcome, {bool bypass = false}) {
    switch (outcome) {
      case targets.TargetsOutcome.hit:
        hits++;
        balance++;
        emitCue(RunnerCueKind.gateCorrect);
      case targets.TargetsOutcome.correctReject:
        correctRejections++;
        if (bypass) {
          bypasses++;
          balance++;
          emitCue(RunnerCueKind.boardMove);
        }
        return _nextRoundOrFinish();
      case targets.TargetsOutcome.commission:
        balance--;
        emitCue(RunnerCueKind.gateWrong);
      case targets.TargetsOutcome.omission:
        emitCue(RunnerCueKind.gateWrong);
    }
    feedback = outcome;
    stage = TargetsRoadStage.feedback;
    _until = elapsed + targets.targetsFeedbackMs / 1000;
    if (_game.over) return finish(false);
    return null;
  }

  @override
  bool tick(double seconds) {
    if (elapsed + 1e-8 < _until) return showing;
    switch (stage) {
      case TargetsRoadStage.gap:
        _game.nextRound();
        stage = TargetsRoadStage.response;
        _until = elapsed + params.delayMs / 1000;
        timeoutStation(null);
      case TargetsRoadStage.response:
        aimedGate = null;
        timeoutStation(_settle(_game.timeout()!));
      case TargetsRoadStage.feedback:
        timeoutStation(_nextRoundOrFinish());
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    if (lane == 1) return _settle(_game.timeout()!, bypass: true);
    return _settle(_game.crossFieldSquare(lane ~/ 2)!);
  }
}

/// The source's first words level. A wrong gate uses the original penalty
/// and leaves the same position open. Only a clean full ordering passes.
class MnemoOrderRoad extends BoardPathRunner {
  MnemoOrderRoad(this.seed, this.content, this.locale) : super(825) {
    restart();
  }

  final int seed;
  final mnemo.MnemonicsContent content;
  final String locale;
  static final config = mnemo.levelParams(1);
  static const departMark = '›';
  late List<String> _row;
  late List<String> _shuffled;
  final _accepted = <String>[];
  bool studying = true;
  int errors = 0;
  double studyDuration = 0;
  List<String> get studiedWords =>
      studying ? List.unmodifiable(_row) : const [];
  List<String> get accepted => List.unmodifiable(_accepted);
  int get penaltySeconds => errors * mnemo.mnemoPenaltySeconds;
  int get sourceSeconds => studyDuration.round() + penaltySeconds;
  int get sourceScore => possible - errors;

  static Future<MnemoOrderRoad> load(int seed, String locale) async =>
      MnemoOrderRoad(
        seed,
        mnemo.MnemonicsContent.fromJsonString(
          await rootBundle.loadString('assets/mnemonics.json'),
        ),
        locale,
      );

  @override
  int get possible => config.itemCount;
  @override
  int get goal => possible;
  @override
  int get score => _accepted.length;
  @override
  double get progress => score / possible;
  @override
  double get stationGap => 8;

  @override
  void resetBoard() {
    resetClock();
    final words = content.wordsFor(locale);
    _row = mnemo.dealRow('words', possible, words, Random(seed).nextDouble);
    _shuffled = [..._row]..shuffle(Random(seed ^ 1231));
    _accepted.clear();
    errors = 0;
    studying = true;
    studyDuration = 0;
  }

  @override
  List<String> get gates => studying
      ? const [BoardPathRunner.blank, departMark, BoardPathRunner.blank]
      : [
          for (final word in _shuffled)
            _accepted.contains(word) ? BoardPathRunner.blank : word,
        ];

  @override
  RunnerQuestion nextStation() =>
      RunnerQuestion('', gates, studying ? 1 : _shuffled.indexOf(_row[score]));

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    if (studying) {
      studying = false;
      studyDuration = elapsed;
      emitCue(RunnerCueKind.boardMove);
      return null;
    }
    final chosen = _shuffled[lane];
    if (chosen != _row[score]) {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    _accepted.add(chosen);
    emitCue(RunnerCueKind.gateCorrect);
    return score == possible ? finish(errors == 0) : null;
  }
}

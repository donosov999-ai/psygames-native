import 'dart:math';

import '../picture_pairs/model.dart';
import '../picture_pairs/screen.dart' show PairsTheme;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// One real card per gate, with the source deal, preview and settlement.
class PicturePairsRoad extends BoardPathRunner {
  PicturePairsRoad(this.seed, this.theme) : super(823) {
    restart();
  }

  static Future<PicturePairsRoad> load(int seed) async =>
      PicturePairsRoad(seed, await PairsTheme.load('nzt48'));

  final int seed;
  final PairsTheme theme;
  late PairsGame _game;
  double _preview = 0, _settle = 0;
  double _played = 0;
  TapResult? feedback;

  int get cardCount => _game.cards.length;
  bool get previewing => _preview > 0;
  bool get settling => feedback != null;
  int get previewMs => _game.cfg.previewMs;
  int get moves => _game.moves;
  int get errors => _game.errors;
  String? get boardKey => _game.boardKey;
  int get sourceScore => _game.score(_played.round());

  bool matched(int card) => _game.cards[card].matched;
  int? visibleSymbol(int card) {
    final tile = _game.cards[card];
    return previewing || tile.matched || tile.flipped ? tile.symbol : null;
  }

  @override
  double get stationGap => 8;
  @override
  bool get inputUnlocked => !previewing && !settling;
  @override
  int get score => _game.matchedGroups;
  @override
  int get possible => _game.groups;
  @override
  int get goal => possible;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    _game = PairsGame.common(1, Random(seed));
    _preview = previewMs / 1000;
    _played = _settle = 0;
    feedback = null;
  }

  @override
  List<String> get gates => [
    for (final (i, card) in _game.cards.indexed)
      if (inputUnlocked && !card.matched && !card.flipped)
        '${i + 1}'
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    final choices = gates;
    final neutral = choices.indexed.fold<int>(
      0,
      (mask, choice) =>
          choice.$2 == BoardPathRunner.blank ? mask : mask | 1 << choice.$1,
    );
    // Turning an available card is a legal move, not a correct guess about
    // its hidden face. The source board later evaluates the selected pair.
    return RunnerQuestion('', choices, -1, answerMask: neutral);
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final result = _game.tap(lane);
    switch (result) {
      case TapResult.ignored:
        break;
      case TapResult.opened:
        emitCue(RunnerCueKind.boardMove);
      case TapResult.groupMatched:
        emitCue(RunnerCueKind.gateCorrect);
        _settle = .4;
        feedback = result;
      case TapResult.groupMissed:
        emitCue(RunnerCueKind.gateWrong);
        _settle = .8;
        feedback = result;
    }
    return null;
  }

  @override
  bool tick(double seconds) {
    if (previewing) {
      _preview -= seconds;
      if (_preview <= 1e-8) {
        _preview = 0;
        refreshGateChoices();
      }
      return false;
    }
    _played += seconds;
    if (feedback case final pending?) {
      _settle -= seconds;
      if (_settle > 1e-8) return false;
      feedback = null;
      if (pending == TapResult.groupMatched) {
        _game.settleMatch();
      } else {
        _game.settleMiss();
      }
      if (_game.isWon) {
        timeoutStation(finish(true));
      } else {
        refreshGateChoices();
      }
      return false;
    }
    return true;
  }
}

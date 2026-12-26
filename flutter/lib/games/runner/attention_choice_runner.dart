import 'dart:math';

import '../prl/model.dart';
import '../prl/screen.dart' show prlFeedbackMs;
import '../roll_and_bank/model.dart';
import '../wcst/model.dart';
import '../wcst/screen.dart' show wcstFeedbackMs;
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

class WcstRunner extends ReactiveLaneRun {
  WcstRunner(this.seed) : super(761) {
    restart();
  }
  final int seed;
  late WcstGame _game;
  double? _feedbackEnds;
  WcstOutcome? outcome;
  WcstCard get card => _game.target!;
  SortRule get activeRule => _game.rule;
  int get switches => _game.shiftsTotal;
  int get round => _game.round;
  int get errors => _game.errors;
  int get priorRuleErrors => _game.perseverative;
  @override
  int get score => _game.hits;
  @override
  int get possible => _game.trialsTotal;
  @override
  int get goal => (possible * .55).ceil();
  @override
  double get progress => (score + errors) / possible;
  @override
  bool get inputUnlocked => _feedbackEnds == null;

  @override
  void resetBoard() {
    resetClock();
    _game = WcstGame(level: 1, rnd: Random(seed))..begin();
    _feedbackEnds = null;
    outcome = null;
  }

  @override
  RunnerQuestion nextStation() =>
      const RunnerQuestion('', ['A', 'B', 'C', 'D'], -1);

  @override
  bool tick(double seconds) {
    final end = _feedbackEnds;
    if (end == null) return true;
    if (elapsed + 1e-9 >= end) {
      _game.closeTrial();
      if (_game.finished) {
        timeoutStation(finish(_game.passed));
      } else {
        _game.nextTrial();
        _feedbackEnds = null;
        outcome = null;
      }
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    outcome = _game.pick(lane);
    emitCue(
      outcome == WcstOutcome.hit
          ? RunnerCueKind.gateCorrect
          : RunnerCueKind.gateWrong,
    );
    _feedbackEnds = elapsed + wcstFeedbackMs / 1000;
    return null;
  }
}

class PrlRunner extends ReactiveLaneRun {
  PrlRunner(this.seed) : super(762) {
    restart();
  }
  final int seed;
  late PrlGame _game;
  double _revealAt = 0;
  double _closeAt = 0;
  int get bank => _game.bank;
  int get round => _game.trials.length;
  bool? get payout => _game.revealed ? _game.pending?.rewarded : null;
  double get adaptation => _game.metrics.adaptAcc;
  Choice get hiddenBetterGate => _game.good;
  int get reversals => _game.blockIndex;
  @override
  int get score => _game.trials.where((t) => !t.isError).length;
  @override
  int get possible => _game.params.trialsTotal;
  @override
  int get goal => (possible * prlPassAccuracy).ceil();
  @override
  double get progress => round / possible;
  @override
  bool get inputUnlocked => !_game.locked;
  @override
  bool canAim(int lane) => lane == 0 || lane == 2;

  @override
  void resetBoard() {
    resetClock();
    _game = PrlGame(level: 1, rnd: Random(seed))..begin();
    _revealAt = _closeAt = 0;
  }

  @override
  RunnerQuestion nextStation() => const RunnerQuestion('', ['A', '—', 'B'], -1);

  @override
  bool tick(double seconds) {
    if (!_game.locked) return true;
    if (!_game.revealed && elapsed + 1e-9 >= _revealAt) {
      _game.revealPending();
      emitCue(
        payout == true ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
      );
    }
    if (elapsed + 1e-9 >= _closeAt) {
      _game.closeTrial();
      if (_game.finished) timeoutStation(finish(_game.passed));
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    _game.choose(lane == 0 ? Choice.a : Choice.b);
    _revealAt = elapsed + _game.params.feedbackDelayMs / 1000;
    _closeAt = _revealAt + prlFeedbackMs / 1000;
    return null;
  }
}

class RollBankRunner extends ReactiveLaneRun {
  RollBankRunner(this.seed) : super(763) {
    restart();
  }
  final int seed;
  late RollAndBank _game;
  double _botAt = 0;
  int? lastMover;
  int? face;
  int get playerBank => _game.banked[0];
  int get opponentBank => _game.banked[1];
  int get playerPosition => _game.position[0];
  int get opponentPosition => _game.position[1];
  int get rivalLead => opponentPosition - playerPosition;
  int get banks => _game.banks;
  int get busts => _game.busts;
  bool get botTurn => _game.side == 1;

  @override
  int get score => playerPosition;
  @override
  int get possible => _game.goal;
  @override
  int get goal => possible;
  @override
  double get progress => playerPosition / possible;
  @override
  bool get inputUnlocked => !_game.over && !botTurn;
  @override
  bool canAim(int lane) => lane == 0 || (lane == 2 && _game.unbanked(0) > 0);

  @override
  void resetBoard() {
    resetClock();
    final step = rollAndBankStep(1);
    _game = RollAndBank(
      goal: step.goal,
      botHold: step.botHold,
      headStart: step.headStart,
      rnd: Random(seed),
    );
    lastMover = face = null;
    _botAt = 0;
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', [
    '⚄',
    '—',
    !botTurn && _game.unbanked(0) > 0 ? '⚑' : '—',
  ], -1);

  @override
  bool tick(double seconds) {
    if (!botTurn) return true;
    if (elapsed + 1e-9 < _botAt) return false;
    lastMover = 1;
    if (_game.botWantsToBank) {
      _game.bank();
      face = null;
    } else {
      face = _game.roll();
    }
    if (_game.over) {
      timeoutStation(finish(false));
    } else if (botTurn) {
      _botAt = elapsed + .65;
    } else {
      replaceStation(nextStation());
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    lastMover = 0;
    if (lane == 0) {
      face = _game.roll();
      emitCue(face == 1 ? RunnerCueKind.gateWrong : RunnerCueKind.gateCorrect);
    } else {
      _game.bank();
      face = null;
      emitCue(RunnerCueKind.checkpoint);
    }
    if (_game.over) return finish(true);
    if (botTurn) _botAt = elapsed + .65;
    return null;
  }
}

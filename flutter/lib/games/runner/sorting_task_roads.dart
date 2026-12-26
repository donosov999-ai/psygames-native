import 'dart:math';

import '../animal_queue/model.dart';
import '../kids_sort/model.dart';
import '../tower_london/level_bank.dart';
import '../tower_london/model.dart';
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// One crossing transfers the selected top ball. The source peg capacities,
/// authored targets and five-round scoring are independent of the renderer.
class LondonRoad extends BoardPathRunner {
  LondonRoad(TolLevelSet bank)
    : _level = bank.byLevel(1),
      rounds = bank.rounds,
      super(829) {
    restart();
  }

  static Future<LondonRoad> load() async =>
      LondonRoad(await loadTowerLondonLevelBank());

  final TolLevel _level;
  final int rounds;
  late TolState board;
  final _history = <TolState>[];
  int round = 1, cleared = 0, extra = 0, errors = 0;
  int? source;
  double _reviewDelay = 0;

  TolPuzzle get puzzle => _level.puzzles[(round - 1) % _level.puzzles.length];
  int get moves => _history.length;
  int get stars => tolStars(extra);
  bool get reviewing => _reviewDelay > 0;
  bool get canUndo => canEdit && !reviewing && _history.isNotEmpty;
  String? get cargo => source == null ? null : board.pegs[source!].last;
  @override
  int get score => cleared;
  @override
  int get goal => rounds;
  @override
  int get possible => rounds;
  @override
  double get progress => cleared / rounds;
  @override
  bool get inputUnlocked => !reviewing;

  void _startRound() {
    board = puzzle.start.copy();
    source = null;
    _history.clear();
  }

  @override
  void resetBoard() {
    resetClock();
    round = 1;
    cleared = extra = errors = 0;
    _reviewDelay = 0;
    _startRound();
  }

  void selectPeg(int peg) {
    if (!canEdit || !inputUnlocked || peg < 0 || peg >= board.pegs.length) {
      return;
    }
    if (source == peg) {
      source = null;
    } else if (board.pegs[peg].isNotEmpty) {
      source = peg;
    }
    refreshGateChoices();
  }

  void undoMove() {
    if (!canUndo) return;
    board = _history.removeLast();
    source = null;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < board.pegs.length; i++)
      if (!reviewing && source != null && i != source)
        String.fromCharCode(65 + i)
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() => RunnerQuestion(
    '',
    gates,
    -1,
    answerMask: [
      for (var i = 0; i < board.pegs.length; i++)
        if (!reviewing && source != null && board.canMove(source!, i)) 1 << i,
    ].fold<int>(0, (mask, bit) => mask | bit),
  );

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final next = board.move(source!, lane);
    source = null;
    if (next == null) {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
    } else {
      _history.add(board);
      board = next;
      if (board.key != puzzle.goal.key) {
        emitCue(RunnerCueKind.boardMove);
      } else {
        cleared++;
        extra += max(0, moves - puzzle.minMoves);
        if (cleared == rounds) return finish(tolPassed(extra, rounds));
        _reviewDelay = .6;
        emitCue(RunnerCueKind.checkpoint);
      }
    }
    return null;
  }

  @override
  bool tick(double seconds) {
    if (!reviewing) return true;
    _reviewDelay -= seconds;
    if (_reviewDelay <= 1e-8) {
      _reviewDelay = 0;
      round++;
      _startRound();
      refreshGateChoices();
    }
    return false;
  }
}

/// The order is never revealed by the gates. Each unplaced animal is a
/// candidate; only AnimalQueue.play can approve its place at the door.
class AnimalQueueRoad extends BoardPathRunner {
  AnimalQueueRoad(this.seed) : super(830) {
    restart();
  }

  final int seed;
  late AnimalQueue game;
  int errors = 0;

  int? get drivingAnimal {
    final lane = aimedGate;
    return lane == null ? null : animalFaces.indexOf(game.animals[lane]);
  }

  @override
  int get score => game.queue.length;
  @override
  int get possible => game.animals.length;
  @override
  int get goal => possible;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    game = generateQueue(1, Random(seed)).game;
    errors = 0;
  }

  @override
  List<String> get gates => [
    for (final (i, face) in game.animals.indexed)
      game.queue.contains(i) ? BoardPathRunner.blank : face,
  ];

  @override
  RunnerQuestion nextStation() => RunnerQuestion(
    '',
    gates,
    -1,
    answerMask: game.legal().fold<int>(
      0,
      (mask, animal) => mask | (1 << animal),
    ),
  );

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final next = game.play(lane);
    if (next == null) {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    game = next;
    if (game.done) return finish(true);
    emitCue(RunnerCueKind.gateCorrect);
    return null;
  }
}

/// The two physical baskets do not change when the native rule does. A wrong
/// delivery consumes a card and can be a perseverative error, just as in
/// the standalone game.
class KidsSortRoad extends BoardPathRunner {
  KidsSortRoad(this.seed) : super(831) {
    restart();
  }

  final int seed;
  late KidsSortSession session;
  int get phaseIndex => session.total ~/ session.nCards;
  KidsCard? get card => session.total >= possible
      ? null
      : session.phases[phaseIndex].cards[session.total % session.nCards];
  bool? lastCorrect;

  static const _slots = ['●', BoardPathRunner.blank, '■'];
  static const gatePalette = [0xe11d48, 0x655b7c, 0x2563eb];
  static int? boxForLane(int lane) => switch (lane) {
    0 => 0,
    2 => 1,
    _ => null,
  };

  @override
  int get score => session.total - session.errors;
  @override
  int get possible => session.nCards * session.phases.length;
  @override
  int get goal => possible - session.allowedPerPhase * session.phases.length;
  @override
  double get progress => session.total / possible;

  @override
  List<String> get gates => _slots;

  @override
  void resetBoard() {
    resetClock();
    session = KidsSortSession(
      Random(seed),
      nCards: kidsCardsFor(1),
      phases: kidsPhasesFor(1),
    );
    lastCorrect = null;
  }

  @override
  RunnerQuestion nextStation() {
    final active = card!;
    final expected = kidsTargets.indexWhere(
      (k) =>
          session.phases[phaseIndex].keyOf(k) ==
          session.phases[phaseIndex].keyOf(active),
    );
    return RunnerQuestion('', gates, expected * 2);
  }

  @override
  RoadStatus? submitGate(int lane) {
    final box = boxForLane(lane), active = card;
    if (box == null || active == null) return null;
    final matched = session.answer(phaseIndex + 1, active, box);
    lastCorrect = matched;
    if (session.total == possible) {
      return finish(session.passed);
    }
    emitCue(matched ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    return null;
  }
}

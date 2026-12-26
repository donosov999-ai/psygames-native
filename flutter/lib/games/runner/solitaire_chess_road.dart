import '../solitaire_chess/game.dart';
import '../solitaire_chess/ladder.dart';
import 'board_path_runner.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The source's five introductory boards, 90-second clock, capture-only
/// rules and retry policy. Each destination gate performs one real capture.
class SolitaireChessRoad extends BoardPathRunner {
  SolitaireChessRoad(SolitaireCorpus corpus, int seed)
    : deck = List.unmodifiable(solitaireDeckFor(corpus, 1, seed: seed)),
      super(848) {
    if (deck.length != solitaireDeck) {
      throw StateError('Incomplete Solitaire Chess level 1');
    }
    restart();
  }

  final List<SolitairePuzzle> deck;
  late SolitaireRun source;

  static Future<SolitaireChessRoad> load(int seed) async =>
      SolitaireChessRoad(await SolitaireCorpus.load(), seed);

  @override
  int get possible => deck.length;
  @override
  int get goal => solitairePassClean;
  @override
  int get score => source.attempts.where((a) => a.clean).length;
  @override
  double get progress => source.attempts.length / possible;
  @override
  bool get inputUnlocked => source.verdict == null && !source.finished;

  bool get canSelect => canEdit && inputUnlocked;
  bool get canRetry =>
      canEdit &&
      (source.verdict == null || source.verdict == SolitaireVerdict.stuck);
  bool get canHint => canEdit && source.canHint;

  String label(int cell) =>
      '${String.fromCharCode(97 + cell % source.board.dim)}${source.board.dim - cell ~/ source.board.dim}';

  @override
  List<String> get gates => [
    for (var lane = 0; lane < 3; lane++)
      inputUnlocked && lane < source.targets.length
          ? label(source.targets[lane])
          : BoardPathRunner.blank,
  ];

  @override
  void resetBoard() {
    resetClock();
    source = SolitaireRun(
      level: 1,
      deck: deck,
      now: () => (elapsed * 1000).round(),
    );
  }

  void select(int id) {
    if (!canSelect || id < 0 || id >= source.board.dim * source.board.dim) {
      return;
    }
    final old = source.selected;
    source.selected = null;
    source.targets = const [];
    if (old != id) source.tap(id);
    refreshGateChoices();
  }

  void retryPuzzle() {
    if (!canRetry) return;
    source.restart();
    refreshGateChoices();
  }

  void takeHint() {
    if (!canHint) return;
    source.takeHint();
    refreshGateChoices();
  }

  @override
  bool tick(double seconds) {
    final before = source.step;
    final previousVerdict = source.verdict;
    source.tick();
    if (source.finished) {
      aimedGate = null;
      timeoutStation(finish(source.result!.passed));
      return false;
    }
    if (previousVerdict != SolitaireVerdict.timeout &&
        source.verdict == SolitaireVerdict.timeout) {
      aimedGate = null;
      timeoutStation(null);
      emitCue(RunnerCueKind.gateWrong);
    } else if (before != source.step) {
      refreshGateChoices();
    }
    return inputUnlocked;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!inputUnlocked || lane < 0 || lane >= source.targets.length) {
      return null;
    }
    source.tap(source.targets[lane]);
    emitCue(switch (source.verdict) {
      SolitaireVerdict.solved => RunnerCueKind.gateCorrect,
      SolitaireVerdict.stuck => RunnerCueKind.gateWrong,
      _ => RunnerCueKind.boardMove,
    });
    return null;
  }
}

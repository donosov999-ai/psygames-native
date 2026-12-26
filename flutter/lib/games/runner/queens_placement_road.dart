import '../knights_queens/game.dart';
import '../knights_queens/ladder.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'search_board_roads.dart';

/// The default game mode (Queens), using its own full first deck and live
/// placement model. A row selects four gates, and crossing toggles a square.
class QueensPlacementRoad extends SearchBoardRoad {
  QueensPlacementRoad(KqCorpus corpus, int seed)
    : deck = List.unmodifiable(queensDeckFor(corpus, 1, seed: seed)),
      super(849) {
    if (deck.length != kqDeck) {
      throw StateError('Incomplete Knights and Queens level 1');
    }
    restart();
  }

  final List<QueensPuzzle> deck;
  late QueensRun source;

  static Future<QueensPlacementRoad> load(int seed) async =>
      QueensPlacementRoad(await KqCorpus.load(), seed);

  @override
  int get rowCount => source.board.n;
  @override
  int get columnCount => source.board.n;
  @override
  bool get reviewing =>
      source.verdict == KqVerdict.solved || source.verdict == KqVerdict.timeout;
  @override
  int get possible => deck.length;
  @override
  int get goal => kqPassClean;
  @override
  int get score => source.attempts.where((a) => a.clean).length;
  @override
  double get progress => source.attempts.length / possible;

  bool get canHelp => canEdit && !reviewing;
  bool get canHint => canHelp && source.canHint;

  @override
  int cellAt(int row, int column) => row * columnCount + column;
  @override
  bool acceptsCell(int id) =>
      source.board.canToggle(id) &&
      (source.board.placed.contains(id) ||
          source.board.queens.length < rowCount);
  @override
  bool matchesCell(int id) => true;

  @override
  void resetBoard() {
    resetClock();
    source = QueensRun(
      level: 1,
      deck: deck,
      now: () => (elapsed * 1000).round(),
    );
    selectedRow = null;
  }

  void retryPuzzle() {
    if (!canHelp) return;
    source.restart();
    selectedRow = null;
    refreshGateChoices();
  }

  void takeHint() {
    if (canHint) source.takeHint();
  }

  void checkMistake() {
    if (canHelp) source.whereMistake();
  }

  @override
  bool tick(double seconds) {
    final before = source.step;
    final old = source.verdict;
    source.tick();
    if (source.finished) {
      aimedGate = null;
      timeoutStation(finish(source.result!.passed));
      return false;
    }
    if (old != KqVerdict.timeout && source.verdict == KqVerdict.timeout) {
      aimedGate = null;
      timeoutStation(null);
      emitCue(RunnerCueKind.gateWrong);
    } else if (before != source.step) {
      selectedRow = null;
      refreshGateChoices();
    }
    return !reviewing;
  }

  @override
  RoadStatus? submitCell(int id) {
    source.tap(id);
    emitCue(switch (source.verdict) {
      KqVerdict.solved => RunnerCueKind.gateCorrect,
      KqVerdict.stuck => RunnerCueKind.gateWrong,
      _ => RunnerCueKind.boardMove,
    });
    return null;
  }
}

import '../find_move/corpus.dart';
import '../find_move/game.dart';
import '../find_move/ladder.dart';
import 'board_path_runner.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Exact five-puzzle source session. A tap stages a piece/page; only a
/// crossing moves the piece or confirms its promotion in the real position.
class FindMoveRoad extends BoardPathRunner {
  FindMoveRoad(FindMoveCorpus corpus, int seed)
    : deck = List.unmodifiable(findMoveDeckFor(corpus, 1, seed: seed)),
      super(847) {
    if (deck.length != findMoveDeck) {
      throw StateError('Incomplete Find Move level 1');
    }
    restart();
  }

  final List<FindMovePuzzle> deck;
  late FindMoveRun source;
  late bool whiteBottom;
  int page = 0;

  static Future<FindMoveRoad> load(int seed) async =>
      FindMoveRoad(await FindMoveCorpus.load(), seed);

  @override
  int get possible => deck.length;
  @override
  int get goal => findMovePassClean;
  @override
  int get score => source.attempts.where((a) => a.correct && !a.hinted).length;
  @override
  double get progress => source.attempts.length / possible;
  @override
  bool get inputUnlocked => source.verdict == null && !source.finished;

  bool get canSelect => canEdit && inputUnlocked && source.promotion.isEmpty;
  bool get canHint => canEdit && source.canHint && source.hintSquare == null;
  int get pages => (source.targets.length + 2) ~/ 3;
  String? target(int lane) {
    final i = page * 3 + lane;
    return lane >= 0 && lane < 3 && i < source.targets.length
        ? source.targets[i]
        : null;
  }

  @override
  List<String> get gates => !inputUnlocked
      ? List.filled(3, BoardPathRunner.blank)
      : source.promotion.isNotEmpty
      ? [for (final move in source.promotion) move[4].toUpperCase()]
      : [for (var i = 0; i < 3; i++) target(i) ?? BoardPathRunner.blank];

  @override
  void resetBoard() {
    resetClock();
    source = FindMoveRun(
      level: 1,
      deck: deck,
      now: () => 1000 + (elapsed * 1000).round(),
    );
    whiteBottom = source.whiteBottom;
    page = 0;
  }

  void select(String square) {
    if (!canSelect || !RegExp(r'^[a-h][1-8]$').hasMatch(square)) return;
    final before = source.selected;
    source.selected = null;
    source.targets = const [];
    // Never feed a destination while staging: source.tap would play it.
    if (square != before) source.tap(square);
    page = 0;
    refreshGateChoices();
  }

  void nextPage() {
    if (!canSelect || pages <= 1) return;
    page = (page + 1) % pages;
    refreshGateChoices();
  }

  void takeHint() {
    if (canHint) source.takeHint();
  }

  void _cueVerdict() {
    emitCue(
      source.verdict!.ok ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
    );
  }

  @override
  bool tick(double seconds) {
    final before = source.step;
    final wasReview = source.verdict != null;
    source.tick();
    if (source.finished) {
      aimedGate = null;
      timeoutStation(finish(source.result!.clean >= findMovePassClean));
      return false;
    }
    if (!wasReview && source.verdict != null) {
      // Timeout while driving must not turn into a late chess move.
      aimedGate = null;
      page = 0;
      timeoutStation(null);
      _cueVerdict();
    } else if (source.step != before) {
      page = 0;
      whiteBottom = source.whiteBottom;
      refreshGateChoices();
    }
    return inputUnlocked;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!inputUnlocked) return null;
    final depth = source.moveIndex;
    if (source.promotion.isNotEmpty) {
      if (lane < 0 || lane >= source.promotion.length) return null;
      source.play(source.promotion[lane]);
    } else if (target(lane) case final cell?) {
      source.tap(cell);
    } else {
      return null;
    }
    page = 0;
    if (source.verdict != null) {
      _cueVerdict();
    } else if (source.moveIndex > depth) {
      emitCue(RunnerCueKind.boardMove);
    }
    return null;
  }
}

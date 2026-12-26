import '../card_solitaire/klondike.dart';
import '../card_solitaire/screen.dart' show KlondikeSeeds;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Full standalone first deal played in 3D. Browse groups of real table
/// columns, and commit a stock operation or card move only at the gate.
/// No path or solver runs during play, and hidden cards stay hidden.
class KlondikeRoad extends BoardPathRunner {
  KlondikeRoad(this.deal) : super(832) {
    restart();
  }

  static Future<KlondikeRoad> load() async =>
      KlondikeRoad((await KlondikeSeeds.load()).forLevel(1));

  final ({int seed, int draw}) deal;
  late Klondike game;
  final _history = <Klondike>[];
  Source? selected;
  KMove? hint;
  int page = 0, mistakes = 0, undos = 0, hints = 0;
  static const columnsPerPage = 3;
  static const pageCount = 3;
  static const hintLimit = 3;
  static const stockLane = 0, homeLane = 4;
  static const drawSign = '↓', recycleSign = '↻';

  int get moves => _history.length;
  bool get canUndo => canEdit && _history.isNotEmpty;
  List<PlayingCard> get cargo =>
      selected == null ? const [] : game.cardsOf(selected!) ?? const [];
  @override
  int get score => game.foundations.fold<int>(0, (sum, count) => sum + count);
  @override
  int get goal => 52;
  @override
  int get possible => 52;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    game = Klondike.deal(deal.seed, drawCount: deal.draw);
    _history.clear();
    selected = null;
    hint = null;
    page = mistakes = undos = hints = 0;
  }

  int? columnForLane(int lane) {
    if (lane < 1 || lane > columnsPerPage) return null;
    final col = page * columnsPerPage + lane - 1;
    return col < game.columns.length ? col : null;
  }

  void showPage(int next) {
    if (!canEdit || next < 0 || next >= pageCount) return;
    page = next;
    refreshGateChoices();
  }

  void selectSource(Source source) {
    if (!canEdit) return;
    if (source case FromColumn(:final column)
        when column < 0 || column >= game.columns.length) {
      return;
    }
    if (game.cardsOf(source)?.isNotEmpty != true) return;
    selected = selected == source ? null : source;
    hint = null;
    refreshGateChoices();
  }

  void undoMove() {
    if (!canUndo) return;
    game = _history.removeLast();
    selected = null;
    hint = null;
    undos++;
    refreshGateChoices();
  }

  void showHint() {
    if (!canEdit || hints >= hintLimit) return;
    hint = hintKlondike(game);
    if (hint != null) hints++;
  }

  KMove? moveForGate(int lane) {
    if (lane == stockLane) {
      return game.canDraw() ? const KMove.draw() : null;
    }
    final from = selected;
    if (from == null) return null;
    if (lane == homeLane) {
      return from is FromFoundation ? null : KMove(from, const ToFoundation());
    }
    final to = columnForLane(lane);
    if (to == null || (from is FromColumn && from.column == to)) return null;
    return KMove(from, ToColumn(to));
  }

  @override
  List<String> get gates => [
    for (var lane = 0; lane <= homeLane; lane++)
      if (moveForGate(lane) == null)
        BoardPathRunner.blank
      else if (lane == stockLane)
        game.stock.isEmpty ? recycleSign : drawSign
      else if (lane == homeLane)
        cargo.first.suit.glyph
      else
        '${columnForLane(lane)! + 1}',
  ];

  @override
  RunnerQuestion nextStation() {
    var mask = 0;
    for (var lane = 0; lane <= homeLane; lane++) {
      if (moveForGate(lane) case final move? when game.isLegal(move)) {
        mask |= 1 << lane;
      }
    }
    return RunnerQuestion('', gates, -1, answerMask: mask);
  }

  @override
  RoadStatus? submitGate(int lane) {
    final action = moveForGate(lane);
    if (action == null) return null;
    if (!game.isLegal(action)) {
      mistakes++;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    final before = game;
    game = before.copy()..apply(action);
    _history.add(before);
    selected = null;
    hint = null;
    if (game.won) return finish(true);
    emitCue(
      action.target is ToFoundation
          ? RunnerCueKind.checkpoint
          : RunnerCueKind.boardMove,
    );
    return null;
  }
}

import '../goods_sort/model.dart';
import '../goods_sort/sets.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Fixed introductory board from the same versioned bank as the Goods trail.
Future<GoodsLevel> loadGoodsRunnerLevel() async =>
    GoodsLevelSet.fromJsonString(await loadGoodsTrailData()).byLevel(1);

typedef GoodsCargo = ({int from, int index, int type});

/// Teaching adaptation: only delivery to a shelf that actually completes a
/// triple scores. Optional rearrangement from the standalone game is outside
/// this short route. GoodsPlay remains the authority for moves and collapse.
class GoodsRunner extends LiveLaneRun with RunnerCueSource {
  GoodsRunner(this.level) : super(730) {
    final counts = <int, int>{};
    for (final cell in level.cells) {
      for (final type in cell) {
        counts.update(type, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    // Explicitly scoped to authored intro layouts with a single triple per
    // type and no stock behind the front row. Don't mislabel advanced boards.
    if (level.goal.kind != 'all' ||
        level.cells.length < 4 ||
        counts.isEmpty ||
        level.moveLimit != 0 ||
        counts.values.any((n) => n != kTriple) ||
        level.frozenRow != null ||
        level.col != null ||
        level.scrollRow != null ||
        level.hidden ||
        level.covered.isNotEmpty ||
        level.queue.isNotEmpty ||
        level.back.any((row) => row.isNotEmpty) ||
        level.stuck.isNotEmpty ||
        level.obstacles.any((item) => item != null)) {
      throw ArgumentError(
        'Expected an introductory Goods board with one triple per type',
      );
    }
    possible = counts.length;
    restart();
    if (question == null) {
      throw ArgumentError('Goods board has no opening triple');
    }
  }

  final GoodsLevel level;
  @override
  late final int possible;
  late GoodsPlay _play;
  late GoodsCargo _cargo;
  List<int> _shelves = const [];
  int _triples = 0;

  GoodsBoard get board => _play.board;
  GoodsCargo? get cargo => question == null ? null : _cargo;
  List<int> get shelves => _shelves;
  @override
  int get score => _triples;
  @override
  int get goal => possible;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    _play = GoodsPlay.start(level);
    _shelves = const [];
    _triples = 0;
    clearCues();
  }

  @override
  RunnerQuestion? nextStation() {
    // Needs two goods already on the shelf; the third remains in its source
    // until a validated crossing commits. A miss never consumes cargo.
    for (final (to, cell) in board.cells.indexed) {
      if (cell.length < 2 || board.isFullAt(to)) continue;
      final type = cell.first;
      if (cell.where((item) => item == type).length != 2) continue;
      for (final (from, source) in board.cells.indexed) {
        if (from == to || source.isEmpty || source.last != type) continue;
        final candidate = (from: from, index: source.length - 1, type: type);
        if (_transfer(candidate, to) == null) continue;
        // Prefer other occupied shelves over empty distractors; no shelf
        // shown may alias another, or represent the source of the cargo.
        final alternatives = [
          for (final (id, stock) in board.cells.indexed)
            if (id != from && id != to && stock.isNotEmpty) id,
          for (final (id, stock) in board.cells.indexed)
            if (id != from && id != to && stock.isEmpty) id,
        ];
        if (alternatives.length < 2) continue;
        final lane = (_triples + 1) % 3;
        _cargo = candidate;
        _shelves = List.unmodifiable(
          [...alternatives.take(2)]..insert(lane, to),
        );
        return RunnerQuestion(
          '×$kTriple',
          _shelves.map(shelfName).toList(),
          lane,
        );
      }
    }
    _shelves = const [];
    return null;
  }

  static String shelfName(int id) => String.fromCharCode(65 + id);

  ({GoodsPlay after, CollapseReport report})? _transfer(
    GoodsCargo item,
    int to,
  ) {
    final report = CollapseReport();
    final after = _play.move(item.from, item.index, to, report);
    if (after == null || !report.clearedTypes.contains(item.type)) return null;
    return (after: after, report: report);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final result = _transfer(_cargo, _shelves[lane]);
    if (result == null) {
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    _play = result.after;
    _triples += result.report.clearedTypes.length;
    emitCue(RunnerCueKind.gateCorrect);
    if (_play.won) {
      emitCue(RunnerCueKind.won);
      return RoadStatus.won;
    }
    return null;
  }
}

import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../dots_connect/level_bank.dart';
import '../dots_connect/model.dart' as dots;
import '../one_line/model.dart' as line;
import '../traffic_jam/model.dart';
import '../traffic_jam/screen.dart' show loadTrafficJamBank;
import '../trail_making/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Shared road adapter: board selection is separate from crossing, and a
/// disabled gate never sends a source move.
abstract class BoardPathRunner extends ReactiveLaneRun {
  BoardPathRunner(super.levelId);

  static const blank = '—';
  List<String> get gates;
  bool get canEdit => phase == RunnerPhase.running && aimedGate == null;

  @override
  bool get inputUnlocked => true;
  @override
  double get stationGap => 10;
  @override
  bool tick(double seconds) => true;
  @override
  RunnerQuestion nextStation() => RunnerQuestion('', gates, -1);
  @override
  bool canAim(int lane) =>
      super.canAim(lane) && question!.choices[lane] != blank;

  void refreshGateChoices() => replaceStation(nextStation());

  RoadStatus? afterMove(bool won) {
    if (won) return finish(true);
    emitCue(RunnerCueKind.boardMove);
    return null;
  }
}

/// A gate specifies the whole legal displacement, not one grid cell. This
/// preserves the driving puzzle's move count and does not jump over cars.
class TrafficPathRunner extends BoardPathRunner {
  TrafficPathRunner(this.level) : super(776) {
    restart();
  }

  final TjLevel level;
  late TjBoard board;
  final _history = <TjBoard>[];
  int selection = 0;
  int moves = 0;
  int get _lastPosition => tjSize - board.cars.first.length;

  @override
  int get score => board.positions.first;
  @override
  int get goal => _lastPosition;
  @override
  int get possible => _lastPosition;
  @override
  double get progress => score / possible;

  bool get canUndo => canEdit && _history.isNotEmpty;
  List<TjMove?> get laneMoves {
    final (lo, hi) = board.range(selection);
    return [
      for (var to = 0; to < tjSize - 1; to++)
        if (to < lo || to > hi || to == board.positions[selection])
          null
        else
          TjMove(selection, to),
    ];
  }

  String caption(TjMove move) {
    final delta = move.to - board.positions[move.car];
    final arrow = board.cars[move.car].horizontal
        ? (delta < 0 ? '←' : '→')
        : (delta < 0 ? '↑' : '↓');
    return '$arrow${delta.abs()}';
  }

  @override
  List<String> get gates => [
    for (final move in laneMoves)
      move == null ? BoardPathRunner.blank : caption(move),
  ];

  @override
  void resetBoard() {
    resetClock();
    board = level.board;
    _history.clear();
    selection = moves = 0;
  }

  void selectCar(int car) {
    if (!canEdit || car < 0 || car >= board.cars.length) return;
    selection = car;
    refreshGateChoices();
  }

  void undo() {
    if (!canUndo) return;
    board = _history.removeLast();
    // Source score charges undo as an extra move.
    moves++;
    refreshGateChoices();
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final move = laneMoves[lane]!;
    final next = board.apply(move);
    if (next == null) return null;
    _history.add(board);
    moves++;
    board = next;
    return afterMove(board.solved);
  }

  static Future<TrafficPathRunner> load() async =>
      TrafficPathRunner((await loadTrafficJamBank()).first);
}

/// Draw one cardinal segment per crossing. Source validation still owns
/// walls, foreign endpoints, occupancy and the final full-board requirement.
class DotsPathRunner extends BoardPathRunner {
  DotsPathRunner(this.level) : super(777) {
    restart();
  }

  final dots.DotsLevel level;
  late dots.DotsGame game;
  dots.DotsPair? activePair;
  List<dots.Cell> draft = [];
  List<dots.Cell>? _beforeEdit;
  static const directions = [
    (0, -1, '←'),
    (-1, 0, '↑'),
    (1, 0, '↓'),
    (0, 1, '→'),
  ];

  @override
  int get score => game.filledCells;
  @override
  int get goal => level.playableCells;
  @override
  int get possible => goal;
  @override
  double get progress => score / possible;

  String? ownerAt(dots.Cell cell) =>
      draft.contains(cell) ? activePair!.id : game.owner[cell];

  dots.DotsPair? pairAt(dots.Cell cell) {
    for (final pair in level.pairs) {
      if (pair.isEnd(cell) || game.owner[cell] == pair.id) return pair;
    }
    return null;
  }

  bool mayStartAt(dots.Cell cell) => canEdit && pairAt(cell) != null;

  void beginIndex(int index) {
    if (index >= 0 && index < level.size * level.size) {
      beginAt(dots.Cell(index ~/ level.size, index % level.size));
    }
  }

  void beginAt(dots.Cell cell) {
    if (!mayStartAt(cell)) return;
    final pair = pairAt(cell)!;
    cancelEdit();
    _beforeEdit = game.paths[pair.id];
    activePair = pair;
    final before = _beforeEdit;
    draft = pair.isEnd(cell) || before == null || !before.contains(cell)
        ? [cell]
        : before.sublist(0, before.indexOf(cell) + 1);
    game.clearPath(pair.id);
    refreshGateChoices();
  }

  void cancelEdit() {
    if (!canEdit || activePair == null) return;
    final before = _beforeEdit;
    if (before != null) game.drawPath(activePair!.id, before);
    _clearDraft();
    refreshGateChoices();
  }

  void _clearDraft() {
    draft = [];
    activePair = null;
    _beforeEdit = null;
  }

  dots.Cell? destination(int lane) {
    if (activePair == null || lane < 0 || lane >= directions.length) {
      return null;
    }
    final (dr, dc, _) = directions[lane];
    final previous = draft.last;
    final next = dots.Cell(previous.row + dr, previous.col + dc);
    if (draft.length >= 2 && draft[draft.length - 2] == next) return next;
    if (draft.contains(next) ||
        !game.canExtend(activePair!.id, previous, next)) {
      return null;
    }
    return next;
  }

  @override
  List<String> get gates => [
    for (var lane = 0; lane < directions.length; lane++)
      destination(lane) == null ? BoardPathRunner.blank : directions[lane].$3,
  ];

  @override
  void resetBoard() {
    resetClock();
    game = dots.DotsGame(level);
    _clearDraft();
  }

  @override
  RoadStatus? submitGate(int lane) {
    final next = destination(lane);
    if (next == null) return null;
    if (draft.length >= 2 && draft[draft.length - 2] == next) {
      draft.removeLast();
    } else {
      draft.add(next);
      final pair = activePair!;
      if (pair.isEnd(next)) {
        if (!game.drawPath(pair.id, draft)) {
          draft.removeLast();
          return null;
        }
        _clearDraft();
      }
    }
    return afterMove(game.isWon);
  }

  static Future<DotsPathRunner> load() async =>
      DotsPathRunner((await loadDotsLevelBank()).byLevel(1));
}

/// A vertex gate adds a real graph edge, preserving the source's allowed
/// directions and pass counts. Starting a line never consumes an edge.
class OneLinePathRunner extends BoardPathRunner {
  OneLinePathRunner(this.level) : super(778) {
    restart();
  }

  final line.OneLineLevel level;
  late line.OneLineGame game;
  @override
  int get score => game.passesDone;
  @override
  int get goal => level.totalPasses;
  @override
  int get possible => goal;
  @override
  double get progress => score / possible;
  bool get canUndo => canEdit && game.trail.isNotEmpty;

  List<String> get vertexIds => [for (final v in level.vertices) v.id];
  String label(String id) => String.fromCharCode(65 + vertexIds.indexOf(id));
  line.Edge? edgeTo(String id) {
    if (game.current == null) return null;
    for (final edge in level.edges) {
      if (!game.canWalk(edge)) continue;
      final target = edge.a == game.current ? edge.b : edge.a;
      if (target == id) return edge;
    }
    return null;
  }

  @override
  List<String> get gates => [
    for (final id in vertexIds)
      if (game.current == null || edgeTo(id) != null)
        label(id)
      else
        BoardPathRunner.blank,
  ];

  @override
  void resetBoard() {
    resetClock();
    game = line.OneLineGame(level);
  }

  void undo() {
    if (!canUndo) return;
    game.undo();
    refreshGateChoices();
  }

  void erase() {
    if (!canEdit) return;
    game.reset();
    refreshGateChoices();
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final destination = vertexIds[lane];
    if (game.current == null) {
      game.startAt(destination);
      return null;
    }
    final edge = edgeTo(destination);
    if (edge == null || !game.walk(edge.id)) return null;
    return afterMove(game.isWon);
  }

  static Future<OneLinePathRunner> load() async {
    final data = await rootBundle.load('assets/levels/one_line.json');
    final raw = utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return OneLinePathRunner(
      line.OneLineLevelSet.fromJsonString(raw).byLevel(1),
    );
  }
}

/// Spatially order all six nodes left-to-right by the actual scatter
/// coordinates. The player follows the source chain by driving, not tapping
/// its answer, and the source clock and error threshold still decide the win.
class TrailMakingPathRunner extends BoardPathRunner {
  TrailMakingPathRunner(this.seed, this.locale) : super(779) {
    restart();
  }

  final int seed;
  final String locale;
  static final params = trailLevelParams(1);
  static const fieldWidth = 250.0;
  static const fieldHeight = 150.0;
  late TrailGame game;
  late List<int> laneNodes;

  @override
  int get score => game.current;
  @override
  int get possible => params.totalNodes;
  @override
  int get goal => possible;
  @override
  double get progress => score / possible;
  @override
  double get stationGap => 8;
  int get remainingSeconds => max(0, (params.timeLimitSec - elapsed).ceil());

  @override
  List<String> get gates => [
    for (final index in laneNodes)
      index < game.current
          ? BoardPathRunner.blank
          : game.layout.nodes[index].label,
  ];

  @override
  void resetBoard() {
    resetClock();
    game = TrailGame(
      trailMakeNodes(
        params.mode,
        params.count,
        locale,
        fieldWidth,
        fieldHeight,
        Random(seed),
      ),
    );
    laneNodes = List.generate(
      possible,
      (i) => i,
    )..sort((a, b) => game.layout.nodes[a].x.compareTo(game.layout.nodes[b].x));
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final response = game.tap(laneNodes[lane]);
    switch (response) {
      case TrailStep.done:
        return finish(
          trailPassed(
            seconds: elapsed,
            timeLimitSec: params.timeLimitSec,
            errors: game.errors,
          ),
        );
      case TrailStep.advanced:
        emitCue(RunnerCueKind.gateCorrect);
      case TrailStep.miss:
        emitCue(RunnerCueKind.gateWrong);
      case TrailStep.ignored:
        break;
    }
    return null;
  }
}

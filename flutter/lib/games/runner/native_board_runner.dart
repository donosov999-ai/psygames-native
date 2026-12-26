import '../languages/json_asset.dart';
import '../puzzles/engine.dart';
import '../puzzles/fixed_task.dart';
import '../puzzles/frame.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'runner_hubs.dart';

const nativeBoardRunnerKeys = <String>[
  'runnerFlood',
  'runnerFloodDesc',
  'runnerSameGame',
  'runnerSameGameDesc',
  'runnerFifteen',
  'runnerFifteenDesc',
  'runnerFlip',
  'runnerFlipDesc',
];

enum NativeBoardKind {
  flood('Flood', 'flood', 'runnerFlood', 748, RunnerHub.sorting, 12, 12),
  sameGame(
    'Same Game',
    'same-game',
    'runnerSameGame',
    749,
    RunnerHub.sorting,
    5,
    5,
  ),
  fifteen('Fifteen', 'fifteen', 'runnerFifteen', 750, RunnerHub.spatial, 3, 3),
  flip('Flip', 'flip', 'runnerFlip', 751, RunnerHub.spatial, 3, 3);

  const NativeBoardKind(
    this.mode,
    this.slug,
    this.titleKey,
    this.levelId,
    this.hub,
    this.cols,
    this.rows,
  );
  final String mode, slug, titleKey;
  final int levelId, cols, rows;
  final RunnerHub hub;
  String get route => '/games/$slug-runner';
  String get descriptionKey => '${titleKey}Desc';
  bool get usesRows => this == sameGame || this == flip;
}

/// The bridge commits the real authored move only when a gate is crossed.
/// Native drawing primitives supply visible cell data, not hints or a solver.
class NativeBoardRunner extends LiveLaneRun with RunnerCueSource {
  NativeBoardRunner(this.kind, this.engine, this.task)
    : _game = engine.indexOf(kind.mode),
      super(kind.levelId) {
    if (_game < 0 || task.mode != kind.mode || task.level != 1) {
      throw StateError('No first native board for ${kind.mode}');
    }
    restart();
  }

  static Future<FixedPuzzleTask> loadTask(NativeBoardKind kind) async {
    final sorting = kind.hub == RunnerHub.sorting;
    final data = await loadJsonAsset(
      sorting
          ? 'assets/levels/sorting-trail-siblings.json'
          : 'assets/levels/spatial-trail.json',
    );
    final rows = sorting ? (data as Map)['steps'] as List : data as List;
    final task = rows.cast<Map>().firstWhere(
      (row) =>
          row['level'] == 1 &&
          row[sorting ? 'mode' : 'track'] == kind.mode &&
          row['intro'] != true,
    );
    return FixedPuzzleTask(
      id: task['id'] as String,
      mode: kind.mode,
      params: task['params'] as String,
      seed: task['seed'] as int,
      level: 1,
    );
  }

  final NativeBoardKind kind;
  final TathamEngine engine;
  final FixedPuzzleTask task;
  final int _game;
  String? _snapshot;
  late PuzzleFrame frame;
  late List<List<int>> colours;
  late ({int w, int h}) boardSize;
  late List<int> cells;
  late int _tile;
  var _initialPos = 0;
  var _status = 0;
  var moves = 0;
  var nativeSteps = 0;
  var moveLimit = 0;
  var groupPoints = 0;
  int? pickedRow;
  int? selectedGate;
  bool? lastMoved;

  static const _columnLabels = ['A', 'B', 'C', 'D', 'E'];
  static const floodGateColors = [0xba3049, 0xd8970b, 0x167763];
  static const _floodLabels = ['●', '▲', '■'];

  @override
  double get firstGate => 9;
  @override
  double get stationGap => 9;
  @override
  double get roadSpeed => 10;
  @override
  int get possible =>
      kind.cols * kind.rows - (kind == NativeBoardKind.fifteen ? 1 : 0);
  @override
  int get goal => possible;
  @override
  int get score => switch (kind) {
    NativeBoardKind.flood => _floodArea,
    NativeBoardKind.sameGame => cells.where((cell) => cell == 0).length,
    NativeBoardKind.fifteen =>
      cells.indexed.where((e) => e.$2 == e.$1 + 1).length,
    NativeBoardKind.flip => cells.where((cell) => cell == 2).length,
  };
  @override
  double get progress => score / possible;
  bool get canChoose =>
      phase == RunnerPhase.running && (!kind.usesRows || pickedRow != null);
  bool get canUndo =>
      phase == RunnerPhase.running && selectedGate == null && moves > 0;
  bool get deadEnd =>
      kind == NativeBoardKind.sameGame &&
      _status == 0 &&
      !cells.indexed.any(
        (e) => e.$2 != 0 && _neighbors(e.$1).any((b) => cells[b] == e.$2),
      );

  Iterable<int> _neighbors(int cell) sync* {
    if (cell % kind.cols > 0) yield cell - 1;
    if (cell % kind.cols < kind.cols - 1) yield cell + 1;
    if (cell >= kind.cols) yield cell - kind.cols;
    if (cell + kind.cols < cells.length) yield cell + kind.cols;
  }

  int get _floodArea {
    final seen = <int>{0};
    final queue = [0];
    for (var i = 0; i < queue.length; i++) {
      for (final j in _neighbors(queue[i])) {
        if (cells[j] == cells[0] && seen.add(j)) queue.add(j);
      }
    }
    return seen.length;
  }

  List<int> get _slidable {
    final gap = cells.indexOf(0);
    return [
      for (var i = 0; i < cells.length; i++)
        if (i != gap &&
            (i ~/ kind.cols == gap ~/ kind.cols ||
                i % kind.cols == gap % kind.cols))
          i,
    ];
  }

  ({int x, int y}) centerOf(int col, int row) =>
      (x: (col + 1) * _tile, y: (row + 1) * _tile);

  void _refresh() {
    boardSize = engine.size;
    // The first three share BORDER=TILE/2. Same Game's interior ends
    // two pixels early at the 32-pixel tile size of its authored board.
    final gap = kind == NativeBoardKind.sameGame ? 2 : 0;
    _tile = ((boardSize.w + gap) / (kind.cols + 1)).round();
    if (_tile <= 0 ||
        ((boardSize.h + gap) - _tile * (kind.rows + 1)).abs() > 1) {
      throw StateError('Unexpected native grid size for ${kind.mode}');
    }
    colours = engine.colours;
    frame = PuzzleFrame.parse(engine.draw());
    _status = engine.status;
    final rawStatus = engine.statusText;
    if (kind == NativeBoardKind.flood) {
      final limit = RegExp(r'/\s*(\d+)\s+moves').firstMatch(rawStatus);
      moveLimit = limit == null ? moveLimit : int.parse(limit[1]!);
      for (final (i, color) in floodGateColors.indexed) {
        colours[i + 2] = [color >> 16, (color >> 8) & 255, color & 255];
      }
    }
    if (kind == NativeBoardKind.sameGame) {
      final points = RegExp(r'Score:\s*(\d+)').firstMatch(rawStatus);
      if (points != null) groupPoints = int.parse(points[1]!);
    }
    if (kind == NativeBoardKind.fifteen) {
      final steps = RegExp(r'Moves:\s*(\d+)').firstMatch(rawStatus);
      if (steps != null) nativeSteps = int.parse(steps[1]!);
      colours[0] = [207, 223, 241];
      colours[1] = [29, 50, 82];
      colours[2] = [247, 252, 255];
      colours[3] = [125, 151, 182];
    }
    if (kind == NativeBoardKind.flip) {
      colours[1] = [86, 55, 116];
      colours[2] = [255, 236, 173];
      colours[3] = [74, 51, 98];
      colours[4] = [171, 144, 192];
    }
    cells = [
      for (var y = 0; y < kind.rows; y++)
        for (var x = 0; x < kind.cols; x++) _readCell(centerOf(x, y)),
    ];
    _snapshot = engine.saveGame();
    if (_snapshot == null ||
        (kind == NativeBoardKind.fifteen && cells.toSet().length != 9)) {
      throw StateError('Incomplete native grid for ${kind.mode}');
    }
  }

  int _readCell(({int x, int y}) point) {
    if (kind == NativeBoardKind.fifteen) {
      for (final op in frame.ops.whereType<OpText>()) {
        if (op.x == point.x && op.y == point.y) return int.parse(op.text);
      }
      return 0;
    }
    for (final op in frame.ops.reversed.whereType<OpRect>()) {
      if (op.w < _tile / 2 ||
          op.h < _tile / 2 ||
          point.x < op.x ||
          point.y < op.y ||
          point.x >= op.x + op.w ||
          point.y >= op.y + op.h) {
        continue;
      }
      return op.colour;
    }
    throw StateError('Missing native tile at $point');
  }

  void _apply(void Function() move) {
    engine.withBoardPreserved(() {
      if (!engine.ownsBoard && !engine.restoreGame(_game, _snapshot!)) {
        throw StateError('Could not resume ${kind.mode}');
      }
      move();
      _refresh();
      moves = engine.statePos - _initialPos;
    });
  }

  @override
  void resetBoard() {
    engine.withBoardPreserved(() {
      if (!engine.start(_game, task.params, task.seed)) {
        throw StateError('Could not open ${task.id}');
      }
      groupPoints = 0;
      moveLimit = 0;
      nativeSteps = 0;
      _initialPos = engine.statePos;
      _refresh();
    });
    moves = 0;
    pickedRow = null;
    selectedGate = null;
    lastMoved = null;
    clearCues();
  }

  @override
  RunnerQuestion nextStation() {
    selectedGate = null;
    return _question();
  }

  RunnerQuestion _question() => RunnerQuestion('', switch (kind) {
    NativeBoardKind.flood => _floodLabels,
    NativeBoardKind.fifteen => [
      for (final index in _slidable) '${cells[index]}',
    ],
    _ => _columnLabels.take(kind.cols).toList(),
  }, -1);

  void selectRow(int row) {
    if (phase != RunnerPhase.running ||
        !kind.usesRows ||
        row < 0 ||
        row >= kind.rows ||
        selectedGate != null) {
      return;
    }
    pickedRow = row;
  }

  void undoMove() {
    if (!canUndo) return;
    _apply(() => engine.undo());
    replaceStation(_question());
    lastMoved = null;
  }

  @override
  void choose(int lane) {
    if (!canChoose || lane < 0 || lane >= question!.choices.length) return;
    selectedGate = lane;
    super.choose(lane);
  }

  @override
  void steer(int delta) {
    final count = question?.choices.length ?? 0;
    if (!canChoose || count == 0) return;
    choose(((selectedGate ?? (count - 1) ~/ 2) + delta).clamp(0, count - 1));
  }

  @override
  void advance(double seconds) {
    if (selectedGate != null) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final before = score;
    final movesBefore = moves;
    var cell = switch (kind) {
      NativeBoardKind.flood => cells.indexOf(lane + 2),
      NativeBoardKind.fifteen => _slidable[lane],
      _ => pickedRow! * kind.cols + lane,
    };
    if (cell < 0) cell = 0; // An absent Flood colour cannot alter the board.
    final point = centerOf(cell % kind.cols, cell ~/ kind.cols);
    _apply(() {
      engine.tap(point.x, point.y);
      // Same Game's original input is select the group, then confirm it.
      if (kind == NativeBoardKind.sameGame) engine.tap(point.x, point.y);
    });
    lastMoved = movesBefore != moves;
    if (!lastMoved!) {
      emitCue(RunnerCueKind.gateWrong);
    } else if (score > before) {
      emitCue(RunnerCueKind.checkpoint);
    }
    // Keep the row selected for quick edits; changing it requires no move.
    if (_status == 0) return null;
    selectedGate = null;
    emitCue(_status > 0 ? RunnerCueKind.won : RunnerCueKind.lost);
    return _status > 0 ? RoadStatus.won : RoadStatus.failed;
  }
}

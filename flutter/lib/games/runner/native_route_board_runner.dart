import 'dart:ui';

import '../languages/json_asset.dart';
import '../puzzles/engine.dart';
import '../puzzles/fixed_task.dart';
import '../puzzles/frame.dart';
import '../puzzles/ladder.dart';
import '../puzzles/slide_fixed_boards.dart';
import 'board_path_runner.dart';
import 'road.dart';
import 'runner_cues.dart';

part 'native_grid_action_runners.dart';
part 'native_geometry_runners.dart';
part 'native_sudoku_cell_roads.dart';
part 'native_sudoku_area_roads.dart';
part 'native_sudoku_mark_roads.dart';
part 'native_counting_roads.dart';
part 'native_search_puzzle_roads.dart';
part 'native_chess_puzzle_roads.dart';

enum NativeRouteBoardKind {
  slide('Slide', 781),
  slant('Slant', 782),
  loopy('Loopy', 783),
  galaxies('Galaxies', 784),
  pearl('Pearl', 785),
  bridges('Bridges', 786),
  tracks('Train Tracks', 787),
  untangle('Untangle', 788),
  cube('Cube', 789),
  blackBox('Black Box', 790),
  unruly('Unruly', 797, sudoku: true),
  singles('Singles', 798, sudoku: true),
  undead('Undead', 799, sudoku: true),
  keen('Keen', 800, sudoku: true),
  filling('Filling', 801, sudoku: true),
  tents('Tents', 802, sudoku: true),
  rectangles('Rectangles', 803, sudoku: true),
  palisade('Palisade', 804, sudoku: true),
  mosaic('Mosaic', 805, sudoku: true),
  nonogram('Pattern', 806, sudoku: true),
  range('Range', 807, sudoku: true),
  lightUp('Light Up', 808, sudoku: true),
  magnets('Magnets', 809, sudoku: true),
  mines('Mines', 818),
  code('Guess', 819),
  map('Map', 842),
  domino('Dominosa', 843),
  pegs('Pegs', 844),
  signpost('Signpost', 845),
  inertia('Inertia', 846);

  const NativeRouteBoardKind(this.mode, this.id, {this.sudoku = false});
  final String mode;
  final int id;
  final bool sudoku;
}

/// The shared C engine has one active midend. A runner keeps its own
/// snapshot, and temporarily restores it only to apply a real gesture.
abstract class NativeRouteBoardRunner extends BoardPathRunner {
  NativeRouteBoardRunner(this.kind, this.task, this.engine) : super(kind.id) {
    game = engine.indexOf(kind.mode);
    if (game < 0 || task.mode != kind.mode || task.level != 1) {
      throw StateError('Invalid first-level board for ${kind.mode}');
    }
  }

  final NativeRouteBoardKind kind;
  final FixedPuzzleTask task;
  final TathamEngine engine;
  late final int game;
  late PuzzleFrame frame;
  late List<List<int>> colours;
  late ({int w, int h}) size;
  late String _snapshot;
  int _origin = 0;
  int status = 0;
  int moves = 0;

  bool get canUndo => canEdit && moves > 0;
  @override
  double get progress => score / possible;
  String get snapshot => _snapshot;
  Rect get viewport =>
      Rect.fromLTWH(0, 0, size.w.toDouble(), size.h.toDouble());
  void boardChanged();
  void resetSelection();
  void selectBoardPoint(Offset point);

  void _readBoard() {
    frame = PuzzleFrame.parse(engine.draw());
    colours = engine.colours;
    size = engine.size;
    _snapshot = engine.saveGame()!;
    status = engine.status;
    moves = engine.statePos - _origin;
    boardChanged();
  }

  @override
  void resetBoard() {
    resetClock();
    engine.withBoardPreserved(() {
      final baked = kind == NativeRouteBoardKind.slide
          ? authoredSlideSnapshot(task.params, task.seed)
          : null;
      final ok = baked == null
          ? engine.start(game, task.params, task.seed)
          : engine.restoreGame(game, baked);
      if (!ok) throw StateError('Could not open ${task.id}');
      _origin = engine.statePos;
      _readBoard();
    });
    resetSelection();
  }

  bool _apply(bool Function() action) => engine.withBoardPreserved(() {
    if (!engine.ownsBoard && !engine.restoreGame(game, _snapshot)) {
      throw StateError('Could not restore ${task.id}');
    }
    final before = engine.statePos;
    final accepted = action();
    if (!accepted && !engine.restoreGame(game, _snapshot)) {
      throw StateError('Could not undo an uncommitted gesture');
    }
    _readBoard();
    return accepted && before != engine.statePos;
  });

  void undoNative() {
    if (!canUndo) return;
    _apply(engine.undo);
    resetSelection();
    refreshGateChoices();
  }

  RoadStatus? applyGesture(
    bool Function() action, {
    bool keepSelection = false,
    bool signalRejected = false,
  }) {
    if (!_apply(action)) {
      if (signalRejected) emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    if (!keepSelection) resetSelection();
    if (status < 0) return finish(false);
    return afterMove(status > 0);
  }

  static Future<FixedPuzzleTask> loadTask(
    NativeRouteBoardKind kind, {
    TathamEngine? engine,
  }) async {
    if (kind.sudoku ||
        kind == NativeRouteBoardKind.mines ||
        kind == NativeRouteBoardKind.code ||
        kind == NativeRouteBoardKind.map ||
        kind == NativeRouteBoardKind.domino ||
        kind == NativeRouteBoardKind.pegs ||
        kind == NativeRouteBoardKind.signpost ||
        kind == NativeRouteBoardKind.inertia) {
      await PuzzleModes.load();
      final mode = PuzzleModes.all[kind.mode]!;
      // The ordinary first difficulty, not a smaller lesson board. A fixed
      // runner seed makes an otherwise random new deal replayable.
      final PuzzleStep step;
      if (mode.steps.isEmpty) {
        final source = engine ?? TathamEngine.openPlatform();
        final game = source.indexOf(kind.mode);
        if (game < 0) throw StateError('Missing preset source: ${kind.mode}');
        step = resolveSteps(mode, source, game).first;
      } else {
        step = mode.steps.first;
      }
      final seed = step.seed ?? 174;
      return FixedPuzzleTask(
        id: 'tatham/${kind.mode}/${step.params}#$seed',
        mode: kind.mode,
        params: step.params,
        seed: seed,
        level: 1,
      );
    }
    final list =
        await loadJsonAsset('assets/levels/spatial-trail.json') as List;
    final row = list.cast<Map>().firstWhere(
      (row) =>
          row['track'] == kind.mode &&
          row['level'] == 1 &&
          row['intro'] != true,
    );
    return FixedPuzzleTask(
      id: row['id'] as String,
      mode: kind.mode,
      params: row['params'] as String,
      seed: row['seed'] as int,
      level: 1,
    );
  }

  static Future<NativeRouteBoardRunner> load(NativeRouteBoardKind kind) async {
    final engine = TathamEngine.openPlatform();
    final task = await loadTask(kind, engine: engine);
    return switch (kind) {
      NativeRouteBoardKind.slide => SlideRouteRunner(task, engine),
      NativeRouteBoardKind.slant => SlantRouteRunner(task, engine),
      NativeRouteBoardKind.loopy => LoopyRouteRunner(task, engine),
      NativeRouteBoardKind.galaxies => GalaxiesRouteRunner(task, engine),
      NativeRouteBoardKind.pearl => PearlRouteRunner(task, engine),
      NativeRouteBoardKind.bridges => BridgesRouteRunner(task, engine),
      NativeRouteBoardKind.tracks => TracksRouteRunner(task, engine),
      NativeRouteBoardKind.untangle => UntangleRouteRunner(task, engine),
      NativeRouteBoardKind.cube => CubeRouteRunner(task, engine),
      NativeRouteBoardKind.blackBox => BlackBoxRouteRunner(task, engine),
      NativeRouteBoardKind.unruly => UnrulyCellRoad(task, engine),
      NativeRouteBoardKind.singles => SinglesCellRoad(task, engine),
      NativeRouteBoardKind.undead => UndeadCellRoad(task, engine),
      NativeRouteBoardKind.keen => KeenCellRoad(task, engine),
      NativeRouteBoardKind.filling => FillingAreaRoad(task, engine),
      NativeRouteBoardKind.tents => TentsAreaRoad(task, engine),
      NativeRouteBoardKind.rectangles => RectangleAreaRoad(task, engine),
      NativeRouteBoardKind.palisade => PalisadeAreaRoad(task, engine),
      NativeRouteBoardKind.mosaic => MosaicMarkRoad(task, engine),
      NativeRouteBoardKind.nonogram => NonogramMarkRoad(task, engine),
      NativeRouteBoardKind.range => RangeMarkRoad(task, engine),
      NativeRouteBoardKind.lightUp => LightUpMarkRoad(task, engine),
      NativeRouteBoardKind.magnets => MagnetPairRoad(task, engine),
      NativeRouteBoardKind.mines => MinesRoad(task, engine),
      NativeRouteBoardKind.code => GuessCodeRoad(task, engine),
      NativeRouteBoardKind.map => MapColourRoad(task, engine),
      NativeRouteBoardKind.domino => DominoPairRoad(task, engine),
      NativeRouteBoardKind.pegs => PegJumpRoad(task, engine),
      NativeRouteBoardKind.signpost => SignpostLinkRoad(task, engine),
      NativeRouteBoardKind.inertia => InertiaSlideRoad(task, engine),
    };
  }
}

/// Select a complete warehouse piece, then drive through a destination
/// marker. All reachable placements are available across pages. Each move
/// commits a real native drag, including multi-cell and turning routes.
class SlideRouteRunner extends NativeRouteBoardRunner {
  SlideRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.slide, task, engine) {
    restart();
  }

  late SlideArt art;
  Set<int> selection = {};
  List<int> destinations = [];
  int page = 0;
  static const pageSize = 5;
  static const marks = ['A', 'B', 'C', 'D', 'E'];

  int get columns => art.columns;
  int get rows => art.cells.length ~/ columns;
  int? get anchor =>
      selection.isEmpty ? null : selection.reduce((a, b) => a < b ? a : b);
  List<int> get pageTargets =>
      destinations.skip(page * pageSize).take(pageSize).toList();
  int get pageCount => (destinations.length / pageSize).ceil();
  @override
  int get possible => art.cells.where((c) => c.target && !c.wall).length;
  @override
  int get goal => possible;
  @override
  int get score => status > 0
      ? possible
      : art.cells
            .where((c) => c.target && !c.wall && (c.role ?? -1) >= 6)
            .length;
  @override
  double get progress => (score / possible).clamp(0.0, status > 0 ? 1.0 : .95);
  @override
  Rect get viewport => art.viewport;

  @override
  void boardChanged() {
    final next = SlideArt.parse(frame, size);
    if (next == null) throw StateError('Unrecognised Slide board');
    art = next;
  }

  @override
  void resetSelection() {
    selection = {};
    destinations = [];
    page = 0;
  }

  static const _steps = [(0, -1), (-1, 0), (0, 1), (1, 0)];

  int? _shift(int index, int dx, int dy) {
    final x = index % columns + dx;
    final y = index ~/ columns + dy;
    return x < 0 || x >= columns || y < 0 || y >= rows ? null : y * columns + x;
  }

  Set<int> _pieceAt(int index) {
    final linked = {index};
    final queue = [index];
    for (var i = 0; i < queue.length; i++) {
      final at = queue[i];
      for (final (j, (dy, dx)) in _steps.indexed) {
        final next = _shift(at, dx, dy);
        if (next != null && art.cells[at].joins[j] && linked.add(next)) {
          queue.add(next);
        }
      }
    }
    return linked;
  }

  List<int> _reachable(int origin) {
    final main = (art.cells[origin].role ?? -1) >= 6;
    final seen = {origin};
    final queue = [origin];
    bool fits(int candidate) {
      final dx = candidate % columns - origin % columns;
      final dy = candidate ~/ columns - origin ~/ columns;
      for (final member in selection) {
        final moved = _shift(member, dx, dy);
        if (moved == null) return false;
        final cell = art.cells[moved];
        if (cell.wall ||
            (!main && cell.gate) ||
            (cell.role != null && !selection.contains(moved))) {
          return false;
        }
      }
      return true;
    }

    for (var i = 0; i < queue.length; i++) {
      for (final (dy, dx) in _steps) {
        final next = _shift(queue[i], dx, dy);
        if (next != null && !seen.contains(next) && fits(next)) {
          seen.add(next);
          queue.add(next);
        }
      }
    }
    return queue.skip(1).toList()..sort();
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final index = art.cells.indexWhere((cell) => cell.rect.contains(point));
    if (index < 0 || art.cells[index].role == null) return;
    selection = _pieceAt(index);
    destinations = _reachable(anchor!);
    page = 0;
    refreshGateChoices();
  }

  void nextPage() {
    if (!canEdit || pageCount < 2) return;
    page = (page + 1) % pageCount;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < pageSize; i++)
      i < pageTargets.length ? marks[i] : BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final from = anchor!;
    final to = pageTargets[lane];
    final start = art.cells[from].rect.center;
    final end = art.cells[to].rect.center;
    return applyGesture(() {
      engine.pointer(start.dx.round(), start.dy.round(), 0);
      engine.pointer(end.dx.round(), end.dy.round(), 1);
      engine.pointer(end.dx.round(), end.dy.round(), 2);
      // The native drag is allowed to snap to a neighbouring destination.
      // Reject that snap if it differs from the gate's exact destination.
      final last = engine
          .saveGame()!
          .split('\n')
          .lastWhere((row) => row.startsWith('MOVE    :'), orElse: () => '');
      return last.endsWith(':M$from-$to');
    });
  }
}

class SlantRouteRunner extends NativeRouteBoardRunner {
  SlantRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.slant, task, engine) {
    restart();
  }

  static const marks = ['\\', '·', '/'];
  late int columns, rows, tile;
  late List<int> diagonals;
  int? selection;
  @override
  int get score => diagonals.where((v) => v != 1).length;
  @override
  int get possible => rows * columns;
  @override
  int get goal => possible;
  @override
  double get progress => (score / possible).clamp(0.0, status > 0 ? 1.0 : .95);

  Rect cellRect(int index) => Rect.fromLTWH(
    ((index % columns + 1) * tile).toDouble(),
    ((index ~/ columns + 1) * tile).toDouble(),
    tile.toDouble(),
    tile.toDouble(),
  );

  @override
  void boardChanged() {
    final dimensions = RegExp(r'^(\d+)x(\d+)').firstMatch(task.params)!;
    columns = int.parse(dimensions[1]!);
    rows = int.parse(dimensions[2]!);
    tile = (size.w - 1) ~/ (columns + 2);
    diagonals = List.filled(rows * columns, 1);
    for (final op in frame.ops.whereType<OpLine>()) {
      if ((op.x2 - op.x1).abs() != tile || (op.y2 - op.y1).abs() != tile) {
        continue;
      }
      final x = op.x1 < op.x2 ? op.x1 : op.x2;
      final y = op.y1 < op.y2 ? op.y1 : op.y2;
      if (x % tile != 0 || y % tile != 0) continue;
      final col = x ~/ tile - 1;
      final row = y ~/ tile - 1;
      if (col < 0 || col >= columns || row < 0 || row >= rows) continue;
      diagonals[row * columns + col] =
          (op.x2 - op.x1).sign == (op.y2 - op.y1).sign ? 0 : 2;
    }
  }

  @override
  void resetSelection() => selection = null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final x = point.dx ~/ tile - 1;
    final y = point.dy ~/ tile - 1;
    if (x < 0 || x >= columns || y < 0 || y >= rows) return;
    selection = y * columns + x;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (final (lane, mark) in marks.indexed)
      selection == null || diagonals[selection!] == lane
          ? BoardPathRunner.blank
          : mark,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    final from = diagonals[cell];
    final point = cellRect(cell).center;
    // Left/native clockwise: blank -> backslash -> slash -> blank.
    const cycle = [2, 0, 1];
    return applyGesture(() {
      engine.tap(
        point.dx.round(),
        point.dy.round(),
        right: cycle[from] != lane,
      );
      return true;
    });
  }
}

typedef RouteBoardEdge = ({Offset a, Offset b});

class LoopyRouteRunner extends NativeRouteBoardRunner {
  LoopyRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.loopy, task, engine) {
    restart();
  }

  // Left mouse cycles unknown -> line -> unknown. Right cycles unknown
  // -> excluded -> unknown. Changing a mark is two separate road actions,
  // so a single crossing never submits two hidden board edits.
  static const marks = ['+', '×', '·'];
  late List<RouteBoardEdge> edges;
  late List<int> edgeStates;
  late int tile;
  int? selection;

  @override
  int get possible => edges.length;
  @override
  int get goal => possible;
  @override
  int get score =>
      status > 0 ? possible : edgeStates.where((v) => v != 2).length;
  @override
  double get progress => (score / possible).clamp(0.0, status > 0 ? 1.0 : .95);

  @override
  void boardChanged() {
    final dimensions = RegExp(r'^(\d+)x(\d+)t0').firstMatch(task.params)!;
    final w = int.parse(dimensions[1]!);
    final h = int.parse(dimensions[2]!);
    tile = (size.w - 1) ~/ (w + 1);
    Offset point(int col, int row) => Offset(
      (tile ~/ 2 + tile * col).toDouble(),
      (tile ~/ 2 + tile * row).toDouble(),
    );
    edges = [
      for (var row = 0; row <= h; row++)
        for (var col = 0; col <= w; col++) ...[
          if (col < w) (a: point(col, row), b: point(col + 1, row)),
          if (row < h) (a: point(col, row), b: point(col, row + 1)),
        ],
    ];
    final byMidpoint = {
      for (final (i, edge) in edges.indexed) ((edge.a + edge.b) / 2): i,
    };
    edgeStates = List.filled(edges.length, 2);
    for (final op in frame.ops.whereType<OpLine>()) {
      final mid = Offset((op.x1 + op.x2) / 2, (op.y1 + op.y2) / 2);
      final index = byMidpoint[mid];
      if (index == null) continue;
      final dx = (op.x1 - op.x2).abs();
      final dy = (op.y1 - op.y2).abs();
      if ((dx != tile || dy != 0) && (dx != 0 || dy != tile)) continue;
      if (op.colour == 6) edgeStates[index] = 1;
      if (op.colour == 1 || op.colour == 3 || op.colour == 4) {
        edgeStates[index] = 0;
      }
    }
  }

  @override
  void resetSelection() => selection = null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    double distance = tile * .36;
    int? closest;
    for (final (i, edge) in edges.indexed) {
      final d = ((edge.a + edge.b) / 2 - point).distance;
      if (d < distance) {
        distance = d;
        closest = i;
      }
    }
    if (closest == null) return;
    selection = closest;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (final (i, mark) in marks.indexed)
      if (selection != null && (edgeStates[selection!] == 2 ? i != 2 : i == 2))
        mark
      else
        BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final index = selection!;
    final previous = edgeStates[index];
    final edge = edges[index];
    final point = (edge.a + edge.b) / 2;
    return applyGesture(() {
      engine.tap(
        point.dx.round(),
        point.dy.round(),
        right: lane == 2 ? previous == 1 : lane == 1,
      );
      return true;
    });
  }
}

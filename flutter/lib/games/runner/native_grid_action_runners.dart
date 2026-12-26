part of 'native_route_board_runner.dart';

enum GridRoadDirection {
  west(-1, 0, '←'),
  north(0, -1, '↑'),
  south(0, 1, '↓'),
  east(1, 0, '→');

  const GridRoadDirection(this.dx, this.dy, this.glyph);
  final int dx, dy;
  final String glyph;
  Offset get vector => Offset(dx.toDouble(), dy.toDouble());
}

/// The grid coordinate system belongs to the native game. Tapping the board
/// selects a cell; the selected road lane chooses a side or, on the two
/// games that support it, a centre action.
abstract class GridPortsRouteRunner extends NativeRouteBoardRunner {
  GridPortsRouteRunner(
    super.kind,
    super.task,
    super.engine, {
    ({int columns, int rows})? grid,
  }) {
    if (grid != null) {
      columns = grid.columns;
      rows = grid.rows;
    } else {
      final dimensions = RegExp(r'^(\d+)x(\d+)').firstMatch(task.params)!;
      columns = int.parse(dimensions[1]!);
      rows = int.parse(dimensions[2]!);
    }
  }

  late final int columns, rows;
  late int tile, border;
  int? selection;
  bool secondary = false;
  bool get hasTool => true;
  String get centerGlyph => '';
  List<GridRoadDirection?> get slots => centerGlyph.isEmpty
      ? GridRoadDirection.values
      : const [
          GridRoadDirection.west,
          GridRoadDirection.north,
          null,
          GridRoadDirection.south,
          GridRoadDirection.east,
        ];

  // Native completion, not the number of pencil marks, is the objective.
  @override
  int get possible => 1;
  @override
  int get goal => 1;
  @override
  int get score => status > 0 ? 1 : 0;
  @override
  double get progress => score.toDouble();

  Rect cellRect(int cell) => Rect.fromLTWH(
    (border + cell % columns * tile).toDouble(),
    (border + cell ~/ columns * tile).toDouble(),
    tile.toDouble(),
    tile.toDouble(),
  );

  Offset get selectedPoint => cellRect(selection!).center.floorOffset;

  int? neighbour(int cell, GridRoadDirection d) {
    final x = cell % columns + d.dx;
    final y = cell ~/ columns + d.dy;
    if (x < 0 || x >= columns || y < 0 || y >= rows) return null;
    return y * columns + x;
  }

  bool isSelectable(int cell) => true;
  bool available(GridRoadDirection? direction) =>
      direction == null || neighbour(selection!, direction) != null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final x = ((point.dx - border) / tile).floor();
    final y = ((point.dy - border) / tile).floor();
    if (x < 0 || x >= columns || y < 0 || y >= rows) return;
    final cell = y * columns + x;
    if (!isSelectable(cell)) return;
    selection = cell;
    refreshGateChoices();
  }

  void changeTool() {
    if (!canEdit || !hasTool) return;
    secondary = !secondary;
    refreshGateChoices();
  }

  @override
  void resetBoard() {
    secondary = false;
    super.resetBoard();
  }

  @override
  void resetSelection() => selection = null;

  @override
  List<String> get gates => [
    for (final side in slots)
      selection != null && available(side)
          ? side?.glyph ?? centerGlyph
          : BoardPathRunner.blank,
  ];

  /// Offset from the centre, deliberately inside this cell, rather than a
  /// click exactly on a shared border (whose incident square can differ).
  Offset edgeTap(GridRoadDirection direction) =>
      selectedPoint + direction.vector * (tile * .38).floorToDouble();

  bool nativeMove(GridRoadDirection? direction);

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final direction = slots[lane];
    return applyGesture(
      () => nativeMove(direction),
      keepSelection: true,
      signalRejected: true,
    );
  }
}

extension _NativePoint on Offset {
  Offset get floorOffset => Offset(dx.floorToDouble(), dy.floorToDouble());
}

/// Point-symmetric regions are edited with real native boundary toggles.
/// A galaxy centre on that boundary prevents the corresponding gate.
class GalaxiesRouteRunner extends GridPortsRouteRunner {
  GalaxiesRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.galaxies, task, engine) {
    restart();
  }

  late Set<Offset> centres;
  @override
  bool get hasTool => false;

  @override
  void boardChanged() {
    tile = size.w ~/ (columns + 2);
    border = tile;
    centres = {
      for (final op in frame.ops.whereType<OpCircle>())
        if (op.r == tile ~/ 4) Offset(op.cx.toDouble(), op.cy.toDouble()),
    };
  }

  Offset boundaryPoint(GridRoadDirection direction) =>
      selectedPoint + direction.vector * (tile / 2);

  @override
  bool available(GridRoadDirection? direction) {
    if (direction == null || !super.available(direction)) return false;
    final p = boundaryPoint(direction);
    final side =
        Offset(direction.dy.toDouble(), direction.dx.toDouble()) * (tile / 2);
    return !centres.any(
      (c) =>
          (c - p).distance < 1 ||
          (c - p - side).distance < 1 ||
          (c - p + side).distance < 1,
    );
  }

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final p = boundaryPoint(direction!);
    engine.tap(p.dx.round(), p.dy.round());
    return true;
  }
}

/// Masyu edges use the engine's two real tools: a branch of the loop or
/// a no-line pencil mark. Repeating the same marked edge erases it.
class PearlRouteRunner extends GridPortsRouteRunner {
  PearlRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.pearl, task, engine) {
    restart();
  }

  @override
  void boardChanged() {
    // Default pearl drawing uses a half-tile margin, odd tile length.
    tile = (size.w + 1) ~/ (columns + 1);
    border = tile ~/ 2;
  }

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final p = edgeTap(direction!);
    engine.tap(p.dx.round(), p.dy.round(), right: secondary);
    return true;
  }
}

/// The nearest island in each direction is the only target proposed.
/// Native drag remains authoritative about crossings, blocked connections,
/// double bridges, and locked islands.
class BridgesRouteRunner extends GridPortsRouteRunner {
  BridgesRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.bridges, task, engine) {
    restart();
  }

  late Map<int, int> islands;
  @override
  String get centerGlyph => '⊙';

  @override
  void boardChanged() {
    tile = size.w ~/ (columns + 1);
    border = tile ~/ 2;
    islands = {};
    for (final op in frame.ops.whereType<OpText>()) {
      final clue = int.tryParse(op.text);
      if (clue == null || clue <= 0) continue;
      final col = (op.x - border) ~/ tile;
      final row = (op.y - border) ~/ tile;
      if (col >= 0 && col < columns && row >= 0 && row < rows) {
        islands[row * columns + col] = clue;
      }
    }
  }

  @override
  bool isSelectable(int cell) => islands.containsKey(cell);

  int? targetFor(GridRoadDirection direction) {
    var at = selection;
    while (at != null) {
      at = neighbour(at, direction);
      if (at != null && islands.containsKey(at)) return at;
    }
    return null;
  }

  @override
  bool available(GridRoadDirection? direction) =>
      direction == null ? !secondary : targetFor(direction) != null;

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final source = selectedPoint;
    if (direction == null) {
      engine.tap(source.dx.round(), source.dy.round());
      return true;
    }
    final target = cellRect(targetFor(direction)!).center.floorOffset;
    final base = secondary ? 3 : 0;
    engine.pointer(source.dx.round(), source.dy.round(), base);
    engine.pointer(target.dx.round(), target.dy.round(), base + 1);
    engine.pointer(target.dx.round(), target.dy.round(), base + 2);
    return true;
  }
}

/// Edge gates lay/remove rail or exclude an edge; the centre gate changes
/// a cell's track/no-track flag with the same native click rules.
class TracksRouteRunner extends GridPortsRouteRunner {
  TracksRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.tracks, task, engine) {
    restart();
  }

  @override
  String get centerGlyph => '▣';

  @override
  void boardChanged() {
    // Tracks renders tiles in multiples of six, with one clue tile per side.
    tile = (size.w ~/ (columns + 2)) ~/ 6 * 6;
    border = tile + (size.w - (columns + 2) * tile) ~/ 2;
  }

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final p = direction == null ? selectedPoint : edgeTap(direction);
    engine.tap(p.dx.round(), p.dy.round(), right: secondary);
    return true;
  }
}

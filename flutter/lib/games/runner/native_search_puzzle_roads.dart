part of 'native_route_board_runner.dart';

/// The generated numbers, pair collisions, exclusion marks and verdict are
/// all native Dominosa. A gate is a real click on the selected cell's edge.
class DominoPairRoad extends GridPortsRouteRunner {
  DominoPairRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(
        NativeRouteBoardKind.domino,
        task,
        engine,
        grid: _dimensions(task.params),
      ) {
    restart();
  }

  static ({int columns, int rows}) _dimensions(String params) {
    final order = int.parse(RegExp(r'^\d+').stringMatch(params)!);
    return (columns: order + 2, rows: order + 1);
  }

  @override
  void boardChanged() {
    // The same ¾-tile border as Dominosa's native surface.
    tile = (size.w / (columns + 1.5)).round();
    border = tile * 3 ~/ 4;
    assert(size.w == columns * tile + border * 2);
  }

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final point = edgeTap(direction!);
    engine.tap(point.dx.round(), point.dy.round(), right: secondary);
    return true;
  }
}

typedef _MapTile = ({int base, int? lower, Path? triangle});

/// Map deliberately uses the author's pen interaction: copy pigment via a
/// real drag from a given region, or clear by dragging from the border.
/// Read colour donors from the drawing, including its diagonally split cells.
class MapColourRoad extends NativeRouteBoardRunner {
  MapColourRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.map, task, engine) {
    final dims = RegExp(r'^(\d+)x(\d+)').firstMatch(task.params)!;
    columns = int.parse(dims[1]!);
    rows = int.parse(dims[2]!);
    restart();
  }

  late final int columns, rows;
  late int tile;
  late Map<(int, int), _MapTile> _tiles;
  late Map<int, Offset> donors;
  Offset? selection;
  bool pencil = false;

  static const swatches = ['A', 'B', 'C', 'D'];
  List<int> get roadColors => [
    for (var i = 2; i <= 5; i++)
      (colours[i][0] << 16) | (colours[i][1] << 8) | colours[i][2],
    0x627984,
  ];

  Rect get mapBounds => Rect.fromLTWH(
    tile.toDouble(),
    tile.toDouble(),
    (tile * columns).toDouble(),
    (tile * rows).toDouble(),
  );

  @override
  int get possible => 1;
  @override
  int get goal => 1;
  @override
  int get score => status > 0 ? 1 : 0;

  Iterable<Offset> get samples sync* {
    // Interior of each of the four possible native quadrants. Avoid pencil
    // glyphs, the centre seam and all boundary-dependent rounding.
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        final center = Offset(tile * (x + 1.5), tile * (y + 1.5));
        final r = (tile / 3).floorToDouble();
        yield center + Offset(0, -r);
        yield center + Offset(r, 0);
        yield center + Offset(0, r);
        yield center + Offset(-r, 0);
      }
    }
  }

  int? colourAt(Offset point) {
    if (!mapBounds.contains(point)) return null;
    final tileInfo = _tiles[(point.dx ~/ tile, point.dy ~/ tile)];
    return switch (tileInfo) {
      final cell? when cell.triangle?.contains(point) == true => cell.lower,
      final cell? => cell.base,
      _ => null,
    };
  }

  @override
  void boardChanged() {
    tile = (size.w - 1) ~/ (columns + 2);
    final tiles = <(int, int), _MapTile>{};
    (int, int)? clipTile;
    for (final op in frame.ops) {
      switch (op) {
        case OpClip(:final x, :final y, :final w, :final h):
          clipTile = w == tile && h == tile ? (x ~/ tile, y ~/ tile) : null;
        case OpUnclip():
          clipTile = null;
        case OpRect(:final x, :final y, :final w, :final h, :final colour)
            when clipTile != null &&
                x % tile == 0 &&
                y % tile == 0 &&
                w == tile &&
                h == tile &&
                (colour == 0 || colour >= 2 && colour <= 5):
          tiles[clipTile] = (base: colour, lower: null, triangle: null);
        case OpPoly(:final fill, :final outline, :final points)
            when clipTile != null &&
                outline == 1 &&
                points.length == 6 &&
                (fill == 0 || fill >= 2 && fill <= 5):
          final cell = tiles[clipTile];
          if (cell == null) break;
          final triangle = Path()
            ..moveTo(points[0].toDouble(), points[1].toDouble());
          triangle.lineTo(points[2].toDouble(), points[3].toDouble());
          triangle.lineTo(points[4].toDouble(), points[5].toDouble());
          triangle.close();
          tiles[clipTile] = (base: cell.base, lower: fill, triangle: triangle);
        default:
          break;
      }
    }
    _tiles = tiles;
    donors = {};
    for (final point in samples) {
      if (colourAt(point) case final colour? when colour >= 2 && colour <= 5) {
        donors.putIfAbsent(colour, () => point);
      }
    }
  }

  void changeTool() {
    if (!canEdit) return;
    pencil = !pencil;
    refreshGateChoices();
  }

  @override
  void resetBoard() {
    pencil = false;
    super.resetBoard();
  }

  @override
  void resetSelection() => selection = null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit || !mapBounds.contains(point)) return;
    selection = point.floorOffset;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < 4; i++)
      selection != null && donors.containsKey(2 + i)
          ? swatches[i]
          : BoardPathRunner.blank,
    selection == null ? BoardPathRunner.blank : '×',
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final point = selection!;
    final source = lane == 4 ? Offset.zero : donors[2 + lane]!;
    final button = pencil && lane < 4 ? 3 : 0;
    return applyGesture(
      () {
        engine.pointer(source.dx.round(), source.dy.round(), button);
        engine.pointer(point.dx.round(), point.dy.round(), button + 1);
        engine.pointer(point.dx.round(), point.dy.round(), button + 2);
        return true;
      },
      keepSelection: true,
      signalRejected: true,
    );
  }
}

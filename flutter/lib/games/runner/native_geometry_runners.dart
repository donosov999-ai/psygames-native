part of 'native_route_board_runner.dart';

/// The two board taps stage a drag. The road crossing moves the source vertex.
class UntangleRouteRunner extends NativeRouteBoardRunner {
  UntangleRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.untangle, task, engine) {
    restart();
  }

  List<Offset> vertices = [];
  Offset? selected, destination;

  @override
  int get score => status > 0 ? 1 : 0;
  @override
  int get goal => 1;
  @override
  int get possible => goal;

  static List<Offset> drawnVertices(PuzzleFrame frame) => [
    for (final op in frame.ops.whereType<OpCircle>())
      if (op.r == 6 && op.outline == 4)
        Offset(op.cx.toDouble(), op.cy.toDouble()),
  ];

  @override
  void boardChanged() => vertices = drawnVertices(frame);

  @override
  void resetSelection() {
    selected = null;
    destination = null;
  }

  void clearDrag() {
    if (!canEdit) return;
    resetSelection();
    refreshGateChoices();
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit || !viewport.contains(point)) return;
    if (selected == null) {
      var distance = 12.0;
      for (final vertex in vertices) {
        final candidate = (point - vertex).distance;
        if (candidate <= distance) {
          distance = candidate;
          selected = vertex;
        }
      }
    } else {
      destination = point;
    }
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    BoardPathRunner.blank,
    destination == null ? BoardPathRunner.blank : '↝',
    BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final start = selected!, end = destination!;
    return applyGesture(() {
      engine.pointer(start.dx.round(), start.dy.round(), 0);
      engine.pointer(end.dx.round(), end.dy.round(), 1);
      engine.pointer(end.dx.round(), end.dy.round(), 2);
      return true;
    }, signalRejected: true);
  }
}

/// Four gates roll the cube on the original board; colour transfer and
/// completion are evaluated only by the original puzzle.
class CubeRouteRunner extends NativeRouteBoardRunner {
  CubeRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.cube, task, engine) {
    restart();
  }

  @override
  int get score => status > 0 ? 1 : 0;
  @override
  int get goal => 1;
  @override
  int get possible => goal;
  @override
  void boardChanged() {}
  @override
  void resetSelection() {}
  @override
  void selectBoardPoint(Offset point) {}

  @override
  List<String> get gates => [
    for (final direction in GridRoadDirection.values) direction.glyph,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    const cursors = [2, 0, 1, 3];
    return applyGesture(() {
      engine.cursor(cursors[lane]);
      return true;
    }, signalRejected: true);
  }
}

/// Only emitted board drawings supply the guess count. Hidden balls and ray
/// outcomes never come from the runner: the original board owns both.
class BlackBoxRouteRunner extends NativeRouteBoardRunner {
  BlackBoxRouteRunner(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.blackBox, task, engine) {
    final params = RegExp(r'^w(\d+)h(\d+)m(\d+)M(\d+)$')
        .firstMatch(task.params)!;
    columns = int.parse(params[1]!);
    rows = int.parse(params[2]!);
    minBalls = int.parse(params[3]!);
    maxBalls = int.parse(params[4]!);
    restart();
  }

  late final int columns, rows, minBalls, maxBalls;
  (int, int)? selected;
  int guesses = 0;

  int get tile => size.w ~/ (columns + 3);
  bool get ready => guesses >= minBalls && guesses <= maxBalls;
  bool get selectedArena =>
      selected != null && _isArena(selected!.$1, selected!.$2);
  bool _isArena(int x, int y) => x >= 1 && x <= columns && y >= 1 && y <= rows;

  Offset center(int x, int y) =>
      Offset((x + 1) * tile.toDouble(), (y + 1) * tile.toDouble());
  (int, int) _coordinates(Offset point) =>
      ((point.dx + tile / 2) ~/ tile - 1, (point.dy + tile / 2) ~/ tile - 1);

  @override
  int get score => status > 0 ? minBalls : 0;
  @override
  int get goal => minBalls;
  @override
  int get possible => maxBalls;

  @override
  void boardChanged() {
    final marked = <(int, int)>{};
    for (final op in frame.ops.whereType<OpCircle>()) {
      final (x, y) = _coordinates(Offset(op.cx.toDouble(), op.cy.toDouble()));
      if (op.fill == 8 && _isArena(x, y)) marked.add((x, y));
    }
    guesses = marked.length;
  }

  @override
  void resetSelection() => selected = null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit || !viewport.contains(point)) return;
    final (x, y) = _coordinates(point);
    final port =
        (x == 0 || x == columns + 1) && y >= 1 && y <= rows ||
        (y == 0 || y == rows + 1) && x >= 1 && x <= columns;
    if (!_isArena(x, y) && !port) return;
    selected = (x, y);
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    selectedArena ? '●' : BoardPathRunner.blank,
    selected != null && !selectedArena ? '↯' : BoardPathRunner.blank,
    ready ? '✓' : BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final (x, y) = lane == 2 ? (0, 0) : selected!;
    final point = center(x, y);
    return applyGesture(() {
      engine.tap(point.dx.round(), point.dy.round());
      return true;
    }, signalRejected: lane != 1);
  }
}

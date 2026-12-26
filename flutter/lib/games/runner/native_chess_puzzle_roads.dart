part of 'native_route_board_runner.dart';

/// Original Peg Solitaire, with four gates for the legal two-cell jumps
/// from the selected peg. Dead ends stay on the board for native undo.
class PegJumpRoad extends GridPortsRouteRunner {
  PegJumpRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.pegs, task, engine) {
    restart();
  }

  Set<int> pegs = {}, holes = {};
  int initialPegs = 1;
  Set<int> get playable => {...pegs, ...holes};
  bool get deadEnd =>
      status == 0 &&
      pegs.every(
        (cell) => GridRoadDirection.values.every(
          (direction) => destination(cell, direction) == null,
        ),
      );

  @override
  bool get hasTool => false;
  @override
  int get possible => initialPegs - 1;
  @override
  int get goal => possible;
  @override
  int get score => initialPegs - pegs.length;
  @override
  double get progress => possible > 0 ? score / possible : 0;

  @override
  void resetBoard() {
    super.resetBoard();
    initialPegs = pegs.length;
  }

  @override
  void boardChanged() {
    tile = (size.w / (columns + 1)).round();
    border = tile ~/ 2;
    pegs = {};
    holes = {};
    for (final shape in frame.ops.whereType<OpCircle>()) {
      final x = (shape.cx - border) ~/ tile;
      final y = (shape.cy - border) ~/ tile;
      if (x < 0 || x >= columns || y < 0 || y >= rows) continue;
      if (shape.cx != border + x * tile + tile ~/ 2 ||
          shape.cy != border + y * tile + tile ~/ 2) {
        continue;
      }
      final cell = y * columns + x;
      if (shape.r == tile ~/ 3 && (shape.fill == 3 || shape.fill == 4)) {
        pegs.add(cell);
      } else if (shape.r == tile ~/ 4 && (shape.fill == 1 || shape.fill == 2)) {
        holes.add(cell);
      }
    }
  }

  int? destination(int cell, GridRoadDirection direction) {
    if (neighbour(cell, direction) case final middle?
        when pegs.contains(middle)) {
      if (neighbour(middle, direction) case final end? when holes.contains(end)) {
        return end;
      }
    }
    return null;
  }

  @override
  bool isSelectable(int cell) => pegs.contains(cell);
  @override
  bool available(GridRoadDirection? direction) =>
      direction != null &&
      pegs.contains(selection) &&
      destination(selection!, direction) != null;

  @override
  bool nativeMove(GridRoadDirection? direction) {
    final start = selectedPoint;
    final target = cellRect(destination(selection!, direction!)!).center;
    engine.pointer(start.dx.round(), start.dy.round(), 0);
    engine.pointer(target.dx.round(), target.dy.round(), 1);
    engine.pointer(target.dx.round(), target.dy.round(), 2);
    return true;
  }

  @override
  RoadStatus? submitGate(int lane) => !canAim(lane)
      ? null
      : applyGesture(() => nativeMove(slots[lane]), signalRejected: true);
}

/// The two waypoints stage an actual native arrow link. The side gates
/// remove either one link node or its unnumbered chain via original drags.
class SignpostLinkRoad extends NativeRouteBoardRunner {
  SignpostLinkRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.signpost, task, engine) {
    final dims = RegExp(r'^(\d+)x(\d+)').firstMatch(task.params)!;
    columns = int.parse(dims[1]!);
    rows = int.parse(dims[2]!);
    restart();
  }

  late final int columns, rows;
  late int tile, border;
  int? from, to;

  @override
  int get possible => 1;
  @override
  int get goal => 1;
  @override
  int get score => status > 0 ? 1 : 0;

  Rect cellRect(int id) => Rect.fromLTWH(
    (border + (id % columns) * tile).toDouble(),
    (border + (id ~/ columns) * tile).toDouble(),
    tile.toDouble(),
    tile.toDouble(),
  );

  @override
  void boardChanged() {
    tile = (size.w / (columns + 1)).round();
    border = tile ~/ 2;
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final x = ((point.dx - border) / tile).floor();
    final y = ((point.dy - border) / tile).floor();
    if (x < 0 || x >= columns || y < 0 || y >= rows) return;
    final id = y * columns + x;
    if (from == null) {
      from = id;
    } else if (from == id) {
      resetSelection();
    } else {
      to = id;
    }
    refreshGateChoices();
  }

  void clearStaged() {
    if (!canEdit) return;
    resetSelection();
    refreshGateChoices();
  }

  @override
  void resetSelection() {
    from = to = null;
  }

  @override
  List<String> get gates => [
    if (from != null) '×' else BoardPathRunner.blank,
    if (to != null) '↝' else BoardPathRunner.blank,
    if (from != null) '××' else BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final origin = cellRect(from!).center;
    final destination = lane == 1 ? cellRect(to!).center : Offset.zero;
    final button = lane == 2 ? 3 : 0;
    return applyGesture(() {
      engine.pointer(origin.dx.round(), origin.dy.round(), button);
      engine.pointer(
        destination.dx.round(),
        destination.dy.round(),
        button + 1,
      );
      engine.pointer(
        destination.dx.round(),
        destination.dy.round(),
        button + 2,
      );
      return true;
    }, signalRejected: true);
  }
}

/// Eight directions in two banks. A gate starts one native slide, which
/// can collect several gems. A mine stops movement until native undo.
class InertiaSlideRoad extends NativeRouteBoardRunner {
  InertiaSlideRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.inertia, task, engine) {
    restart();
  }

  static const cardinal = [6, 0, 4, 2];
  static const diagonal = [7, 1, 5, 3];
  static const symbols = ['↑', '↗', '→', '↘', '↓', '↙', '←', '↖'];
  int initialGems = 0, gems = 0;
  bool angled = false, dead = false;
  List<int> get directions => angled ? diagonal : cardinal;

  @override
  int get possible => initialGems;
  @override
  int get goal => possible;
  @override
  int get score => initialGems - gems;
  @override
  double get progress => possible > 0 ? score / possible : 0;

  @override
  void resetBoard() {
    angled = false;
    super.resetBoard();
    initialGems = gems;
  }

  @override
  void boardChanged() {
    final text = engine.statusText;
    dead = RegExp(r'(?:^|\s)DEAD!(?:\s|$)').hasMatch(text);
    if (status > 0) {
      gems = 0;
    } else if (RegExp(r'Gems:\s*(\d+)').firstMatch(text) case final found?) {
      gems = int.parse(found[1]!);
    }
  }

  void changeBank() {
    if (!canEdit || dead) return;
    angled = !angled;
    refreshGateChoices();
  }

  @override
  void resetSelection() {}
  @override
  void selectBoardPoint(Offset point) {}

  @override
  List<String> get gates => [
    for (final d in directions) dead ? BoardPathRunner.blank : symbols[d],
  ];

  @override
  RoadStatus? afterMove(bool won) {
    if (dead && !won) {
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    return super.afterMove(won);
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final dir = directions[lane];
    return applyGesture(() {
      switch (dir) {
        case 0:
          engine.cursor(0);
        case 2:
          engine.cursor(3);
        case 4:
          engine.cursor(1);
        case 6:
          engine.cursor(2);
        case 1:
          engine.diagonal('9');
        case 3:
          engine.diagonal('3');
        case 5:
          engine.diagonal('1');
        case 7:
          engine.diagonal('7');
      }
      return true;
    }, signalRejected: true);
  }
}

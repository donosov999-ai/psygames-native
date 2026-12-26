part of 'native_route_board_runner.dart';

/// Build a set of cells and assign their common target with one real native
/// drag/key command. Numbers above five remain available on the second page.
class FillingAreaRoad extends SudokuCellRoad {
  FillingAreaRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.filling, task, engine) {
    restart();
  }

  static const digitsPerPage = 5;
  final selected = <int>{};
  int page = 0;
  int get maxDigit => columns > rows ? columns : rows;
  int get pageCount => (maxDigit + digitsPerPage - 1) ~/ digitsPerPage;

  @override
  void resetBoard() {
    page = 0;
    super.resetBoard();
  }

  @override
  void boardChanged() {
    final values = <int, int>{};
    for (final text in frame.ops.whereType<OpText>()) {
      if (text.size != tile ~/ 2) continue;
      final value = int.tryParse(text.text);
      final index = cellAt(Offset(text.x.toDouble(), text.y.toDouble()));
      if (value != null && index != null) values[index] = value;
    }
    if (moves == 0) {
      editable = {
        for (var i = 0; i < area; i++)
          if (!values.containsKey(i)) i,
      };
    }
    marks = values;
  }

  @override
  void resetSelection() {
    super.resetSelection();
    selected.clear();
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final cell = cellAt(point);
    if (cell == null || !editable.contains(cell)) return;
    if (!selected.add(cell)) selected.remove(cell);
    refreshGateChoices();
  }

  void clearArea() {
    if (!canEdit) return;
    resetSelection();
    refreshGateChoices();
  }

  void nextPage() {
    if (!canEdit) return;
    page = (page + 1) % pageCount;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (var i = 1; i <= digitsPerPage; i++)
      if (selected.isNotEmpty && page * digitsPerPage + i <= maxDigit)
        '${page * digitsPerPage + i}'
      else
        BoardPathRunner.blank,
    if (selected.any(marks.containsKey))
      SudokuCellRoad.erase
    else
      BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cells = selected.toList();
    final number = lane == digitsPerPage ? 0 : page * digitsPerPage + lane + 1;
    Offset center(int i) => cellRect(i).center;
    void send(Offset p, int event) =>
        engine.pointer(p.dx.round(), p.dy.round(), event);
    return applyGesture(() {
      send(center(cells.first), 0);
      for (final cell in cells.skip(1)) {
        send(center(cell), 1);
      }
      send(center(cells.last), 2);
      engine.key('$number'.codeUnitAt(0));
      return true;
    }, signalRejected: true);
  }
}

class TentsAreaRoad extends SudokuCellRoad {
  TentsAreaRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.tents, task, engine) {
    restart();
  }

  int? end;
  bool strip = false;
  int trees = 0;
  @override
  int get tile => size.w ~/ (columns + 2);
  @override
  int get possible => trees;
  @override
  int get score => marks.values.where((v) => v == 1).length;
  @override
  double get progress => trees == 0 ? 0 : (score / trees).clamp(0.0, 1.0);

  @override
  void boardChanged() {
    final woods = <int>{};
    final pitches = <int>{};
    for (final stamp in puzzleSpriteStamps(frame, kind.mode).values) {
      final c = cellAt(stamp.box.center);
      if (c == null) continue;
      if (stamp.piece.name == 'tree') woods.add(c);
      if (stamp.piece.name == 'tent') pitches.add(c);
    }
    if (moves == 0) {
      trees = woods.length;
      editable = {
        for (var i = 0; i < area; i++)
          if (!woods.contains(i)) i,
      };
    }
    marks = {
      for (final r in frame.ops.whereType<OpRect>())
        if (r.colour == 2 && r.w == tile - 1 && r.h == tile - 1)
          if (cellAt(Offset(r.x + r.w / 2, r.y + r.h / 2)) case final c?
              when editable.contains(c))
            c: 2,
      for (final c in pitches) c: 1,
    };
  }

  @override
  void resetBoard() {
    strip = false;
    super.resetBoard();
  }

  @override
  void resetSelection() {
    super.resetSelection();
    end = null;
  }

  void changeTool() {
    if (!canEdit) return;
    strip = !strip;
    resetSelection();
    refreshGateChoices();
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!strip || selection == null) return super.selectBoardPoint(point);
    if (!canEdit) return;
    final cell = cellAt(point);
    if (cell == null) return;
    final first = selection!;
    if (cell == first) {
      resetSelection();
    } else if (cell % columns == first % columns ||
        cell ~/ columns == first ~/ columns) {
      end = cell;
    } else {
      resetSelection();
      if (editable.contains(cell)) selection = cell;
    }
    refreshGateChoices();
  }

  @override
  List<String> get gates {
    if (strip) {
      return [
        BoardPathRunner.blank,
        end != null ? '▧' : BoardPathRunner.blank,
        BoardPathRunner.blank,
      ];
    }
    final picked = selection;
    final marked = marks.containsKey(picked);
    return [
      picked != null && !marked ? '⛺' : BoardPathRunner.blank,
      picked != null && !marked ? '▧' : BoardPathRunner.blank,
      picked != null && marked ? SudokuCellRoad.erase : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final from = selection!;
    final to = end;
    return applyGesture(() {
      if (strip && to != null) {
        final a = cellRect(from).center, b = cellRect(to).center;
        engine.pointer(a.dx.round(), a.dy.round(), 3);
        engine.pointer(b.dx.round(), b.dy.round(), 4);
        engine.pointer(b.dx.round(), b.dy.round(), 5);
      } else {
        pointerAt(from, right: lane == 1);
      }
      return true;
    }, signalRejected: true);
  }
}

class RectangleAreaRoad extends SudokuCellRoad {
  RectangleAreaRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.rectangles, task, engine) {
    restart();
  }

  int? opposite;
  @override
  int get tile => ((size.w - 1) / (columns + 1.5)).round();
  @override
  Offset get origin =>
      Offset((size.w - 1 - columns * tile) / 2, (size.h - 1 - rows * tile) / 2);
  @override
  int get possible => 1;
  @override
  int get score => status > 0 ? 1 : 0;

  @override
  void boardChanged() => editable = {for (var i = 0; i < area; i++) i};

  @override
  void resetSelection() {
    super.resetSelection();
    opposite = null;
  }

  void clearArea() {
    if (!canEdit) return;
    resetSelection();
    refreshGateChoices();
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit || cellAt(point) == null) return;
    if (selection == null) {
      selection = cellAt(point);
    } else {
      opposite = cellAt(point);
    }
    refreshGateChoices();
  }

  Rect? get staged {
    final first = selection, last = opposite;
    if (first == null || last == null) return null;
    return cellRect(first).expandToInclude(cellRect(last));
  }

  @override
  List<String> get gates => [
    BoardPathRunner.blank,
    staged == null ? BoardPathRunner.blank : '▭',
    if (staged case final area? when area.width > tile || area.height > tile)
      SudokuCellRoad.erase
    else
      BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final shape = staged!;
    final a = shape.topLeft, b = shape.bottomRight;
    final base = lane == 2 ? 3 : 0;
    return applyGesture(() {
      // Grid vertices, rather than cell centres, also encode a one-cell
      // rectangle as an actual drag. Native endpoint snapping is preserved.
      engine.pointer(a.dx.round(), a.dy.round(), base);
      engine.pointer(b.dx.round(), b.dy.round(), base + 1);
      engine.pointer(b.dx.round(), b.dy.round(), base + 2);
      return true;
    }, signalRejected: true);
  }
}

class PalisadeAreaRoad extends GridPortsRouteRunner {
  PalisadeAreaRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.palisade, task, engine) {
    restart();
  }

  @override
  void boardChanged() {
    // Native size includes two half-tile margins and the fence thickness.
    tile = (size.w / (columns + 1 + 3 / 32)).round();
    border = tile ~/ 2;
  }

  @override
  bool nativeMove(GridRoadDirection? direction) {
    if (direction == null) return false;
    final p = edgeTap(direction);
    engine.tap(p.dx.round(), p.dy.round(), right: secondary);
    return true;
  }
}

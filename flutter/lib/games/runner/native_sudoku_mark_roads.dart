part of 'native_route_board_runner.dart';

abstract class ThreeMarkRoad extends SudokuCellRoad {
  ThreeMarkRoad(super.kind, super.task, super.engine);

  static const shade = '■', white = '○';

  @override
  List<String> get gates {
    final from = selection;
    final current = marks[from] ?? 0;
    return [
      for (final (state, label) in [shade, white, SudokuCellRoad.erase].indexed)
        from != null && (state + 1) % 3 != current
            ? label
            : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    final to = (lane + 1) % 3;
    final forward = ((marks[cell] ?? 0) + 1) % 3 == to;
    return applyGesture(() {
      pointerAt(cell, right: forward != leftGoesForward);
      return true;
    });
  }

  bool get leftGoesForward;
}

class MosaicMarkRoad extends ThreeMarkRoad {
  MosaicMarkRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.mosaic, task, engine) {
    restart();
  }

  @override
  bool get leftGoesForward => true;

  @override
  void boardChanged() {
    // Mosaic numbers count shaded cells including the numbered cell itself.
    editable = {for (var i = 0; i < area; i++) i};
    marks = {};
    for (final r in frame.ops.whereType<OpRect>()) {
      if (r.w != tile - 1 || r.h != tile - 1) continue;
      final c = cellAt(Offset(r.x + tile / 2, r.y + tile / 2));
      if (c == null) continue;
      if (r.colour == 3) marks[c] = 1;
      if (r.colour == 4) marks[c] = 2;
    }
  }
}

class RangeMarkRoad extends ThreeMarkRoad {
  RangeMarkRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.range, task, engine) {
    restart();
  }

  @override
  bool get leftGoesForward => true;

  @override
  void boardChanged() {
    if (moves == 0) {
      final clues = {
        for (final t in frame.ops.whereType<OpText>())
          if (int.tryParse(t.text) != null)
            ?cellAt(Offset(t.x.toDouble(), t.y.toDouble())),
      };
      editable = {
        for (var i = 0; i < area; i++)
          if (!clues.contains(i)) i,
      };
    }
    final dot = (tile + 9) ~/ 10;
    marks = {};
    for (final r in frame.ops.whereType<OpRect>()) {
      if (r.w != r.h || (r.w != dot && r.w != tile - 1)) continue;
      final c = cellAt(Offset(r.x + r.w / 2, r.y + r.h / 2));
      if (c == null || !editable.contains(c)) continue;
      if (r.colour != 1 && r.colour != 2) continue;
      if (r.w == dot) {
        marks[c] = 2;
      } else if (Offset(r.x.toDouble(), r.y.toDouble()) ==
          cellRect(c).topLeft + const Offset(1, 1)) {
        marks[c] = 1;
      }
    }
  }
}

class NonogramMarkRoad extends SudokuCellRoad {
  NonogramMarkRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.nonogram, task, engine) {
    restart();
  }

  bool strip = false;
  int? end;

  @override
  int get tile => (size.w / (columns + columns ~/ 5 + 4)).round();

  @override
  Offset get origin => Offset(
    (3 * tile ~/ 4 + tile ~/ 2 + tile * (columns ~/ 5 + 2)).toDouble(),
    (3 * tile ~/ 4 + tile ~/ 2 + tile * (rows ~/ 5 + 2)).toDouble(),
  );

  @override
  void boardChanged() {
    marks = {};
    for (final r in frame.ops.whereType<OpRect>()) {
      if (r.w < tile - 3 || r.w >= tile || r.h < tile - 3 || r.h >= tile) {
        continue;
      }
      final c = cellAt(Offset(r.x + r.w / 2, r.y + r.h / 2));
      if (c == null) continue;
      if (r.colour == 1) marks[c] = 2;
      if (r.colour == 2) marks[c] = 1;
    }
    // A non-unknown square in the original deal is an immutable clue.
    if (moves == 0) {
      editable = {
        for (var i = 0; i < area; i++)
          if (!marks.containsKey(i)) i,
      };
    }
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
    final from = selection;
    if (!strip || from == null) return super.selectBoardPoint(point);
    if (!canEdit) return;
    final to = cellAt(point);
    if (to == null) return;
    if (to % columns == from % columns || to ~/ columns == from ~/ columns) {
      end = to;
      refreshGateChoices();
    } else if (editable.contains(to)) {
      end = null;
      super.selectBoardPoint(point);
    }
  }

  Iterable<int> get staged sync* {
    if (selection case final from?) {
      final to = end ?? from;
      final lo = from < to ? from : to, hi = from > to ? from : to;
      final step = from ~/ columns == to ~/ columns ? 1 : columns;
      for (var c = lo; c <= hi; c += step) {
        if (editable.contains(c)) yield c;
      }
    }
  }

  @override
  List<String> get gates => [
    for (final (i, label) in [
      ThreeMarkRoad.shade,
      ThreeMarkRoad.white,
      SudokuCellRoad.erase,
    ].indexed)
      (!strip || end != null) &&
              staged.any((c) => (marks[c] ?? 0) != (i + 1) % 3)
          ? label
          : BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final from = cellRect(selection!).center;
    final to = end == null ? from : cellRect(end!).center;
    final button = lane * 3; // Left / right / middle are native ink tools.
    return applyGesture(() {
      engine.pointer(from.dx.round(), from.dy.round(), button);
      if (to != from) engine.pointer(to.dx.round(), to.dy.round(), button + 1);
      engine.pointer(to.dx.round(), to.dy.round(), button + 2);
      return true;
    });
  }
}

class LightUpMarkRoad extends SudokuCellRoad {
  LightUpMarkRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.lightUp, task, engine) {
    restart();
  }

  int illuminated = 0;

  @override
  int get score => status > 0 ? possible : illuminated;

  @override
  void boardChanged() {
    final cells = {for (final (c, r) in backgrounds(tile)) c: r.colour};
    if (moves == 0) {
      editable = {
        for (final e in cells.entries)
          if (e.value != 2) e.key,
      };
    }
    illuminated = cells.values.where((colour) => colour == 4).length;
    marks = {};
    for (final c in frame.ops.whereType<OpCircle>()) {
      final cell = cellAt(Offset(c.cx.toDouble(), c.cy.toDouble()));
      if (cell != null && c.r == 3 * (tile - 1) ~/ 8) marks[cell] = 1;
    }
    for (final r in frame.ops.whereType<OpRect>()) {
      if (r.w != tile ~/ 4 || r.h != r.w || r.colour != 2) continue;
      final cell = cellAt(Offset(r.x + r.w / 2, r.y + r.h / 2));
      if (cell != null && editable.contains(cell)) marks[cell] = 2;
    }
  }

  @override
  List<String> get gates {
    final cell = selection;
    final occupied = marks.containsKey(cell);
    return [
      cell != null && !occupied ? '☀' : BoardPathRunner.blank,
      cell != null && !occupied ? '·' : BoardPathRunner.blank,
      cell != null && occupied ? SudokuCellRoad.erase : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    return applyGesture(() {
      pointerAt(cell, right: lane == 1 || (lane == 2 && marks[cell] == 2));
      return true;
    });
  }
}

class MagnetPairRoad extends SudokuCellRoad {
  MagnetPairRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.magnets, task, engine) {
    restart();
  }

  late Map<int, int> partner;

  @override
  int get tile => (size.w / (columns + 2.25)).round();

  @override
  Offset get origin {
    final border = (tile + tile ~/ 8).toDouble();
    return Offset(border, border);
  }

  @override
  void boardChanged() {
    if (moves == 0) {
      // The public puzzle description contains the fixed domino geometry.
      final desc = RegExp(
        r'^DESC\s*:\d+:(.*)$',
        multiLine: true,
      ).firstMatch(snapshot)![1]!;
      final placements = desc.split(',').last;
      if (placements.length != area) throw StateError('Invalid domino grid');
      partner = {};
      for (var c = 0; c < area; c++) {
        final step = switch (placements[c]) {
          'L' => 1,
          'R' => -1,
          'T' => columns,
          'B' => -columns,
          _ => 0,
        };
        if (step != 0) partner[c] = c + step;
      }
      editable = partner.keys.toSet();
    }
    marks = {};
    final bars = 2 * (tile ~/ 4) + 1;
    final width = 2 * (tile ~/ 16) + 1;
    for (final r in frame.ops.whereType<OpRect>()) {
      final c = cellAt(Offset(r.x + (r.w - 1) / 2, r.y + (r.h - 1) / 2));
      if (c == null || !editable.contains(c)) continue;
      if (r.w == bars && r.h == width) marks.putIfAbsent(c, () => 2);
      if (r.w == width && r.h == bars) marks[c] = 1;
      if (r.colour == 7 && (r.w >= tile ~/ 2 || r.h >= tile ~/ 2)) marks[c] = 3;
    }
    for (final t in frame.ops.whereType<OpText>()) {
      if (t.text != '?') continue;
      final c = cellAt(Offset(t.x.toDouble(), t.y.toDouble()));
      if (c != null && editable.contains(c)) marks[c] = 4;
    }
  }

  @override
  int get possible => partner.length ~/ 2;

  @override
  int get score => status > 0
      ? possible
      : marks.values.where((value) => value != 4).length ~/ 2;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final c = cellAt(point);
    final other = partner[c];
    if (c == null || other == null) return;
    selection = c < other ? c : other;
    refreshGateChoices();
  }

  @override
  List<String> get gates {
    final at = selection;
    final now = marks[at] ?? 0;
    return [
      at != null && (now == 0 || now == 2 || now == 4)
          ? '+−'
          : BoardPathRunner.blank,
      at != null && (now == 0 || now == 1 || now == 4)
          ? '−+'
          : BoardPathRunner.blank,
      at != null && now == 0 ? '00' : BoardPathRunner.blank,
      at != null && now == 3 ? '?' : BoardPathRunner.blank,
      at != null && (now == 1 || now == 2 || now == 4)
          ? SudokuCellRoad.erase
          : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final a = selection!, b = partner[a]!;
    final now = marks[a] ?? 0;
    final to = switch (lane) {
      0 => now == 2 ? b : a,
      1 => now == 1 ? a : b,
      4 when now == 1 => b,
      _ => a,
    };
    return applyGesture(() {
      pointerAt(to, right: lane == 2 || lane == 3 || (lane == 4 && now == 4));
      return true;
    });
  }
}

part of 'native_route_board_runner.dart';

/// Taps on the real grid select an address; the physical crossing supplies
/// its command. The preview and selection never fill a cell by themselves.
abstract class SudokuCellRoad extends NativeRouteBoardRunner {
  SudokuCellRoad(super.kind, super.task, super.engine) {
    final params = RegExp(r'^(\d+)(?:x(\d+))?').firstMatch(task.params)!;
    columns = int.parse(params[1]!);
    rows = params[2] == null ? columns : int.parse(params[2]!);
  }

  late final int columns, rows;
  int? selection;
  Set<int> editable = {};
  Map<int, int> marks = {};
  static const erase = '⌫';

  int get tile => size.w ~/ (columns + 1);
  Offset get origin => Offset((tile ~/ 2).toDouble(), (tile ~/ 2).toDouble());
  int get area => columns * rows;
  Rect cellRect(int cell) => Rect.fromLTWH(
    origin.dx + (cell % columns) * tile,
    origin.dy + (cell ~/ columns) * tile,
    tile.toDouble(),
    tile.toDouble(),
  );
  int? cellAt(Offset point) {
    final p = point - origin;
    if (p.dx < 0 || p.dy < 0 || p.dx >= columns * tile || p.dy >= rows * tile) {
      return null;
    }
    return (p.dy ~/ tile) * columns + (p.dx ~/ tile);
  }

  Iterable<(int, OpRect)> backgrounds(int side) sync* {
    for (final rect in frame.ops.whereType<OpRect>()) {
      if (rect.w != side || rect.h != side) continue;
      final point = Offset(rect.x + tile / 2, rect.y + tile / 2);
      final cell = cellAt(point);
      if (cell == null) continue;
      final aligned = cellRect(cell).topLeft;
      if (aligned.dx == rect.x && aligned.dy == rect.y) yield (cell, rect);
    }
  }

  @override
  int get score =>
      status > 0 ? possible : marks.keys.where(editable.contains).length;
  @override
  int get goal => possible;
  @override
  int get possible => editable.isEmpty ? area : editable.length;

  @override
  void resetSelection() => selection = null;

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final cell = cellAt(point);
    if (!editable.contains(cell)) return;
    selection = cell;
    refreshGateChoices();
  }

  void pointerAt(int cell, {bool right = false}) {
    final center = cellRect(cell).center;
    engine.tap(center.dx.round(), center.dy.round(), right: right);
  }
}

class UnrulyCellRoad extends SudokuCellRoad {
  UnrulyCellRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.unruly, task, engine) {
    restart();
  }

  @override
  void boardChanged() {
    final cells = {
      for (final (cell, r) in backgrounds(tile - 1)) cell: r.colour,
    };
    // Initial non-empty cells are clues. The source draws zero and one as
    // palette runs (normal/highlight/lowlight); blank has its own colour.
    if (moves == 0) {
      editable = {
        for (final e in cells.entries)
          if (e.value == 2) e.key,
      };
    }
    marks = {
      for (final e in cells.entries)
        if (e.value >= 3 && e.value <= 8) e.key: e.value < 6 ? 0 : 1,
    };
  }

  @override
  List<String> get gates {
    final value = marks[selection];
    return [
      selection != null && value != 0 ? '0' : BoardPathRunner.blank,
      selection != null && value != 1 ? '1' : BoardPathRunner.blank,
      selection != null && value != null
          ? SudokuCellRoad.erase
          : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    final value = marks[cell];
    // Native primary cycles blank → one → zero → blank. Secondary reverses
    // that cycle, so every displayed action is exactly one real input.
    final right = switch (lane) {
      0 => value == null,
      1 => value == 0,
      _ => value == 1,
    };
    return applyGesture(() {
      pointerAt(cell, right: right);
      return true;
    });
  }
}

class SinglesCellRoad extends SudokuCellRoad {
  SinglesCellRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.singles, task, engine) {
    restart();
  }

  @override
  void boardChanged() {
    editable = {for (var i = 0; i < area; i++) i};
    marks = {
      for (final (cell, r) in backgrounds(tile))
        if (r.colour == 3 || r.colour == 8) cell: 1,
    };
    for (final circle in frame.ops.whereType<OpCircle>()) {
      final point = Offset(circle.cx.toDouble(), circle.cy.toDouble());
      final cell = cellAt(point);
      if (cell != null && cellRect(cell).center == point) marks[cell] = 2;
    }
  }

  @override
  int get score => status > 0 ? 1 : 0;
  @override
  int get possible => 1;

  @override
  List<String> get gates {
    final picked = selection;
    final filled = marks.containsKey(picked);
    return [
      picked != null && !filled ? '■' : BoardPathRunner.blank,
      picked != null && !filled ? '○' : BoardPathRunner.blank,
      picked != null && filled ? SudokuCellRoad.erase : BoardPathRunner.blank,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    return applyGesture(() {
      // Either click toggles an existing mark off; no double native move.
      pointerAt(cell, right: lane == 1);
      return true;
    });
  }
}

abstract class KeyedSudokuCellRoad extends SudokuCellRoad {
  KeyedSudokuCellRoad(super.kind, super.task, super.engine);

  bool pencil = false;
  List<String> get values;

  @override
  void resetBoard() {
    pencil = false;
    super.resetBoard();
  }

  void changeTool() {
    if (!canEdit) return;
    pencil = !pencil;
    refreshGateChoices();
  }

  @override
  List<String> get gates {
    final picked = selection;
    final blocked = picked == null || (pencil && marks.containsKey(picked));
    return [
      for (final value in [...values, SudokuCellRoad.erase])
        blocked ? BoardPathRunner.blank : value,
    ];
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = selection!;
    final input = lane == values.length ? '0' : '${lane + 1}';
    return applyGesture(() {
      pointerAt(cell, right: pencil);
      engine.key(input.codeUnitAt(0));
      return true;
    }, signalRejected: true);
  }
}

class KeenCellRoad extends KeyedSudokuCellRoad {
  KeenCellRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.keen, task, engine) {
    restart();
  }

  @override
  List<String> get values => [for (var n = 1; n <= columns; n++) '$n'];

  @override
  void boardChanged() {
    editable = {for (var i = 0; i < area; i++) i};
    marks = {};
    for (final op in frame.ops.whereType<OpText>()) {
      if (op.size != tile ~/ 2) continue;
      final value = int.tryParse(op.text);
      final cell = cellAt(Offset(op.x.toDouble(), op.y.toDouble()));
      if (value != null && cell != null) marks[cell] = value;
    }
  }
}

class UndeadCellRoad extends KeyedSudokuCellRoad {
  UndeadCellRoad(FixedPuzzleTask task, TathamEngine engine)
    : super(NativeRouteBoardKind.undead, task, engine) {
    restart();
  }

  @override
  int get tile => (size.w / (columns + 2.5)).round();
  @override
  Offset get origin =>
      Offset((tile ~/ 4 + tile).toDouble(), (tile ~/ 4 + 2 * tile).toDouble());
  @override
  List<String> get values => ['👻', '🧛', '🧟'];

  @override
  void boardChanged() {
    if (moves == 0) {
      // This part of DESC describes only the visible given cells and the
      // mirrors. The generated solution (AUXINFO) is never consulted.
      final desc = RegExp(
        r'^DESC\s*:\d+:(.*)$',
        multiLine: true,
      ).firstMatch(snapshot)![1]!;
      final layout = desc.split(',')[3];
      var index = 0;
      editable = {};
      for (final symbol in layout.codeUnits) {
        if (symbol >= 97 && symbol <= 122) {
          for (var n = 0; n < symbol - 96; n++) {
            editable.add(index++);
          }
        } else {
          index++;
        }
      }
      if (index != area) {
        throw StateError('Unexpected Undead field: ${task.id}');
      }
    }
    marks = {};
    for (final stamp in puzzleSpriteStamps(frame, kind.mode).values) {
      final point = stamp.box.center;
      final cell = cellAt(point);
      if (cell == null || (cellRect(cell).center - point).distance > tile / 8) {
        continue; // Counter/header glyphs and pencil marks aren't assignments.
      }
      final mark = switch (stamp.piece.name) {
        'ghost' => 1,
        'vampire' => 2,
        'zombie' => 3,
        _ => null,
      };
      if (mark != null) marks[cell] = mark;
    }
  }
}

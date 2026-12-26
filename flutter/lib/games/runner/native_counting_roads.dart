part of 'native_route_board_runner.dart';

enum MinesRoadTool { open, flag, neighbours }

/// The road only sees what the board draws. The native engine creates the
/// first-click-safe layout, floods open zeroes and handles chords and loss.
class MinesRoad extends SudokuCellRoad {
  MinesRoad(FixedPuzzleTask task, TathamEngine engine)
    : mineCount = int.parse(RegExp(r'n(\d+)').firstMatch(task.params)![1]!),
      super(NativeRouteBoardKind.mines, task, engine) {
    restart();
  }

  final int mineCount;
  MinesRoadTool tool = MinesRoadTool.open;
  int? rowStart;
  Map<int, int> revealed = {};
  Set<int> flagged = {};

  @override
  int get tile => (size.w / (columns + 3)).round();
  @override
  Offset get origin =>
      Offset((size.w - columns * tile) / 2, (size.h - rows * tile) / 2);
  @override
  int get possible => area - mineCount;
  @override
  int get score => status > 0 ? possible : revealed.length.clamp(0, possible);

  @override
  void resetBoard() {
    tool = MinesRoadTool.open;
    super.resetBoard();
  }

  @override
  void resetSelection() {
    super.resetSelection();
    rowStart = null;
  }

  void setTool(MinesRoadTool action) {
    if (!canEdit) return;
    tool = action;
    refreshGateChoices();
  }

  @override
  void boardChanged() {
    final opened = <int, int>{};
    final flags = <int>{};
    for (final p in frame.ops.whereType<OpPoly>()) {
      // Full square in the native open palette; bevels and icon polygons
      // on covered squares do not have this paint and extent.
      if (p.fill != 1 && p.fill != 15 && p.fill != 22) {
        continue; // open or terminal highlights
      }
      if (p.points.length != 8) continue;
      final xs = [for (var i = 0; i < p.points.length; i += 2) p.points[i]]
        ..sort();
      final ys = [for (var i = 1; i < p.points.length; i += 2) p.points[i]]
        ..sort();
      // Rasterisation insets the bottom and right corners by one pixel.
      final w = xs.last - xs.first, h = ys.last - ys.first;
      if (w < tile - 1 || w > tile || h < tile - 1 || h > tile) continue;
      final cell = cellAt(
        Offset((xs.last + xs.first) / 2, (ys.last + ys.first) / 2),
      );
      if (cell != null) opened[cell] = 0;
    }
    for (final p in frame.ops.whereType<OpText>()) {
      final n = int.tryParse(p.text);
      if (n == null || n < 1 || n > 8 || p.colour != n + 1) continue;
      final cell = cellAt(Offset(p.x.toDouble(), p.y.toDouble()));
      if (cell != null) opened[cell] = n;
    }
    for (final p in frame.ops.whereType<OpPoly>()) {
      if (p.fill != 17 && p.fill != 24) continue; // flag or highlighted flag
      if (p.points.length != 6) continue;
      final c = cellAt(
        Offset(
          (p.points[0] + p.points[2] + p.points[4]) / 3,
          (p.points[1] + p.points[3] + p.points[5]) / 3,
        ),
      );
      if (c != null && !opened.containsKey(c)) flags.add(c);
    }
    revealed = opened;
    flagged = flags;
  }

  Iterable<int> neighbours(int cell) sync* {
    final r = cell ~/ columns, c = cell % columns;
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        final rr = r + dr, cc = c + dc;
        if (rr >= 0 && rr < rows && cc >= 0 && cc < columns) {
          yield rr * columns + cc;
        }
      }
    }
  }

  bool covered(int i) => !revealed.containsKey(i) && !flagged.contains(i);
  bool canSweep(int i) {
    final clue = revealed[i] ?? 0;
    return clue > 0 &&
        neighbours(i).where(flagged.contains).length == clue &&
        neighbours(i).any(covered);
  }

  @override
  void selectBoardPoint(Offset point) {
    if (!canEdit) return;
    final i = cellAt(point);
    if (i == null) return;
    rowStart = (i ~/ columns) * columns + (i % columns ~/ 3) * 3;
    selection = i;
    refreshGateChoices();
  }

  int? cellForLane(int lane) {
    final start = rowStart;
    return start != null && start % columns + lane < columns
        ? start + lane
        : null;
  }

  String nameOf(int i) =>
      '${String.fromCharCode(65 + i % columns)}${i ~/ columns + 1}';

  @override
  List<String> get gates => [
    for (var lane = 0; lane < 3; lane++)
      if (cellForLane(lane) case final i?
          when switch (tool) {
            MinesRoadTool.open => covered(i),
            MinesRoadTool.flag => !revealed.containsKey(i),
            MinesRoadTool.neighbours => canSweep(i),
          })
        nameOf(i)
      else
        BoardPathRunner.blank,
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = cellForLane(lane)!;
    return applyGesture(
      () {
        pointerAt(cell, right: tool == MinesRoadTool.flag);
        return true;
      },
      keepSelection: true,
      signalRejected: true,
    );
  }
}

class CodeAttempt {
  const CodeAttempt(this.colors, this.exact, this.misplaced);
  final List<int> colors;
  final int exact, misplaced;
}

enum CodeRoadTool { color, hold, send }

/// The draft stays public. Only the send gate replays its gestures into
/// Guess, which owns the undisclosed sequence, feedback and attempt limit.
class GuessCodeRoad extends NativeRouteBoardRunner {
  GuessCodeRoad(FixedPuzzleTask task, TathamEngine engine)
    : colorCount = int.parse(RegExp(r'c(\d+)').firstMatch(task.params)![1]!),
      places = int.parse(RegExp(r'p(\d+)').firstMatch(task.params)![1]!),
      attemptLimit = int.parse(RegExp(r'g(\d+)').firstMatch(task.params)![1]!),
      super(NativeRouteBoardKind.code, task, engine) {
    restart();
  }

  final int colorCount, places, attemptLimit;
  List<int> draft = [];
  Set<int> holds = {};
  List<CodeAttempt> attempts = [];
  int? carry;
  CodeRoadTool tool = CodeRoadTool.color;
  final _undoDraft = <(List<int>, Set<int>)>[];
  bool get readyToSend => draft.length == places && draft.every((c) => c > 0);
  bool get canUndoDraft => canEdit && _undoDraft.isNotEmpty;
  @override
  int get goal => places;
  @override
  int get possible => places;
  @override
  int get score =>
      attempts.fold(0, (best, row) => row.exact > best ? row.exact : best);

  // Positions from the native painted layout. No answer data is decoded.
  int get _tile => (size.h / (1 + (attemptLimit + 1) * 1.1)).floor();
  int get _gap => _tile ~/ 10;
  int get _pitch => _tile + _gap;
  int get _guessX => _tile ~/ 2 + _tile * 2;
  int get _guessY => (size.h - (_pitch * attemptLimit + _gap + _tile)) ~/ 2;
  int get _legendY => (size.h - (_pitch * colorCount - _gap)) ~/ 2;
  int get _hintX => _guessX + places * _pitch + _gap;

  @override
  void resetBoard() {
    carry = null;
    super.resetBoard();
  }

  @override
  void resetSelection() {
    tool = CodeRoadTool.color;
  }

  @override
  void selectBoardPoint(Offset point) {} // Only real gates mutate the draft.

  @override
  void boardChanged() {
    final publicUi = RegExp(
      r'^UI\s*:\d+:(.*)$',
      multiLine: true,
    ).firstMatch(snapshot)?[1];
    final parts = publicUi?.split(',') ?? const <String>[];
    draft = [
      for (var i = 0; i < places; i++)
        if (i < parts.length)
          int.tryParse(parts[i].replaceAll('_', '')) ?? 0
        else
          0,
    ];
    holds = {
      for (var i = 0; i < parts.length && i < places; i++)
        if (parts[i].endsWith('_')) i,
    };
    _undoDraft.clear();
    final exact = List.filled(moves, 0), near = List.filled(moves, 0);
    for (final dot in frame.ops.whereType<OpCircle>()) {
      if (dot.cx < _hintX || (dot.fill != 16 && dot.fill != 17)) continue;
      final row = (dot.cy - _guessY) ~/ _pitch;
      if (row < 0 || row >= moves) continue;
      if (dot.fill == 16) {
        exact[row]++;
      } else {
        near[row]++;
      }
    }
    final publicMoves = RegExp(
      r'^MOVE\s*:\d+:G([0-9_,]+)$',
      multiLine: true,
    ).allMatches(snapshot).take(moves).toList();
    attempts = [
      for (final (i, m) in publicMoves.indexed)
        CodeAttempt(
          m[1]!
              .split(',')
              .map((v) => int.parse(v.replaceAll('_', '')))
              .toList(),
          exact[i],
          near[i],
        ),
    ];
  }

  void carryColor(int color) {
    if (!canEdit || color < 0 || color > colorCount) return;
    carry = color;
    tool = CodeRoadTool.color;
    refreshGateChoices();
  }

  void setTool(CodeRoadTool tool) {
    if (!canEdit || (tool == CodeRoadTool.send && !readyToSend)) return;
    this.tool = tool;
    refreshGateChoices();
  }

  void undoDraft() {
    if (!canUndoDraft) return;
    final (previous, keep) = _undoDraft.removeLast();
    draft = previous;
    holds = keep;
    if (tool == CodeRoadTool.send && !readyToSend) tool = CodeRoadTool.color;
    refreshGateChoices();
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < places; i++)
      switch (tool) {
        CodeRoadTool.color when carry != null && draft[i] != carry =>
          '${i + 1}',
        CodeRoadTool.hold when draft[i] > 0 =>
          '${i + 1}${holds.contains(i) ? '−' : '+'}',
        CodeRoadTool.send when i == places ~/ 2 && readyToSend => '✓',
        _ => BoardPathRunner.blank,
      },
  ];

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    if (tool != CodeRoadTool.send) {
      _undoDraft.add(([...draft], {...holds}));
      if (tool == CodeRoadTool.color) {
        draft[lane] = carry!;
        if (carry == 0) holds.remove(lane);
      } else if (!holds.remove(lane)) {
        holds.add(lane);
      }
      return afterMove(false);
    }
    // Record the intended draft before the subsequent native draw resets it
    // to the pieces marked for carry-over. One row uses one ordinary C move.
    final row = moves;
    final values = [...draft];
    final requestedHolds = {...holds};
    return applyGesture(() {
      final originalUi = RegExp(
        r'^UI\s*:\d+:(.*)$',
        multiLine: true,
      ).firstMatch(engine.saveGame() ?? '')?[1];
      final original = originalUi?.split(',') ?? const <String>[];
      final ty = _guessY + row * _pitch + _tile ~/ 2;
      for (var i = 0; i < places; i++) {
        final tx = _guessX + i * _pitch + _tile ~/ 2;
        final sx = _tile ~/ 2 + _tile ~/ 2;
        final sy = _legendY + (values[i] - 1) * _pitch + _tile ~/ 2;
        engine.pointer(sx, sy, 0);
        engine.pointer(tx, ty, 1);
        engine.pointer(tx, ty, 2);
        if ((i < original.length && original[i].endsWith('_')) !=
            requestedHolds.contains(i)) {
          engine.tap(tx, ty, right: true);
        }
      }
      final before = engine.statePos;
      engine.tap(_hintX + _tile ~/ 2, ty);
      return before != engine.statePos;
    }, signalRejected: true);
  }
}

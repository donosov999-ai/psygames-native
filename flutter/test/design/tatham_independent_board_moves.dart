part of 'tatham_independent_win_audit_test.dart';

_Move _drag(Offset from, Offset to) =>
    (at: from, to: to, digit: null, secondary: false);

List<String> _inertiaDirections(TathamEngine oracle) {
  Offset ball() {
    final p = PuzzleFrame.parse(oracle.draw()).ops
        .whereType<OpCircle>()
        .singleWhere((p) => p.r == 10 && p.fill == 4 && p.outline == 1);
    return Offset(p.cx.toDouble(), p.cy.toDouble());
  }

  const names = {
    (0, -1): 'up',
    (0, 1): 'down',
    (-1, 0): 'left',
    (1, 0): 'right',
    (-1, -1): 'up-left',
    (1, -1): 'up-right',
    (-1, 1): 'down-left',
    (1, 1): 'down-right',
  };
  expect(oracle.solve(), isTrue);
  final path = <String>[];
  for (var i = 0; i < 150 && oracle.status == 0; i++) {
    final at = ball();
    final pos = oracle.statePos;
    oracle.select();
    expect(oracle.statePos, greaterThan(pos));
    final delta = ball() - at;
    path.add(names[(delta.dx.sign.toInt(), delta.dy.sign.toInt())]!);
  }
  expect(oracle.status, 1);
  return path;
}

List<_Move> _mineMoves(PuzzleFrame answer) {
  // The solution marks mines with the flag polygon, not an explosion.
  final mines = {
    for (final p in answer.ops.whereType<OpPoly>())
      if (p.fill == 17 && p.outline == 17 && p.points.length == 6)
        Offset(p.points[0] - 2.0, p.points[1] + 6.0),
  };
  expect(mines, hasLength(10));
  const first = Offset(120, 120);
  expect(mines, isNot(contains(first)));
  return [
    _tap(first.dx, first.dy),
    for (final m in mines) _tap(m.dx, m.dy, secondary: true),
    for (var y = 40.0; y <= 200; y += 20)
      for (var x = 40.0; x <= 200; x += 20)
        if (!mines.contains(Offset(x, y)) && Offset(x, y) != first) _tap(x, y),
  ];
}

List<_Move> _mapMoves(PuzzleFrame before, PuzzleFrame answer) {
  Map<Offset, int> paint(PuzzleFrame frame) {
    final cells = <Offset, int>{};
    Offset? tile;
    for (final op in frame.ops) {
      if (op case OpClip(x: final x, y: final y, w: 20, h: 20)) {
        tile = Offset(x.toDouble(), y.toDouble());
      } else if (op is OpClip || op is OpUnclip) {
        tile = null;
      } else if (tile != null) {
        if (op case OpRect(w: 20, h: 20, colour: final c)) {
          cells[tile + const Offset(10, 4)] = c;
        } else if (op case OpPoly(outline: 1, fill: final c, points: final p)
            when p.length == 6 && p[1] == tile.dy + 21 && p[3] == tile.dy - 1) {
          cells[tile + const Offset(10, 16)] = c;
        }
      }
    }
    return cells;
  }

  final initial = paint(before);
  final target = paint(answer);
  expect(initial.keys.toSet(), target.keys.toSet());
  final swatches = <int, Offset>{
    for (final MapEntry(key: at, value: colour) in initial.entries)
      if (colour >= 2 && colour <= 5) colour: at,
  };
  expect(swatches, hasLength(4));
  return [
    for (final MapEntry(key: at, value: colour) in target.entries)
      if (initial[at] != colour) _drag(swatches[colour]!, at),
  ];
}

List<_Move> _trackMoves(PuzzleFrame before, PuzzleFrame answer) {
  Set<Offset> joints(PuzzleFrame frame) {
    final result = <Offset>{};
    Offset? tile;
    for (final op in frame.ops) {
      if (op case OpClip(x: final x, y: final y, w: 30, h: 30)) {
        tile = Offset(x.toDouble(), y.toDouble());
      } else if (op is OpClip || op is OpUnclip) {
        tile = null;
      } else if (tile != null &&
          op is OpLine &&
          (op.colour == 5 || op.colour == 6) &&
          op.width == 3.75) {
        // Only rail (not sleeper) strokes that actually reach a cell edge.
        // Record each shared edge just once, one pixel into the first cell.
        for (final (x, y) in [(op.x1, op.y1), (op.x2, op.y2)]) {
          final dx = x - tile.dx;
          final dy = y - tile.dy;
          if ((dx == 0 || dx == 29) && dy >= 6 && dy <= 23) {
            result.add(Offset(tile.dx + (dx == 0 ? -1 : 29), tile.dy + 15));
          }
          if ((dy == 0 || dy == 29) && dx >= 6 && dx <= 23) {
            result.add(Offset(tile.dx + 15, tile.dy + (dy == 0 ? -1 : 29)));
          }
        }
      }
    }
    return result;
  }

  final start = joints(before);
  final target = joints(answer);
  expect(target.containsAll(start), isTrue);
  final needed = target.difference(start);
  expect(needed.length, greaterThan(20));
  return [for (final p in needed) _tap(p.dx, p.dy)];
}

List<_Move> _untangleMoves(PuzzleFrame before, PuzzleFrame answer) {
  List<Offset> vertices(PuzzleFrame f) => [
    for (final p in f.ops.whereType<OpCircle>())
      if (p.r == 6 && p.fill == 5 && p.outline == 4)
        Offset(p.cx.toDouble(), p.cy.toDouble()),
  ];
  final initial = vertices(before);
  final target = vertices(answer);
  expect(initial, hasLength(6));
  expect(target, hasLength(6));
  Set<(int, int)> edges(PuzzleFrame f, List<Offset> vertices) => {
    for (final l in f.ops.whereType<OpLine>())
      (
        vertices.indexOf(Offset(l.x1.toDouble(), l.y1.toDouble())),
        vertices.indexOf(Offset(l.x2.toDouble(), l.y2.toDouble())),
      ),
  };
  expect(edges(before, initial), edges(answer, target));
  return [
    for (var i = 0; i < initial.length; i++) _drag(initial[i], target[i]),
  ];
}

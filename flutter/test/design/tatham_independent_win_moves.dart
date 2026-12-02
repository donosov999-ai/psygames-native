// Gesture fixtures for modes with rotation, drag and marking controls.
part of 'tatham_independent_win_audit_test.dart';

// Fixtures intentionally use the first 3×3 preset. Search the visible
// permutation with the same legal one-step moves available on the board.
List<_Move> _permutationMoves(String mode, PuzzleFrame before) {
  final first = mode == 'Sixteen' ? 72 : 48;
  final digits = List.filled(9, '0');
  for (final t in before.ops.whereType<OpText>()) {
    if (!RegExp(r'^[1-9]$').hasMatch(t.text)) continue;
    final col = (t.x - first) ~/ 48;
    final row = (t.y - first) ~/ 48;
    if (t.x != first + col * 48 || t.y != first + row * 48) continue;
    if (col >= 0 && col < 3 && row >= 0 && row < 3) {
      digits[row * 3 + col] = t.text;
    }
  }
  final start = digits.join();
  final goal = mode == 'Fifteen' ? '123456780' : '123456789';
  expect(digits.toSet(), goal.split('').toSet());
  final queue = Queue<String>()..add(start);
  final parents = <String, (String, _Move)?>{start: null};
  while (queue.isNotEmpty && !parents.containsKey(goal)) {
    final node = queue.removeFirst();
    void add(List<int> cycle, int shift, _Move move) {
      final next = node.split('');
      for (var i = 0; i < cycle.length; i++) {
        next[cycle[(i + shift) % cycle.length]] = node[cycle[i]];
      }
      final id = next.join();
      if (parents.containsKey(id)) return;
      parents[id] = (node, move);
      queue.add(id);
    }

    switch (mode) {
      case 'Fifteen':
        final hole = node.indexOf('0');
        final row = hole ~/ 3;
        final col = hole % 3;
        for (final (r, c) in [
          (row - 1, col),
          (row + 1, col),
          (row, col - 1),
          (row, col + 1),
        ]) {
          if (r >= 0 && r < 3 && c >= 0 && c < 3) {
            add([hole, r * 3 + c], 1, _tap(48 + 48.0 * c, 48 + 48.0 * r));
          }
        }
      case 'Twiddle':
        for (var r = 0; r < 2; r++) {
          for (var c = 0; c < 2; c++) {
            final top = r * 3 + c;
            final cycle = [top, top + 1, top + 4, top + 3];
            for (final right in [false, true]) {
              add(
                cycle,
                right ? 1 : -1,
                _tap(72 + 48.0 * c, 72 + 48.0 * r, secondary: right),
              );
            }
          }
        }
      case 'Sixteen':
        for (var i = 0; i < 3; i++) {
          final axis = 72 + 48.0 * i;
          final row = [i * 3, i * 3 + 1, i * 3 + 2];
          final col = [i, i + 3, i + 6];
          add(row, -1, _tap(24, axis));
          add(row, 1, _tap(216, axis));
          add(col, -1, _tap(axis, 24));
          add(col, 1, _tap(axis, 216));
        }
    }
  }
  expect(parents, contains(goal), reason: 'legal $mode moves reach $goal');
  final moves = <_Move>[];
  for (var node = goal; node != start;) {
    final (parent, move) = parents[node]!;
    moves.add(move);
    node = parent;
  }
  return moves.reversed.toList();
}

List<_Move> _flipMoves(PuzzleFrame answer) => {
  for (final line in answer.ops.whereType<OpLine>())
    if (line.colour == 5 && line.y1 == line.y2 && line.x2 - line.x1 == 44)
      _tap((line.x1 + line.x2) / 2, 48 + 48.0 * ((line.y1 - 24) ~/ 48)),
}.toList();

List<_Move> _guessMoves(PuzzleFrame before, PuzzleFrame answer) {
  const cells = [95, 130, 165];
  final pins = [
    for (final p in answer.ops.whereType<OpCircle>())
      if (p.r == 15 && p.cy == 317 && cells.contains(p.cx)) p,
  ];
  expect(pins, hasLength(cells.length));
  final circles = before.ops.whereType<OpCircle>().where((p) => p.r == 15);
  final first = circles
      .where((p) => p.fill == 5 && cells.contains(p.cx))
      .map((p) => p.cy)
      .reduce((a, b) => a < b ? a : b)
      .toDouble();
  return [
    for (final p in pins)
      (
        at: Offset(
          31,
          circles
              .singleWhere((c) => c.cx == 31 && c.fill == p.fill)
              .cy
              .toDouble(),
        ),
        to: Offset(p.cx.toDouble(), first),
        digit: null,
        secondary: false,
      ),
    _tap(193, first),
  ];
}

List<_Move> _blackBoxMoves(PuzzleFrame answer) {
  final balls = {
    for (final c in answer.ops.whereType<OpCircle>())
      if (c.r == 14 && c.fill == 9 && c.outline == 9)
        _tap(c.cx.toDouble(), c.cy.toDouble()),
  };
  expect(balls, hasLength(3));
  return [...balls, _tap(32, 32)];
}

List<_Move> _netMoves(PuzzleFrame before, PuzzleFrame answer) {
  Map<Offset, int> masks(PuzzleFrame frame) {
    final tiles = <Offset, int>{};
    Offset? tile;
    for (final op in frame.ops) {
      if (op case OpClip(x: final x, y: final y, w: 32, h: 32)) {
        tile = Offset(x + 16.0, y + 16.0);
      } else if (op is OpClip || op is OpUnclip) {
        tile = null;
      } else if (tile != null &&
          op is OpPoly &&
          op.fill == 3 &&
          op.outline == 3) {
        var mask = tiles[tile] ?? 0;
        for (var i = 0; i < op.points.length; i += 2) {
          final dx = op.points[i] - tile.dx;
          final dy = op.points[i + 1] - tile.dy;
          if (dy <= -15) mask |= 1;
          if (dx >= 15) mask |= 2;
          if (dy >= 15) mask |= 4;
          if (dx <= -15) mask |= 8;
        }
        tiles[tile] = mask;
      }
    }
    return tiles;
  }

  final initial = masks(before);
  final solved = masks(answer);
  expect(solved, hasLength(25));
  expect(initial.keys.toSet(), solved.keys.toSet());
  final moves = <_Move>[];
  for (final MapEntry(key: at, value: initialMask) in initial.entries) {
    var mask = initialMask;
    var turns = 0;
    while (mask != solved[at] && turns < 4) {
      mask = ((mask << 1) | (mask >> 3)) & 15;
      turns++;
    }
    expect(turns, lessThan(4), reason: 'wire at $at only rotates');
    final right = turns == 1;
    for (var i = 0; i < (right ? 1 : (4 - turns) % 4); i++) {
      moves.add(_tap(at.dx, at.dy, secondary: right));
    }
  }
  return moves;
}

List<_Move> _magnetMoves(PuzzleFrame answer) {
  final moves = <_Move>{};
  for (final r in answer.ops.whereType<OpRect>()) {
    if (r.colour != 7 && r.colour != 9) continue;
    for (var y = 52; y < 212; y += 32) {
      for (var x = 52; x < 244; x += 32) {
        if (x < r.x || x >= r.x + r.w || y < r.y || y >= r.y + r.h) {
          continue;
        }
        // A neutral domino has two neutral ends. Select the left/top one,
        // recognised by its painted rectangle crossing the joining edge.
        if (r.colour == 9 || r.x + r.w == x + 17 || r.y + r.h == y + 17) {
          moves.add(_tap(x.toDouble(), y.toDouble(), secondary: r.colour == 7));
        }
      }
    }
  }
  expect(moves, hasLength(15));
  return moves.toList();
}

List<_Move> _bridgeMoves(PuzzleFrame before, PuzzleFrame answer) {
  final islands = {
    for (final t in before.ops.whereType<OpText>())
      if (int.tryParse(t.text) case final n? when n > 0)
        Offset(t.x.toDouble(), t.y.toDouble()): n,
  };
  final bridges = answer.ops.whereType<OpRect>().where((r) => r.colour == 1);
  final moves = <_Move>[];
  final counts = <Offset, int>{};
  for (final a in islands.keys) {
    for (final across in [true, false]) {
      final neighbours =
          islands.keys
              .where(
                (b) => across
                    ? b.dy == a.dy && b.dx > a.dx
                    : b.dx == a.dx && b.dy > a.dy,
              )
              .toList()
            ..sort(
              (b, c) =>
                  (b - a).distanceSquared.compareTo((c - a).distanceSquared),
            );
      if (neighbours.isEmpty) continue;
      final b = neighbours.first;
      final centre = (a + b) / 2;
      final lines = {
        for (final r in bridges)
          if (across
              ? r.w > r.h * 3 &&
                    r.x <= centre.dx &&
                    r.x + r.w >= centre.dx &&
                    (r.y + r.h / 2 - centre.dy).abs() <= 8
              : r.h > r.w * 3 &&
                    r.y <= centre.dy &&
                    r.y + r.h >= centre.dy &&
                    (r.x + r.w / 2 - centre.dx).abs() <= 8)
            across ? r.y : r.x,
      };
      for (final _ in lines) {
        moves.add((at: a, to: b, digit: null, secondary: false));
      }
      counts.update(a, (n) => n + lines.length, ifAbsent: () => lines.length);
      counts.update(b, (n) => n + lines.length, ifAbsent: () => lines.length);
    }
  }
  expect(counts, islands, reason: 'decoded bridge counts match every clue');
  return moves;
}

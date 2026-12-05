part of 'tatham_independent_win_audit_test.dart';

Iterable<int> _gridNeighbours(int i, int size) sync* {
  if (i % size > 0) yield i - 1;
  if (i % size < size - 1) yield i + 1;
  if (i >= size) yield i - size;
  if (i < size * (size - 1)) yield i + size;
}

Set<int> _colourGroup(List<int> board, int i, int size) {
  final group = {i};
  final frontier = [i];
  for (var k = 0; k < frontier.length; k++) {
    for (final n in _gridNeighbours(frontier[k], size)) {
      if (board[n] == board[i] && group.add(n)) frontier.add(n);
    }
  }
  return group;
}

Offset _square(int i, int size, double first, double spacing) =>
    Offset(first + spacing * (i % size), first + spacing * (i ~/ size));

_Move _colourTap(int i, int size) =>
    (at: _square(i, size, 32, 32), to: null, digit: null, secondary: false);

List<_Move> _netslideMoves(PuzzleFrame before, PuzzleFrame answer) {
  // The first preset is a 3×3 board. The power source in the central square
  // prevents both its row and its column from sliding.
  const rows = [
    ([0, 1, 2], Offset(24, 72), Offset(216, 72)),
    ([6, 7, 8], Offset(24, 168), Offset(216, 168)),
    ([0, 3, 6], Offset(72, 24), Offset(72, 216)),
    ([2, 5, 8], Offset(168, 24), Offset(168, 216)),
  ];
  List<int> wires(PuzzleFrame frame) {
    final tiles = List.filled(9, 0);
    for (final l in frame.ops.whereType<OpLine>()) {
      if (l.colour != 3 || (l.x1 - 72) % 48 != 0 || (l.y1 - 72) % 48 != 0) {
        continue;
      }
      final col = (l.x1 - 72) ~/ 48;
      final row = (l.y1 - 72) ~/ 48;
      if (row < 0 || row >= 3 || col < 0 || col >= 3) continue;
      final dx = l.x2 - l.x1;
      final dy = l.y2 - l.y1;
      if (dy == 0 && dx.abs() == 23) tiles[row * 3 + col] |= dx > 0 ? 2 : 8;
      if (dx == 0 && dy.abs() == 23) tiles[row * 3 + col] |= dy > 0 ? 4 : 1;
    }
    expect(tiles, everyElement(isPositive));
    return tiles;
  }

  String key(List<int> board) => String.fromCharCodes(board);
  final target = key(wires(answer));
  final start = wires(before);
  final queue = Queue<(List<int>, List<_Move>)>()..add((start, []));
  final seen = {key(start)};
  while (queue.isNotEmpty) {
    final (board, path) = queue.removeFirst();
    if (key(board) == target) return path;
    for (final (indices, plus, minus) in rows) {
      for (final shift in [-1, 1]) {
        final next = [...board];
        for (var i = 0; i < 3; i++) {
          next[indices[i]] = board[indices[(i + shift) % 3]];
        }
        if (seen.add(key(next))) {
          final button = shift == 1 ? plus : minus;
          queue.add((next, [...path, _tap(button.dx, button.dy)]));
        }
      }
    }
  }
  fail('No sequence of legal shifts reaches the connected network');
}

List<_Move> _pegMoves(PuzzleFrame frame) {
  final holes = <int>{};
  var board = 0;
  for (final p in frame.ops.whereType<OpCircle>()) {
    if (p.r != 8 || (p.fill != 2 && p.fill != 3)) continue;
    final i = ((p.cy - 32) ~/ 33) * 5 + (p.cx - 32) ~/ 33;
    holes.add(i);
    if (p.fill == 3) board |= 1 << i;
  }
  expect(holes.length, greaterThan(10));
  final candidates = [
    for (final from in holes)
      for (final over in _gridNeighbours(from, 5))
        if (holes.contains(over) &&
            _gridNeighbours(over, 5).contains(2 * over - from) &&
            holes.contains(2 * over - from))
          (from, over, 2 * over - from),
  ];
  final seen = <int>{};
  List<_Move>? search(int board) {
    if (board != 0 && (board & (board - 1)) == 0) return [];
    if (!seen.add(board)) return null;
    for (final (from, over, to) in candidates) {
      final used = (1 << from) | (1 << over);
      final free = 1 << to;
      if ((board & used) != used || (board & free) != 0) continue;
      final rest = search((board ^ used) | free);
      if (rest != null) {
        return [
          _drag(_square(from, 5, 32, 33), _square(to, 5, 32, 33)),
          ...rest,
        ];
      }
    }
    return null;
  }

  final moves = search(board);
  expect(moves, isNotNull, reason: 'legal jumps leave exactly one peg');
  return moves!;
}

List<int> _colourBoard(PuzzleFrame frame, int size, int minWidth) {
  final cells = List.filled(size * size, 0);
  for (final r in frame.ops.whereType<OpRect>()) {
    if (r.colour == 0 ||
        r.w < minWidth ||
        r.h < minWidth ||
        r.w > 32 ||
        r.h > 32) {
      continue;
    }
    if ((r.x - 16) % 32 != 0 || (r.y - 16) % 32 != 0) continue;
    final col = (r.x - 16) ~/ 32;
    final row = (r.y - 16) ~/ 32;
    if (col >= 0 && col < size && row >= 0 && row < size) {
      cells[row * size + col] = r.colour;
    }
  }
  expect(cells, everyElement(isPositive));
  expect(cells.toSet(), hasLength(3));
  return cells;
}

List<_Move> _floodMoves(PuzzleFrame frame) {
  const size = 12;
  final start = _colourBoard(frame, size, 32);
  final colours = start.toSet();
  final queue = Queue<(List<int>, List<int>)>()..add((start, []));
  final seen = {start.join()};
  final counter = frame.ops.whereType<OpText>().singleWhere((t) => t.x == -1);
  final limit = int.parse(
    RegExp(r'/ (\d+)').firstMatch(counter.text)!.group(1)!,
  );
  while (queue.isNotEmpty) {
    final (board, path) = queue.removeFirst();
    final flooded = _colourGroup(board, 0, size);
    if (flooded.length == board.length) {
      return [for (final i in path) _colourTap(i, size)];
    }
    if (path.length == limit) continue;
    for (final colour in colours.where((c) => c != board.first)) {
      final cell = board.indexOf(colour);
      if (cell == -1) continue;
      final next = [...board];
      for (final i in flooded) {
        next[i] = colour;
      }
      if (seen.add(next.join())) queue.add((next, [...path, cell]));
    }
  }
  fail('No legal Flood win within its displayed limit of $limit');
}

List<_Move> _sameGameMoves(PuzzleFrame frame) {
  const size = 5;
  final start = _colourBoard(frame, size, 30);
  final seen = <String>{};
  List<int>? search(List<int> board) {
    if (board.every((c) => c == 0)) return [];
    if (!seen.add(board.join())) return null;
    final visited = <int>{};
    for (var i = 0; i < board.length; i++) {
      if (board[i] == 0 || visited.contains(i)) continue;
      final group = _colourGroup(board, i, size);
      visited.addAll(group);
      if (group.length < 2) continue;
      final next = List.filled(board.length, 0);
      var toCol = 0;
      for (var col = 0; col < size; col++) {
        var toRow = size - 1;
        for (var row = size - 1; row >= 0; row--) {
          final j = row * size + col;
          if (board[j] != 0 && !group.contains(j)) {
            next[toRow-- * size + toCol] = board[j];
          }
        }
        if (toRow < size - 1) toCol++;
      }
      if (search(next) case final rest?) return [i, ...rest];
    }
    return null;
  }

  final path = search(start);
  expect(path, isNotNull, reason: 'the chosen removals empty the board');
  return [
    for (final i in path!)
      for (var tap = 0; tap < 2; tap++) _colourTap(i, size),
  ];
}

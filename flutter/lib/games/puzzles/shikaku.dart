import 'dart:math' as math;

class ShikakuPuzzle {
  const ShikakuPuzzle(
    this.id,
    this.width,
    this.height,
    this.clues, {
    this.cutouts = const {},
  });

  final String id;
  final int width, height;
  final Map<int, int> clues;
  final Set<int> cutouts;

  int get area => width * height - cutouts.length;
  Set<int> get cells => {
    for (var cell = 0; cell < width * height; cell++)
      if (!cutouts.contains(cell)) cell,
  };
  bool contains(int x, int y) =>
      x >= 0 &&
      y >= 0 &&
      x < width &&
      y < height &&
      !cutouts.contains(y * width + x);

  ShikakuIssue? issue(
    ShikakuRect rect,
    Iterable<ShikakuRect> placed, {
    bool erase = false,
  }) {
    if (!rect.fits(width, height) ||
        rect.indices(width).any(cutouts.contains)) {
      return ShikakuIssue.cutout;
    }
    if (erase) return null;
    if (placed.any(rect.intersects)) return ShikakuIssue.overlap;
    final numbers = rect.indices(width).map((cell) => clues[cell]).nonNulls;
    return numbers.length == 1 && numbers.single == rect.area
        ? null
        : ShikakuIssue.clue;
  }
}

enum ShikakuIssue { cutout, overlap, clue }

class ShikakuRect {
  const ShikakuRect(this.left, this.top, this.right, this.bottom);

  factory ShikakuRect.between(({int x, int y}) a, ({int x, int y}) b) =>
      ShikakuRect(
        math.min(a.x, b.x),
        math.min(a.y, b.y),
        math.max(a.x, b.x),
        math.max(a.y, b.y),
      );

  final int left, top, right, bottom;

  int get area => (right - left + 1) * (bottom - top + 1);
  bool fits(int width, int height) =>
      left >= 0 &&
      top >= 0 &&
      right < width &&
      bottom < height &&
      left <= right &&
      top <= bottom;

  Iterable<int> indices(int width) sync* {
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        yield y * width + x;
      }
    }
  }

  bool intersects(ShikakuRect other) =>
      other.right >= left &&
      other.left <= right &&
      other.bottom >= top &&
      other.top <= bottom;

  bool touches(ShikakuRect other) =>
      ((right + 1 == other.left || other.right + 1 == left) &&
          other.bottom >= top &&
          other.top <= bottom) ||
      ((bottom + 1 == other.top || other.bottom + 1 == top) &&
          other.right >= left &&
          other.left <= right);

  List<int> toJson() => [left, top, right, bottom];
}

class ShikakuRound {
  ShikakuRound(this.puzzle);

  final ShikakuPuzzle puzzle;
  final _moves = <List<int>>[];
  final _history = <List<ShikakuRect>>[const []];

  List<ShikakuRect> get regions => _history.last;
  bool get canUndo => _moves.isNotEmpty;
  bool get solved =>
      regions.fold(0, (sum, rect) => sum + rect.area) == puzzle.area;

  bool apply(ShikakuRect rect, {bool erase = false}) {
    if (solved || puzzle.issue(rect, regions, erase: erase) != null) {
      return false;
    }
    final next = erase
        ? regions.where((region) => !rect.intersects(region)).toList()
        : [...regions, rect];
    if (next.length == regions.length) return false;
    _history.add(List.unmodifiable(next));
    _moves.add([...rect.toJson(), erase ? 1 : 0]);
    return true;
  }

  void undo() {
    if (!canUndo || solved) return;
    _moves.removeLast();
    _history.removeLast();
  }

  List<List<int>> toJson() => List.of(_moves);

  static ShikakuRound? restore(ShikakuPuzzle puzzle, Object? json) {
    if (json is! List) return null;
    final round = ShikakuRound(puzzle);
    for (final move in json) {
      if (move is! List || move.length != 5 || move.any((v) => v is! int)) {
        return null;
      }
      final row = move.cast<int>();
      if (row[4] != 0 && row[4] != 1) return null;
      if (!round.apply(
        ShikakuRect(row[0], row[1], row[2], row[3]),
        erase: row[4] == 1,
      )) {
        return null;
      }
    }
    return round;
  }
}

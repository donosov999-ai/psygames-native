import '../word_crossword/model.dart';

typedef LoopEdge = ({int first, int second});

LoopEdge loopEdge(int a, int b) =>
    a < b ? (first: a, second: b) : (first: b, second: a);

enum KropkiSide { loop, words }

typedef GarlandPlacement = ({KropkiSide side, CrosswordCell start});

class KropkiWordPair {
  const KropkiWordPair({
    required this.width,
    required this.height,
    required this.dots,
    required this.words,
    required this.garlandHeight,
    required this.garlandWidth,
    required this.garlandDots,
  });

  final int width, height;
  final Set<KropkiCrosswordDot> dots;
  final List<String> words;
  final int garlandHeight, garlandWidth;
  final Set<KropkiCrosswordDot> garlandDots;
  int get size => width * height;

  CrosswordCell cell(int index) => (row: index ~/ width, column: index % width);
  int index(CrosswordCell cell) => cell.row * width + cell.column;

  Iterable<int> neighbors(int id) sync* {
    final point = cell(id);
    if (point.column > 0) yield id - 1;
    if (point.column < width - 1) yield id + 1;
    if (point.row > 0) yield id - width;
    if (point.row < height - 1) yield id + width;
  }

  Iterable<CrosswordCell> covered(CrosswordCell anchor) sync* {
    for (var row = 0; row < garlandHeight; row++) {
      for (var column = 0; column < garlandWidth; column++) {
        yield (row: anchor.row + row, column: anchor.column + column);
      }
    }
  }

  ({KropkiCrosswordDot dot, LoopEdge edge}) _edge(KropkiCrosswordDot dot) {
    final first = index(dot.before);
    return (
      dot: dot,
      edge: (first: first, second: first + (dot.down ? width : 1)),
    );
  }

  bool validAnchor(CrosswordCell anchor) {
    if (anchor.row < 0 ||
        anchor.column < 0 ||
        anchor.row + garlandHeight > height ||
        anchor.column + garlandWidth > width) {
      return false;
    }
    final cells = covered(anchor).map(index).toSet();
    return !dots
        .map(_edge)
        .any(
          (clue) =>
              cells.contains(clue.edge.first) ||
              cells.contains(clue.edge.second),
        );
  }

  Set<KropkiCrosswordDot> clues(KropkiSide side, GarlandPlacement? placement) =>
      {
        ...dots,
        if (placement?.side == side)
          for (final dot in garlandDots)
            (
              before: (
                row: placement!.start.row + dot.before.row,
                column: placement.start.column + dot.before.column,
              ),
              down: dot.down,
              dark: dot.dark,
            ),
      };

  WordCrosswordBoard crossword(GarlandPlacement? placement) =>
      WordCrosswordBoard(
        height: height,
        width: width,
        words: words,
        dots: clues(KropkiSide.words, placement),
      );

  (int, int) _direction(int a, int b) {
    final head = cell(a), tail = cell(b);
    return (tail.row - head.row, tail.column - head.column);
  }

  bool _matchesLoopDots(List<int> path, Set<KropkiCrosswordDot> activeDots) {
    int at(int i) => path[i % size];
    for (final clue in activeDots.map(_edge)) {
      final a = path.indexOf(clue.edge.first);
      final b = path.indexOf(clue.edge.second);
      final start = (a + 1) % size == b
          ? a
          : (b + 1) % size == a
          ? b
          : -1;
      if (start < 0) return false;
      final direction = _direction(at(start), at(start + 1));
      var left = start;
      var right = start + 1;
      while (_direction(at(left - 1), at(left)) == direction) {
        left--;
      }
      while (_direction(at(right), at(right + 1)) == direction) {
        right++;
      }
      final first = start - left + 1;
      final second = right - start;
      if (clue.dot.dark
          ? first != 2 * second && second != 2 * first
          : (first - second).abs() != 1) {
        return false;
      }
    }
    return true;
  }

  bool acceptsLoop(Set<LoopEdge> edges, GarlandPlacement? placement) {
    if (edges.length != size) return false;
    final attached = List.generate(size, (_) => <int>[]);
    for (final edge in edges) {
      if (edge.first < 0 ||
          edge.second >= size ||
          !neighbors(edge.first).contains(edge.second)) {
        return false;
      }
      attached[edge.first].add(edge.second);
      attached[edge.second].add(edge.first);
    }
    if (!attached.every((vertices) => vertices.length == 2)) return false;
    final path = [0];
    var previous = -1;
    while (path.length < size) {
      final current = path.last;
      final next = attached[current].firstWhere((id) => id != previous);
      if (path.contains(next)) return false;
      path.add(next);
      previous = current;
    }
    return attached[path.last].contains(path.first) &&
        _matchesLoopDots(path, clues(KropkiSide.loop, placement));
  }

  Iterable<Set<LoopEdge>> loops(GarlandPlacement? placement) {
    final active = clues(KropkiSide.loop, placement);
    Iterable<Set<LoopEdge>> walk(List<int> path, Set<int> used) sync* {
      if (path.length == size) {
        if (path[1] < path.last &&
            neighbors(path.last).contains(0) &&
            _matchesLoopDots(path, active)) {
          yield {
            for (var i = 0; i < size; i++)
              loopEdge(path[i], path[(i + 1) % size]),
          };
        }
        return;
      }
      for (final next in neighbors(path.last)) {
        if (!used.contains(next)) yield* walk([...path, next], {...used, next});
      }
    }

    return walk([0], {0});
  }

  Iterable<GarlandPlacement> placements() sync* {
    for (final side in KropkiSide.values) {
      for (var row = 0; row < height; row++) {
        for (var column = 0; column < width; column++) {
          final anchor = (row: row, column: column);
          if (validAnchor(anchor)) yield (side: side, start: anchor);
        }
      }
    }
  }

  bool accepts({
    required GarlandPlacement placement,
    required Set<LoopEdge> loop,
    required Map<CrosswordCell, String> filled,
  }) =>
      validAnchor(placement.start) &&
      (placement.side == KropkiSide.loop
          ? loops(null).take(2).length > 1
          : crossword(null).solutions().take(2).length > 1) &&
      acceptsLoop(loop, placement) &&
      crossword(placement).accepts(filled);
}

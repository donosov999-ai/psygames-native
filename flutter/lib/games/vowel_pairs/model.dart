import 'package:flutter/widgets.dart' show StringCharacters;

typedef PairCell = ({int q, int r});
typedef PairEdge = ({PairCell first, PairCell second});

const pairSteps = [
  (q: 1, r: 0),
  (q: 0, r: 1),
  (q: -1, r: 1),
  (q: -1, r: 0),
  (q: 0, r: -1),
  (q: 1, r: -1),
];

PairEdge pairEdge(PairCell first, PairCell second) =>
    first.r < second.r || first.r == second.r && first.q < second.q
    ? (first: first, second: second)
    : (first: second, second: first);

class VowelPairsBoard {
  const VowelPairsBoard({
    required this.width,
    required this.height,
    required this.words,
    required this.vowels,
    required this.dots,
    this.givens = const {},
  });

  final int width;
  final int height;
  final List<String> words;
  final String vowels;

  /// True is a black dot, requiring equal vowels. False requires equal
  /// consonants. Equal letters on other edges are forbidden.
  final Map<PairEdge, bool> dots;
  final Map<PairCell, String> givens;

  bool inside(PairCell cell) =>
      cell.q >= 0 && cell.q < width && cell.r >= 0 && cell.r < height;

  Iterable<PairCell> get cells sync* {
    for (var r = 0; r < height; r++) {
      for (var q = 0; q < width; q++) {
        yield (q: q, r: r);
      }
    }
  }

  Map<PairCell, String> placement(String word, PairCell start, int direction) {
    final step = pairSteps[direction];
    return {
      for (final (index, letter) in word.characters.indexed)
        (q: start.q + step.q * index, r: start.r + step.r * index): letter,
    };
  }

  bool compatible(Map<PairCell, String> letters) {
    for (final entry in letters.entries) {
      for (final delta in pairSteps) {
        final other = (q: entry.key.q + delta.q, r: entry.key.r + delta.r);
        final adjacent = letters[other];
        if (adjacent == null) continue;
        final dot = dots[pairEdge(entry.key, other)];
        if (dot == null
            ? entry.value == adjacent
            : entry.value != adjacent || vowels.contains(entry.value) != dot) {
          return false;
        }
      }
    }
    return true;
  }

  Iterable<Map<PairCell, String>> solutions({Map<PairCell, String>? only}) {
    final fixed = only ?? givens;
    if (!fixed.keys.every(inside) || !compatible(fixed)) return const [];
    final seen = <String>{};

    Iterable<Map<PairCell, String>> place(
      int index,
      Map<PairCell, String> filled,
    ) sync* {
      if (index == words.length) {
        if (!fixed.entries.every((given) => filled[given.key] == given.value) ||
            !dots.keys.every(
              (dot) =>
                  filled.containsKey(dot.first) &&
                  filled.containsKey(dot.second),
            )) {
          return;
        }
        final key = cells.map((cell) => filled[cell] ?? '.').join();
        if (seen.add(key)) yield filled;
        return;
      }
      final word = words[index];
      for (final start in cells) {
        for (var direction = 0; direction < pairSteps.length; direction++) {
          final tiles = placement(word, start, direction);
          if (!tiles.entries.every(
            (tile) =>
                inside(tile.key) &&
                !filled.containsKey(tile.key) &&
                (fixed[tile.key] == tile.value ||
                    only == null && !fixed.containsKey(tile.key)),
          )) {
            continue;
          }
          final next = {...filled, ...tiles};
          if (compatible({...fixed, ...next})) yield* place(index + 1, next);
        }
      }
    }

    return place(0, const {});
  }

  bool accepts(Map<PairCell, String> filled) =>
      givens.entries.every((tile) => filled[tile.key] == tile.value) &&
      solutions(only: filled).isNotEmpty;
}

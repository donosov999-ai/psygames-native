import '../domino_layout.dart';

class DominoLoop extends DominoLayout {
  DominoLoop({required int size, required int largestPip, required this.target})
    : super(
        width: size,
        height: size,
        stock: {
          for (var a = 0; a <= largestPip; a++)
            for (var b = a; b <= largestPip; b++) (first: a, second: b): 1,
        },
      );

  static List<DominoLoop> levels() => [
    DominoLoop(size: 5, largestPip: 2, target: BigInt.from(43113)),
    DominoLoop(size: 13, largestPip: 6, target: BigInt.parse('6666555713388')),
  ];

  final BigInt target;

  Iterable<int> _occupiedNeighbors(int cell) sync* {
    final column = cell % width;
    if (column > 0 && pipAt(cell - 1) != null) yield cell - 1;
    if (column + 1 < width && pipAt(cell + 1) != null) yield cell + 1;
    if (cell >= width && pipAt(cell - width) != null) yield cell - width;
    if (cell + width < cellCount && pipAt(cell + width) != null) {
      yield cell + width;
    }
  }

  bool get validLoop {
    if (!stockPlaced) return false;
    final occupied = {
      for (var cell = 0; cell < cellCount; cell++)
        if (pipAt(cell) != null) cell,
    };
    if (occupied.isEmpty) return false;
    final links = {
      for (final cell in occupied) cell: _occupiedNeighbors(cell).toSet(),
    };
    for (final cell in occupied) {
      final neighbors = links[cell]!;
      if (neighbors.length != 2 ||
          neighbors.any(
            (neighbor) =>
                neighbor != partnerAt(cell) && pipAt(cell) != pipAt(neighbor),
          )) {
        return false;
      }

      final row = cell ~/ width;
      final column = cell % width;
      for (final dr in [-1, 1]) {
        for (final dc in [-1, 1]) {
          if (row + dr < 0 ||
              row + dr >= height ||
              column + dc < 0 ||
              column + dc >= width) {
            continue;
          }
          final diagonal = cell + dr * width + dc;
          if (!occupied.contains(diagonal)) continue;
          // One shared neighbor is a turn. Zero is a self-touch and two
          // denotes a filled 2×2 square.
          if (neighbors.intersection(links[diagonal]!).length != 1) {
            return false;
          }
        }
      }
    }

    final pending = [occupied.first];
    final reached = <int>{};
    while (pending.isNotEmpty) {
      final cell = pending.removeLast();
      if (reached.add(cell)) pending.addAll(links[cell]!);
    }
    return reached.length == occupied.length;
  }

  BigInt get score {
    var sum = BigInt.zero;
    final ten = BigInt.from(10);
    for (var row = 0; row < height; row++) {
      var run = BigInt.zero;
      for (var column = 0; column < width; column++) {
        final pip = pipAt(row * width + column);
        if (pip == null) {
          sum += run;
          run = BigInt.zero;
        } else {
          run = run * ten + BigInt.from(pip);
        }
      }
      sum += run;
    }
    return sum;
  }

  @override
  bool get solved => validLoop && score >= target;
}

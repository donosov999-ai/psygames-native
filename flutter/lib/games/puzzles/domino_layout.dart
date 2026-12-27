typedef DominoPips = ({int first, int second});

abstract class DominoLayout {
  DominoLayout({
    required this.width,
    required this.height,
    required Map<DominoPips, int> stock,
  }) : remaining = {...stock};

  final int width, height;
  final Map<DominoPips, int> remaining;
  final _tiles = <int, ({int other, int pips, DominoPips tile})>{};

  bool get solved;

  int get cellCount => width * height;
  bool get stockPlaced => remaining.values.every((count) => count == 0);
  int? pipAt(int cell) => _tiles[cell]?.pips;
  int? partnerAt(int cell) => _tiles[cell]?.other;

  bool adjacent(int a, int b) =>
      (a ~/ width - b ~/ width).abs() + (a % width - b % width).abs() == 1;

  bool locked(int cell) => false;

  bool available(int cell) =>
      cell >= 0 &&
      cell < cellCount &&
      !locked(cell) &&
      !_tiles.containsKey(cell);

  bool place(int a, int b, DominoPips tile, {bool reverse = false}) {
    final count = remaining[tile] ?? 0;
    if (count == 0 || !available(a) || !available(b) || !adjacent(a, b)) {
      return false;
    }
    remaining[tile] = count - 1;
    _tiles[a] = (
      other: b,
      pips: reverse ? tile.second : tile.first,
      tile: tile,
    );
    _tiles[b] = (
      other: a,
      pips: reverse ? tile.first : tile.second,
      tile: tile,
    );
    return true;
  }

  void remove(int cell) {
    if (locked(cell)) return;
    final half = _tiles.remove(cell);
    if (half == null) return;
    _tiles.remove(half.other);
    remaining.update(half.tile, (count) => count + 1);
  }
}

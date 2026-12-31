import '../puzzles/domino_layout.dart';

class DominoConstructionDeal {
  const DominoConstructionDeal({
    required this.width,
    required this.height,
    required this.maxPip,
    required this.slots,
    required this.clues,
  });

  final int width;
  final int height;
  final int maxPip;
  final List<(int, int)> slots;
  final Map<int, int> clues;

  DominoConstruction start() => DominoConstruction(this);
}

class DominoConstruction extends DominoLayout {
  DominoConstruction(this.deal)
    : super(
        width: deal.width,
        height: deal.height,
        stock: {
          for (var first = 1; first <= deal.maxPip; first++)
            for (var second = first; second <= deal.maxPip; second++)
              (first: first, second: second): 1,
        },
      ) {
    for (final (a, b) in deal.slots) {
      if (a < 0 ||
          a >= cellCount ||
          b < 0 ||
          b >= cellCount ||
          !adjacent(a, b) ||
          _slots.containsKey(a) ||
          _slots.containsKey(b)) {
        throw ArgumentError('Invalid Domino Construction slot');
      }
      _slots[a] = b;
      _slots[b] = a;
    }
    if (deal.slots.length != remaining.length ||
        deal.clues.entries.any(
          (c) => locked(c.key) || c.value < 1 || c.value > deal.maxPip,
        )) {
      throw ArgumentError('Invalid Domino Construction deal');
    }
  }

  final DominoConstructionDeal deal;
  final _slots = <int, int>{};

  @override
  bool locked(int cell) => !_slots.containsKey(cell);

  int? slotPartner(int cell) => _slots[cell];

  @override
  bool place(int a, int b, DominoPips tile, {bool reverse = false}) {
    if (_slots[a] != b) return false;
    final first = reverse ? tile.second : tile.first;
    final second = reverse ? tile.first : tile.second;
    final clueA = deal.clues[a];
    final clueB = deal.clues[b];
    if ((clueA != null && clueA != first) ||
        (clueB != null && clueB != second)) {
      return false;
    }
    return super.place(a, b, tile, reverse: reverse);
  }

  Iterable<int> edgeNeighbors(int cell) sync* {
    final row = cell ~/ width;
    final col = cell % width;
    if (col > 0) yield cell - 1;
    if (col + 1 < width) yield cell + 1;
    if (row > 0) yield cell - width;
    if (row + 1 < height) yield cell + width;
  }

  bool edgeConflict(int cell) {
    final here = pipAt(cell) ?? deal.clues[cell];
    if (here == null) return false;
    for (final next in edgeNeighbors(cell)) {
      if (_slots[cell] == next) continue;
      final other = pipAt(next) ?? deal.clues[next];
      if (other != null && other != here) return true;
    }
    return false;
  }

  @override
  bool get solved => stockPlaced && !_slots.keys.any(edgeConflict);
}

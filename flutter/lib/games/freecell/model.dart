import '../card_solitaire/klondike.dart' show PlayingCard, Suit;
import 'deals.dart';

typedef FreeCellPick = ({int from, int count});
typedef FreeCellMove = ({int from, int count, int to});

class FreeCell {
  FreeCell._(List<List<int>> columns, List<int?> cells, List<int> bases)
    : columns = List.unmodifiable(columns.map(List<int>.unmodifiable)),
      cells = List.unmodifiable(cells),
      bases = List.unmodifiable(bases);

  static const columnCount = 8;
  static const cellStart = 8;
  static const baseStart = 12;
  static final levelCount = freeCellDeals.length;

  final List<List<int>> columns;
  final List<int?> cells;
  final List<int> bases;

  static PlayingCard card(int id) =>
      PlayingCard(Suit.values[id ~/ 13], id % 13 + 1);
  static FreeCell deal(int level) => FreeCell._(
    freeCellDeals[level - 1],
    List.filled(4, null),
    List.filled(4, 0),
  );

  int get homeCount => bases.fold(0, (sum, value) => sum + value);
  bool get won => homeCount == 52;

  static bool follows(int card, int upper) =>
      card ~/ 13 % 2 != upper ~/ 13 % 2 && card % 13 + 1 == upper % 13;

  bool canPick(FreeCellPick pick) {
    final (from: from, count: count) = pick;
    if (from < 0 || from >= baseStart || count < 1) return false;
    if (from >= cellStart) return count == 1 && cells[from - cellStart] != null;
    final pile = columns[from];
    if (count > pile.length) return false;
    for (var at = pile.length - count + 1; at < pile.length; at++) {
      if (!follows(pile[at], pile[at - 1])) return false;
    }
    return true;
  }

  int sequenceCapacity(int destination) {
    final emptyCells = cells.where((card) => card == null).length;
    final emptyColumns = columns.indexed
        .where((entry) => entry.$1 != destination && entry.$2.isEmpty)
        .length;
    return (emptyCells + 1) << emptyColumns;
  }

  bool canMove(FreeCellMove move) {
    final (from: from, count: count, to: to) = move;
    if (to < 0 ||
        to >= 16 ||
        from == to ||
        !canPick((from: from, count: count))) {
      return false;
    }
    final first = from < cellStart
        ? columns[from][columns[from].length - count]
        : cells[from - cellStart]!;
    if (to < cellStart) {
      final target = columns[to];
      return count <= sequenceCapacity(to) &&
          (target.isEmpty || follows(first, target.last));
    }
    if (count != 1) return false;
    if (to < baseStart) return cells[to - cellStart] == null;
    return first ~/ 13 == to - baseStart && first % 13 == bases[to - baseStart];
  }

  FreeCell? play(FreeCellMove move) {
    if (!canMove(move)) return null;
    final (from: from, count: count, to: to) = move;
    final columns = [
      for (final pile in this.columns) [...pile],
    ];
    final cells = [...this.cells];
    final bases = [...this.bases];
    final List<int> moved;
    if (from < cellStart) {
      final pile = columns[from];
      final start = pile.length - count;
      moved = pile.sublist(start);
      pile.removeRange(start, pile.length);
    } else {
      moved = [cells[from - cellStart]!];
      cells[from - cellStart] = null;
    }
    if (to < cellStart) {
      columns[to].addAll(moved);
    } else if (to < baseStart) {
      cells[to - cellStart] = moved.single;
    } else {
      bases[to - baseStart]++;
    }
    return FreeCell._(columns, cells, bases);
  }

  bool get hasMove {
    for (var from = 0; from < baseStart; from++) {
      for (var to = 0; to < 16; to++) {
        if (canMove((from: from, count: 1, to: to))) return true;
      }
    }
    return false;
  }

  static FreeCellMove decode(int value) =>
      (from: (value ~/ 16) % 16, count: value ~/ 256 + 1, to: value % 16);

  static int encode(FreeCellMove move) =>
      (move.count - 1) * 256 + move.from * 16 + move.to;
}

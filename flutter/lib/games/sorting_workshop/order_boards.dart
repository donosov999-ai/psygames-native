part of 'model.dart';

final class NeighborSwap extends WorkshopBoard {
  const NeighborSwap(this.row, [this.cursor = 0]);

  final List<int> row;
  final int cursor;
  @override
  int get actionCount => 3;
  @override
  bool get won =>
      row.indexed.skip(1).every((entry) => row[entry.$1 - 1] <= entry.$2);
  @override
  Object get position => (cursor, row.join(','));

  @override
  NeighborSwap? play(int action) {
    switch (action) {
      case 0:
        return cursor == 0 ? null : NeighborSwap(row, cursor - 1);
      case 1:
        if (row[cursor] <= row[cursor + 1]) return null;
        final next = row.toList();
        next[cursor] = row[cursor + 1];
        next[cursor + 1] = row[cursor];
        return NeighborSwap(List.unmodifiable(next), cursor);
      case 2:
        return cursor == row.length - 2 ? null : NeighborSwap(row, cursor + 1);
      default:
        return null;
    }
  }
}

const neighborBoards = [
  NeighborSwap([2, 3, 1]),
  NeighborSwap([3, 1, 4, 2]),
  NeighborSwap([4, 2, 5, 1, 3]),
];

final class TwoEnds extends WorkshopBoard {
  const TwoEnds(this.tube, this.feed, this.goal, [this.index = 0]);

  final List<int> tube, feed, goal;
  final int index;
  @override
  int get actionCount => 2;
  @override
  bool get won =>
      index == feed.length && tube.indexed.every((e) => e.$2 == goal[e.$1]);
  @override
  Object get position => (index, tube.join(','));

  @override
  TwoEnds? play(int action) {
    if (!_valid(action, 2) || index == feed.length) return null;
    final value = feed[index];
    final next = action == 0
        ? [value, ...tube.take(tube.length - 1)]
        : [...tube.skip(1), value];
    return TwoEnds(List.unmodifiable(next), feed, goal, index + 1);
  }
}

const twoEndsBoards = [
  TwoEnds([1, 2, 3], [4, 5], [1, 2, 5]),
  TwoEnds([2, 1, 2, 3], [4, 1, 3, 5], [5, 1, 2, 3]),
  TwoEnds([1, 4, 2, 3, 1], [2, 5, 4, 3, 5, 1], [1, 4, 2, 3, 5]),
];

final class TwoCriteria extends WorkshopBoard {
  const TwoCriteria(this.cards, [this.order = const []]);

  final List<(int, int)> cards;
  final List<int> order;

  int compare(int a, int b) {
    final (first, second) = cards[a];
    final (otherFirst, otherSecond) = cards[b];
    return first == otherFirst
        ? second.compareTo(otherSecond)
        : first.compareTo(otherFirst);
  }

  @override
  int get actionCount => cards.length;
  @override
  bool get won => order.length == cards.length;
  @override
  Object get position => order.join(',');

  @override
  TwoCriteria? play(int action) {
    if (!_valid(action, cards.length) || order.contains(action)) return null;
    if (cards.indexed.any(
      (e) => !order.contains(e.$1) && compare(e.$1, action) < 0,
    )) {
      return null;
    }
    return TwoCriteria(cards, List.unmodifiable([...order, action]));
  }
}

const criteriaBoards = [
  TwoCriteria([(2, 1), (1, 2), (1, 1)]),
  TwoCriteria([(3, 1), (2, 3), (2, 1), (1, 4), (2, 1)]),
  TwoCriteria([(2, 2), (1, 4), (2, 1), (3, 2), (1, 2), (2, 1), (1, 3)]),
];

final class Intersections extends WorkshopBoard {
  const Intersections(this.zones, this.items, [this.index = 0]);

  final int zones;
  // The least significant bits indicate membership of A, B and C.
  final List<int> items;
  final int index;

  @override
  int get actionCount => 1 << zones;
  @override
  bool get won => index == items.length;
  @override
  Object get position => index;

  @override
  Intersections? play(int action) {
    if (won || action != items[index]) return null;
    return Intersections(zones, items, index + 1);
  }

  String label(int mask) => [
    for (var i = 0; i < zones; i++)
      if (mask & (1 << i) != 0) _letter(i),
  ].join(' + ');
}

const intersectionBoards = [
  Intersections(2, [1, 3, 0, 2]),
  Intersections(3, [5, 3, 4, 2, 6]),
  Intersections(3, [7, 0, 6, 1, 5, 4, 3, 2]),
];

final class Seating extends WorkshopBoard {
  const Seating(this.count, this.links, [this.order = const [0]]);

  final int count;
  final List<(int, int)> links;
  final List<int> order;

  bool compatible(int a, int b) => links.contains(a < b ? (a, b) : (b, a));

  @override
  int get actionCount => count;
  @override
  bool get won => order.length == count;
  @override
  Object get position => order.join(',');

  @override
  Seating? play(int action) {
    if (!_valid(action, count) ||
        order.contains(action) ||
        !compatible(order.last, action)) {
      return null;
    }
    if (order.length == count - 1 && !compatible(action, 0)) return null;
    return Seating(count, links, List.unmodifiable([...order, action]));
  }
}

const seatingBoards = [
  Seating(4, [(0, 2), (1, 2), (1, 3), (0, 3)]),
  Seating(5, [(0, 3), (1, 3), (1, 4), (2, 4), (0, 2), (0, 1)]),
  Seating(6, [(0, 4), (2, 4), (2, 5), (1, 5), (1, 3), (0, 3), (3, 4), (1, 4)]),
];

import '../card_layout/model.dart';
import '../diogen/logic_model.dart';

enum PokerRegionHand {
  highCard,
  pair,
  twoPair,
  three,
  straight,
  flush,
  fullHouse,
  four,
  straightFlush,
  royalFlush;

  static PokerRegionHand strongest(List<LayoutCard> cards) {
    if (cards.length != 5) {
      throw ArgumentError.value(cards.length, 'cards', 'Expected five cards');
    }
    final matches = CardLayoutBoard.matchesHand;
    if (matches(LayoutHand.royalFlush, cards)) return royalFlush;
    if (matches(LayoutHand.straightFlush, cards)) return straightFlush;
    if (matches(LayoutHand.four, cards) || matches(LayoutHand.aces, cards)) {
      return four;
    }
    if (matches(LayoutHand.fullHouse, cards)) return fullHouse;
    if (matches(LayoutHand.flush, cards)) return flush;
    if (matches(LayoutHand.straight, cards)) return straight;
    if (matches(LayoutHand.three, cards)) return three;
    if (matches(LayoutHand.pair, cards)) return pair;
    if (cards.map((card) => card.rank).toSet().length == 3) return twoPair;
    return highCard;
  }
}

class PokerDividerDeal {
  PokerDividerDeal({
    required this.width,
    required this.height,
    required this.cards,
    required this.targets,
  }) : layout = LogicLayout.square(width, height) {
    if (cards.length != width * height ||
        cards.length != targets.length * 5 ||
        cards.toSet().length != cards.length ||
        cards.any(
          (card) =>
              card.rank < 2 || card.rank > 14 || card.suit < 1 || card.suit > 4,
        )) {
      throw ArgumentError('Invalid Poker Divider cards');
    }
  }

  final int width;
  final int height;
  final List<LayoutCard> cards;
  final List<PokerRegionHand> targets;
  final LogicLayout layout;

  Iterable<int> neighbors(int cell) => layout.neighbors(cell);

  bool connected(Set<int> cells) {
    if (cells.isEmpty || cells.any((c) => c < 0 || c >= cards.length)) {
      return false;
    }
    final seen = {cells.first};
    final queue = [cells.first];
    while (queue.isNotEmpty) {
      for (final next in neighbors(queue.removeLast())) {
        if (cells.contains(next) && seen.add(next)) queue.add(next);
      }
    }
    return seen.length == cells.length;
  }

  PokerRegionHand? classify(Set<int> cells) =>
      cells.length == 5 && connected(cells)
      ? PokerRegionHand.strongest([for (final cell in cells) cards[cell]])
      : null;

  bool solved(List<int> regionIds) {
    if (regionIds.length != cards.length || regionIds.any((id) => id < 0)) {
      return false;
    }
    final regions = <int, Set<int>>{};
    for (final (cell, region) in regionIds.indexed) {
      (regions[region] ??= {}).add(cell);
    }
    if (regions.length != targets.length) return false;
    final remaining = [...targets];
    return regions.values.every((cells) => remaining.remove(classify(cells)));
  }
}

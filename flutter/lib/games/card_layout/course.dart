import 'model.dart';

class CardLayoutLevel {
  const CardLayoutLevel(this.puzzle, this.solution);
  final CardLayoutPuzzle puzzle;
  final Map<int, int> solution;
}

final cardLayoutCourse = {
  for (final mode in CardLayoutMode.values)
    if (mode != CardLayoutMode.snake)
      mode: List<CardLayoutLevel>.unmodifiable([
        CardLayoutLevel(CardLayoutPuzzle.forMode(mode), switch (mode) {
          CardLayoutMode.snake => throw ArgumentError.value(mode, 'mode'),
          CardLayoutMode.patience => {
            for (var row = 0; row < 5; row++)
              for (var col = 0; col < 5; col++)
                if (row != col) row * 5 + col: row * 4 + ((col - row) % 5) - 1,
          },
          CardLayoutMode.neighbors => const {0: 0, 1: 1, 3: 2, 5: 3},
          CardLayoutMode.poker => const {
            0: 0,
            1: 1,
            5: 2,
            6: 3,
            7: 4,
            8: 5,
            9: 6,
          },
        }),
        for (var stage = 1; stage < 10; stage++)
          switch (mode) {
            CardLayoutMode.patience => _patience(stage),
            CardLayoutMode.neighbors => _neighbors(stage),
            CardLayoutMode.poker => stage == 9 ? _fullPoker() : _poker(stage),
            CardLayoutMode.snake => throw ArgumentError.value(mode, 'mode'),
          },
      ]),
};

CardLayoutLevel _patience(int stage) {
  const rowOrders = [
    [0, 2, 1, 3, 4],
    [2, 0, 1, 4, 3],
    [0, 3, 4, 1, 2],
    [2, 3, 0, 4, 1],
    [1, 4, 3, 0, 2],
    [2, 4, 0, 1, 3],
    [3, 4, 1, 2, 0],
    [3, 0, 4, 2, 1],
    [4, 2, 0, 3, 1],
  ];
  final orders = rowOrders[stage - 1];
  final cards = <int, LayoutCard>{};
  for (var y = 0; y < 5; y++) {
    for (var x = 0; x < 5; x++) {
      final symbol = (x - orders[y]) % 5;
      if (symbol != 0) {
        cards[y * 5 + x] = (rank: 11 + (symbol - 1 + stage) % 4, suit: 0);
      }
    }
  }
  final deck = [
    for (var i = 0; i < 5; i++)
      for (var rank = 11; rank <= 14; rank++) (rank: rank, suit: 0),
  ];
  final next = {for (var rank = 11; rank <= 14; rank++) rank: rank - 11};
  final solution = <int, int>{};
  for (final entry in cards.entries) {
    final rank = entry.value.rank;
    solution[entry.key] = next[rank]!;
    next[rank] = next[rank]! + 4;
  }
  final open = cards.keys.toSet();
  final sample = CardLayoutPuzzle(CardLayoutMode.patience, 5, 5, deck, open);
  final hidden = (stage - 1) ~/ 3;
  return CardLayoutLevel(
    CardLayoutPuzzle(
      CardLayoutMode.patience,
      5,
      5,
      deck,
      open,
      counts: {
        for (var i = 0; i < 25; i++)
          if (!open.contains(i))
            i: sample.neighbors(i).where(open.contains).length,
      },
      visibleRows: [
        for (var y = 0; y < 5; y++)
          if (y < hidden)
            0
          else
            cards.entries.firstWhere((e) => e.key ~/ 5 == y).value.rank,
      ],
      visibleColumns: [
        for (var x = 0; x < 5; x++)
          if (x >= 5 - hidden)
            0
          else
            cards.entries.firstWhere((e) => e.key % 5 == x).value.rank,
      ],
    ),
    solution,
  );
}

CardLayoutLevel _neighbors(int stage) {
  final width = 4 + (stage - 1) ~/ 3;
  final suits = [1, 2, 3, 4];
  final cards = <int, LayoutCard>{
    for (var x = 0; x < width; x++)
      x + (x + stage) % 2 * width: (
        rank: 2 + (x + stage) % 3 * 3,
        suit: suits[(x + stage) % 4],
      ),
  };
  final deck = [...cards.values, (rank: 10, suit: 1)];
  return CardLayoutLevel(
    CardLayoutPuzzle(
      CardLayoutMode.neighbors,
      width,
      2,
      deck,
      cards.keys.toSet(),
      suitClues: {cards.keys.first: cards.values.first.suit},
      rankClues: {cards.keys.last: cards.values.last.rank},
      rowRanks: [
        for (var y = 0; y < 2; y++)
          cards.entries
              .where((e) => e.key ~/ width == y)
              .map((e) => e.value.rank)
              .toSet()
              .toList(),
      ],
      columnSuits: [
        for (var x = 0; x < width; x++)
          [cards.entries.firstWhere((e) => e.key % width == x).value.suit],
      ],
    ),
    {for (final (i, cell) in cards.keys.indexed) cell: i},
  );
}

CardLayoutLevel _poker(int stage) {
  final hands = [
    const [LayoutHand.pair, LayoutHand.straight],
    const [LayoutHand.pair, LayoutHand.flush],
    const [LayoutHand.three, LayoutHand.straight],
    const [LayoutHand.three, LayoutHand.flush, LayoutHand.pair],
    const [LayoutHand.fullHouse, LayoutHand.straight],
    const [LayoutHand.fullHouse, LayoutHand.flush, LayoutHand.pair],
    const [LayoutHand.straightFlush, LayoutHand.three, LayoutHand.pair],
    const [LayoutHand.straight, LayoutHand.fullHouse, LayoutHand.pair],
  ][stage - 1];
  final deck = <LayoutCard>[];
  final solution = <int, int>{};
  for (final (row, hand) in hands.indexed) {
    final offset = (stage + row * 3) % 9;
    final cards = [
      for (var r = 0; r < 9; r++)
        for (var s = 0; s < 4; s++)
          _pokerHand(hand, 2 + (offset + r) % 9, 1 + (row + s) % 4),
    ].firstWhere((hand) => !hand.any(deck.contains));
    for (final (col, card) in cards.indexed) {
      solution[row * 5 + col] = deck.length;
      deck.add(card);
    }
  }
  final spare = (stage - 1) ~/ 3 + 1;
  deck.addAll(
    [
      for (var rank = 2; rank <= 14; rank++)
        for (var suit = 1; suit <= 4; suit++)
          if (!deck.contains((rank: rank, suit: suit)))
            (rank: rank, suit: suit),
    ].skip((stage * 3) % 12).take(spare),
  );
  // Deterministic permutation: the tray is not ordered by the target hands.
  final order = [
    for (var i = 0; i < deck.length; i += 2) i,
    for (
      var i = deck.length.isEven ? deck.length - 1 : deck.length - 2;
      i > 0;
      i -= 2
    )
      i,
  ];
  return CardLayoutLevel(
    CardLayoutPuzzle(
      CardLayoutMode.poker,
      5,
      hands.length,
      [for (final i in order) deck[i]],
      solution.keys.toSet(),
      hands: hands,
    ),
    solution.map((cell, index) => MapEntry(cell, order.indexOf(index))),
  );
}

List<LayoutCard> _pokerHand(LayoutHand hand, int rank, int suit) {
  int rotate(int offset) => (suit - 1 + offset) % 4 + 1;
  return switch (hand) {
    LayoutHand.pair => [
      for (var i = 0; i < 2; i++) (rank: rank, suit: rotate(i)),
    ],
    LayoutHand.three => [
      for (var i = 0; i < 3; i++) (rank: rank, suit: rotate(i)),
    ],
    LayoutHand.straight => [
      for (var i = 0; i < 5; i++) (rank: rank + i, suit: rotate(i)),
    ],
    LayoutHand.flush => [
      for (final r in [2, 5, 8, 11, 14]) (rank: r, suit: suit),
    ],
    LayoutHand.fullHouse => [
      for (var i = 0; i < 3; i++) (rank: rank, suit: rotate(i)),
      for (var i = 0; i < 2; i++) (rank: rank + 1, suit: rotate(i)),
    ],
    LayoutHand.four ||
    LayoutHand.aces ||
    LayoutHand.royalFlush => throw ArgumentError.value(hand, 'hand'),
    LayoutHand.straightFlush => [
      for (var i = 0; i < 5; i++) (rank: rank + i, suit: suit),
    ],
  };
}

/// Authored 5×7 layout. The first two columns share cards with the row
/// combinations. The lesson deals remain in slots 1–9.
CardLayoutLevel _fullPoker() {
  const rows = [
    [(11, 4), (11, 2), (11, 1), (11, 3), (6, 2)],
    [(10, 4), (10, 2), (12, 1), (12, 2), (12, 3)],
    [(12, 4), (7, 2), (7, 3), (8, 3), (9, 2)],
    [(13, 4), (8, 2), (9, 3), (13, 1), (13, 2)],
    [(14, 4), (14, 2), (14, 1), (14, 3), (6, 3)],
    [(6, 1), (7, 1), (8, 1), (9, 1), (10, 1)],
    [(6, 4), (7, 4), (8, 4), (9, 4), (10, 3)],
  ];
  const ranks = [6, 7, 8, 9, 10, 11, 12, 13, 14];
  final deck = [
    for (final suit in [1, 2, 3, 4])
      for (final rank in ranks) (rank: rank, suit: suit),
  ];
  final solution = {
    for (final (row, cards) in rows.indexed)
      for (final (column, card) in cards.indexed)
        row * 5 + column: deck.indexOf((rank: card.$1, suit: card.$2)),
  };
  return CardLayoutLevel(
    CardLayoutPuzzle(
      CardLayoutMode.poker,
      5,
      7,
      deck,
      solution.keys.toSet(),
      hands: const [
        LayoutHand.four,
        LayoutHand.fullHouse,
        LayoutHand.pair,
        LayoutHand.three,
        LayoutHand.aces,
        LayoutHand.straightFlush,
        LayoutHand.straight,
      ],
      handColumns: const [
        (column: 0, length: 5, hand: LayoutHand.royalFlush),
        (column: 1, length: 5, hand: LayoutHand.flush),
      ],
      rankClues: const {3: 11, 18: 13, 32: 8},
      suitClues: const {3: 3, 7: 1, 32: 4},
    ),
    Map.unmodifiable(solution),
  );
}

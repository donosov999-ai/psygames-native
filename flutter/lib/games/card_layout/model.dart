enum CardLayoutMode { patience, neighbors, poker, snake }

String cardLayoutLevelKey(CardLayoutMode mode) =>
    mode == CardLayoutMode.patience
    ? 'card_layout'
    : 'card_layout_${mode.name}';

enum LayoutHand {
  pair,
  three,
  straight,
  flush,
  fullHouse,
  four,
  aces,
  straightFlush,
  royalFlush,
}

typedef LayoutHandLine = ({int column, int length, LayoutHand hand});

typedef LayoutCard = ({int rank, int suit});

class CardLayoutPuzzle {
  const CardLayoutPuzzle(
    this.mode,
    this.width,
    this.height,
    this.deck,
    this.open, {
    this.visibleRows = const [],
    this.visibleColumns = const [],
    this.counts = const {},
    this.suitClues = const {},
    this.rankClues = const {},
    this.rowRanks = const [],
    this.columnSuits = const [],
    this.hands = const [LayoutHand.pair, LayoutHand.straight],
    this.handColumns = const [],
  });

  final CardLayoutMode mode;
  final int width;
  final int height;
  final List<LayoutCard> deck;
  final Set<int> open;
  final List<int> visibleRows;
  final List<int> visibleColumns;
  final Map<int, int> counts;
  final Map<int, int> suitClues;
  final Map<int, int> rankClues;
  final List<List<int>> rowRanks;
  final List<List<int>> columnSuits;
  final List<LayoutHand> hands;
  final List<LayoutHandLine> handColumns;

  bool get fullPoker => mode == CardLayoutMode.poker && deck.length == 36;

  static CardLayoutPuzzle forMode(CardLayoutMode mode) => switch (mode) {
    CardLayoutMode.patience => CardLayoutPuzzle(
      mode,
      5,
      5,
      [
        for (var row = 0; row < 5; row++)
          for (var rank = 11; rank <= 14; rank++) (rank: rank, suit: 0),
      ],
      {
        for (var i = 0; i < 25; i++)
          if (i ~/ 5 != i % 5) i,
      },
      visibleRows: [11, 14, 13, 12, 11],
      visibleColumns: [14, 11, 12, 13, 14],
      counts: {0: 2, 6: 6, 12: 6, 18: 6, 24: 2},
    ),
    CardLayoutMode.neighbors => const CardLayoutPuzzle(
      CardLayoutMode.neighbors,
      3,
      2,
      [
        (rank: 2, suit: 1),
        (rank: 5, suit: 2),
        (rank: 8, suit: 3),
        (rank: 2, suit: 4),
        (rank: 3, suit: 4),
      ],
      {0, 1, 3, 5},
      suitClues: {5: 4},
      rowRanks: [
        [2, 5],
        [8, 2],
      ],
      columnSuits: [
        [1, 3],
        [2],
        [4],
      ],
      rankClues: {3: 8},
    ),
    CardLayoutMode.poker => const CardLayoutPuzzle(
      CardLayoutMode.poker,
      5,
      2,
      [
        (rank: 8, suit: 1),
        (rank: 8, suit: 2),
        (rank: 6, suit: 2),
        (rank: 7, suit: 3),
        (rank: 8, suit: 4),
        (rank: 9, suit: 1),
        (rank: 10, suit: 2),
        (rank: 13, suit: 3),
      ],
      {0, 1, 5, 6, 7, 8, 9},
    ),
    CardLayoutMode.snake => throw ArgumentError.value(mode, 'mode'),
  };

  Iterable<int> neighbors(int index) sync* {
    final x = index % width;
    final y = index ~/ width;
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        if (dx == 0 && dy == 0) continue;
        final nx = x + dx;
        final ny = y + dy;
        if (nx >= 0 && nx < width && ny >= 0 && ny < height) {
          yield ny * width + nx;
        }
      }
    }
  }
}

class CardLayoutBoard {
  const CardLayoutBoard(this.puzzle, [this.placed = const {}]);

  final CardLayoutPuzzle puzzle;
  final Map<int, int> placed;

  LayoutCard? cardAt(int index) {
    final card = placed[index];
    return card == null ? null : puzzle.deck[card];
  }

  CardLayoutBoard? put(int cell, int card) {
    if (!puzzle.open.contains(cell) ||
        card < 0 ||
        card >= puzzle.deck.length ||
        placed.containsValue(card)) {
      return null;
    }
    return CardLayoutBoard(puzzle, Map.unmodifiable({...placed, cell: card}));
  }

  CardLayoutBoard remove(int cell) =>
      CardLayoutBoard(puzzle, Map.unmodifiable({...placed}..remove(cell)));

  List<LayoutCard> _row(int row) => [
    for (var x = 0; x < puzzle.width; x++) ?cardAt(row * puzzle.width + x),
  ];

  List<LayoutCard> _column(int col) => [
    for (var y = 0; y < puzzle.height; y++) ?cardAt(y * puzzle.width + col),
  ];

  bool get solved {
    if (placed.length != puzzle.open.length) return false;
    return switch (puzzle.mode) {
      CardLayoutMode.snake => false,
      CardLayoutMode.patience =>
        _checkVisible(puzzle.visibleRows, _row) &&
            _checkVisible(puzzle.visibleColumns, _column) &&
            puzzle.counts.entries.every(
              (entry) =>
                  puzzle
                      .neighbors(entry.key)
                      .where(placed.containsKey)
                      .length ==
                  entry.value,
            ),
      CardLayoutMode.neighbors => puzzle.open.every((cell) {
        final card = cardAt(cell)!;
        final pinnedSuit = puzzle.suitClues[cell];
        final pinnedRank = puzzle.rankClues[cell];
        return puzzle.rowRanks[cell ~/ puzzle.width].contains(card.rank) &&
            puzzle.columnSuits[cell % puzzle.width].contains(card.suit) &&
            (pinnedSuit == null || card.suit == pinnedSuit) &&
            (pinnedRank == null || card.rank == pinnedRank) &&
            puzzle.neighbors(cell).where(puzzle.open.contains).every((
              neighbor,
            ) {
              final other = cardAt(neighbor)!;
              return other.suit != card.suit &&
                  (other.rank - card.rank).abs() >= 3;
            });
      }),
      CardLayoutMode.poker =>
        puzzle.hands.indexed.every(
              (item) => matchesHand(
                item.$2,
                _row(item.$1),
                shortDeck: puzzle.fullPoker,
              ),
            ) &&
            puzzle.handColumns.every(
              (line) => matchesHand(
                line.hand,
                _column(line.column).take(line.length).toList(),
                shortDeck: puzzle.fullPoker,
              ),
            ) &&
            (!puzzle.fullPoker || _fullPokerRules),
    };
  }

  bool get _fullPokerRules =>
      puzzle.deck.toSet().length == 36 &&
      placed.values.toSet().length == 35 &&
      puzzle.rankClues.entries.every(
        (clue) => cardAt(clue.key)?.rank == clue.value,
      ) &&
      puzzle.suitClues.entries.every(
        (clue) => cardAt(clue.key)?.suit == clue.value,
      );

  bool _checkVisible(List<int> visible, List<LayoutCard> Function(int) line) =>
      visible.indexed.every((entry) {
        final ranks = line(entry.$1).map((card) => card.rank).toList();
        return ranks.length == 4 &&
            (entry.$2 == 0 || ranks.first == entry.$2) &&
            ranks.toSet().containsAll([11, 12, 13, 14]);
      });

  static bool matchesHand(
    LayoutHand hand,
    List<LayoutCard> cards, {
    bool shortDeck = false,
  }) {
    final counts = <int, int>{};
    for (final card in cards) {
      counts.update(card.rank, (value) => value + 1, ifAbsent: () => 1);
    }
    final ranks = counts.keys.toList()..sort();
    final straight =
        ranks.length == 5 &&
        (ranks.last - ranks.first == 4 ||
            ranks.join(',') == (shortDeck ? '6,7,8,9,14' : '2,3,4,5,14'));
    final flush =
        cards.length == 5 &&
        cards.every((card) => card.suit == cards.first.suit);
    return switch (hand) {
      LayoutHand.pair =>
        counts.values.where((count) => count == 2).length == 1 &&
            counts.values.every((count) => count <= 2),
      LayoutHand.three =>
        counts.values.where((count) => count == 3).length == 1 &&
            counts.values.every((count) => count == 1 || count == 3),
      LayoutHand.straight => straight,
      LayoutHand.flush => flush,
      LayoutHand.fullHouse =>
        cards.length == 5 && counts.containsValue(2) && counts.containsValue(3),
      LayoutHand.four => counts.entries.any(
        (entry) => entry.key != 14 && entry.value == 4,
      ),
      LayoutHand.aces => counts[14] == 4,
      LayoutHand.straightFlush => straight && flush,
      LayoutHand.royalFlush => flush && ranks.join(',') == '10,11,12,13,14',
    };
  }
}

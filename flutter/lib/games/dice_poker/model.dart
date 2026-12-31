import '../diogen/logic_model.dart';

enum DiceHand {
  distinct('1'),
  pair('2'),
  twoPair('2+2'),
  three('3'),
  fullHouse('3+2'),
  four('4'),
  five('5'),
  straight('S');

  const DiceHand(this.label);
  final String label;

  static DiceHand of(List<int> values) {
    final count = <int, int>{};
    for (final value in values) {
      count.update(value, (n) => n + 1, ifAbsent: () => 1);
    }
    final groups = count.values.toList()..sort();
    return switch (groups) {
      [5] => five,
      [1, 4] => four,
      [2, 3] => fullHouse,
      [1, 1, 3] => three,
      [1, 2, 2] => twoPair,
      [1, 1, 1, 2] => pair,
      [1, 1, 1, 1, 1] =>
        !count.containsKey(1) || !count.containsKey(6) ? straight : distinct,
      _ => throw ArgumentError.value(values, 'values', 'Expected five dice'),
    };
  }
}

typedef DiceLineClue = ({int? sum, DiceHand? hand});

class DicePokerPuzzle extends LogicPuzzle {
  DicePokerPuzzle({
    required super.solution,
    required String blanks,
    required List<DiceLineClue> lineClues,
  }) : super(
         layout: LogicLayout.square(5, 5),
         domain: const [1, 2, 3, 4, 5, 6],
         authoredBlanks: blanks,
         clues: [
           for (final (i, clue) in lineClues.indexed) ...[
             if (clue.sum case final sum?)
               LogicClue(
                 lines[i],
                 '$sum',
                 LogicClueKind.edge,
                 direction: directions[i],
               ),
             if (clue.hand case final hand?)
               LogicClue(
                 lines[i],
                 hand.label,
                 LogicClueKind.edge,
                 end: true,
                 direction: directions[i],
               ),
           ],
         ],
         rules: [
           for (final (i, clue) in lineClues.indexed)
             if (clue.sum != null || clue.hand != null)
               LogicRule.finalValues(
                 lines[i],
                 (values) =>
                     (clue.sum == null ||
                         values.reduce((a, b) => a + b) == clue.sum) &&
                     (clue.hand == null || DiceHand.of(values) == clue.hand),
               ),
         ],
       );

  static const lines = [
    [0, 1, 2, 3, 4],
    [5, 6, 7, 8, 9],
    [10, 11, 12, 13, 14],
    [15, 16, 17, 18, 19],
    [20, 21, 22, 23, 24],
    [0, 5, 10, 15, 20],
    [1, 6, 11, 16, 21],
    [2, 7, 12, 17, 22],
    [3, 8, 13, 18, 23],
    [4, 9, 14, 19, 24],
    [0, 6, 12, 18, 24],
    [4, 8, 12, 16, 20],
  ];

  static final directions = [
    for (var i = 0; i < 5; i++) (x: 1, y: 0),
    for (var i = 0; i < 5; i++) (x: 0, y: 1),
    (x: 1, y: 1),
    (x: -1, y: 1),
  ];
}

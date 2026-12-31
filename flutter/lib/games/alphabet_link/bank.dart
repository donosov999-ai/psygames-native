import '../dots_connect/model.dart';

const _inks = ['#BD3444', '#2763BD', '#337E53', '#7A4CC0'];

/// Every field has a known witness. The player may use any disjoint paths
/// through orthogonal neighbours between the same terminal pairs.
final alphabetLinkBanks = {
  'en': _bank(['A', 'B', 'C', 'D']),
  'ru': _bank(['А', 'Б', 'В', 'Г']),
};

List<DotsLevel> _bank(List<String> letters) {
  const fields = [
    (
      3,
      [
        [Cell(0, 0), Cell(0, 1), Cell(0, 2)],
        [Cell(2, 0), Cell(2, 1), Cell(2, 2)],
      ],
    ),
    (
      4,
      [
        [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(2, 1)],
        [Cell(0, 3), Cell(1, 3), Cell(1, 2), Cell(1, 1)],
      ],
    ),
    (
      4,
      [
        [Cell(0, 0), Cell(1, 0), Cell(1, 1), Cell(0, 1)],
        [Cell(0, 2), Cell(1, 2), Cell(2, 2), Cell(2, 1)],
        [Cell(3, 0), Cell(3, 1), Cell(3, 2), Cell(3, 3)],
      ],
    ),
    (
      5,
      [
        [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0)],
        [Cell(0, 1), Cell(0, 2), Cell(0, 3), Cell(1, 3), Cell(2, 3)],
        [Cell(1, 1), Cell(2, 1), Cell(2, 2), Cell(3, 2), Cell(4, 2)],
        [Cell(1, 4), Cell(2, 4), Cell(3, 4), Cell(4, 4)],
      ],
    ),
    (
      5,
      [
        [Cell(0, 0), Cell(1, 0), Cell(1, 1), Cell(1, 2), Cell(0, 2)],
        [Cell(0, 4), Cell(1, 4), Cell(2, 4), Cell(2, 3), Cell(2, 2)],
        [Cell(2, 0), Cell(3, 0), Cell(4, 0), Cell(4, 1), Cell(4, 2)],
        [Cell(2, 1), Cell(3, 1), Cell(3, 2), Cell(3, 3), Cell(4, 3)],
      ],
    ),
  ];

  return [
    for (final (index, (size, paths)) in fields.indexed)
      DotsLevel(
        level: index + 1,
        size: size,
        pairs: [
          for (final (i, path) in paths.indexed)
            DotsPair(
              id: '$i',
              color: _inks[i],
              symbol: letters[i],
              ends: [path.first, path.last],
            ),
        ],
        walls: const {},
        gates: const {},
        solution: {for (final (i, path) in paths.indexed) '$i': path},
      ),
  ];
}

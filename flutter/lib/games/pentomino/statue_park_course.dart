import 'model.dart';
import 'partition.dart';
import 'statue_park.dart';

const _corner = [Cell(0, 0), Cell(1, 0), Cell(0, 1)];
const _three = [Cell(0, 0), Cell(1, 0), Cell(2, 0)];
const _two = [Cell(0, 0), Cell(1, 0)];
const _one = [Cell(0, 0)];
const _square = [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1)];
const _tetraT = [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1)];

Piece _shape(String type) => switch (type) {
  'A' => _corner,
  'D' => _two,
  'J' => _three,
  'M' => _one,
  'O' => _square,
  'Q' => _tetraT,
  _ => pentominoShapes[type]!,
};

class StatueParkLevel {
  const StatueParkLevel(this.puzzle, this.sections, this.pieces);

  final StatueParkPuzzle puzzle;
  final List<Set<Cell>> sections;
  final List<StatuePiece> pieces;
}

StatueParkLevel _authored(
  int width,
  int height,
  List<String> names,
  List<Set<Cell>> sections,
  List<List<Set<Cell>>> layouts, {
  required Set<Cell> black,
  required Set<Cell> white,
  bool quad = false,
}) {
  final occupied = {
    for (final bank in layouts)
      for (final part in bank) ...part,
  };
  final seams = <StatueSeam>[];
  void seam(Cell a, Cell b) => seams.add((
    first: a,
    second: b,
    equal: occupied.contains(a) == occupied.contains(b),
  ));
  if (quad) {
    for (var y = 0; y < height; y++) {
      seam(Cell(width ~/ 2 - 1, y), Cell(width ~/ 2, y));
      seam(Cell(width - 1, y), Cell(0, y));
    }
    for (var x = 0; x < width; x++) {
      seam(Cell(x, height ~/ 2 - 1), Cell(x, height ~/ 2));
      seam(Cell(x, height - 1), Cell(x, 0));
    }
  }
  return StatueParkLevel(
    StatueParkPuzzle(
      width: width,
      height: height,
      banks: [for (final name in names) name.split('').map(_shape).toList()],
      blackCircles: black,
      whiteCircles: white,
      quadrants: quad ? sections : null,
      seams: seams,
    ),
    sections,
    [
      for (final (index, bank) in layouts.indexed)
        for (final (slot, cells) in bank.indexed)
          (section: index, slot: slot, cells: cells),
    ],
  );
}

List<Set<Cell>> _quad(int w, int h) => [
  for (var i = 0; i < 4; i++)
    {
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++) Cell(x + i % 2 * w, y + i ~/ 2 * h),
    },
];

final doubleStatueParkCourse = List<StatueParkLevel>.unmodifiable([
  _authored(
    4,
    3,
    ['U', 'P'],
    [
      {
        const Cell(0, 0),
        const Cell(0, 1),
        const Cell(0, 2),
        const Cell(1, 0),
        const Cell(1, 1),
        const Cell(1, 2),
      },
      {
        const Cell(2, 0),
        const Cell(2, 1),
        const Cell(2, 2),
        const Cell(3, 0),
        const Cell(3, 1),
        const Cell(3, 2),
      },
    ],
    [
      [
        {
          const Cell(0, 0),
          const Cell(0, 2),
          const Cell(1, 0),
          const Cell(1, 1),
          const Cell(1, 2),
        },
      ],
      [
        {
          const Cell(2, 0),
          const Cell(2, 1),
          const Cell(2, 2),
          const Cell(3, 1),
          const Cell(3, 2),
        },
      ],
    ],
    black: {const Cell(0, 0), const Cell(2, 1)},
    white: {const Cell(0, 1), const Cell(3, 0)},
  ),
  _authored(
    5,
    3,
    ['UJ', 'L'],
    [
      {
        const Cell(0, 0),
        const Cell(0, 1),
        const Cell(0, 2),
        const Cell(1, 2),
        const Cell(2, 1),
        const Cell(2, 2),
        const Cell(3, 2),
        const Cell(4, 1),
        const Cell(4, 2),
      },
      {
        const Cell(1, 0),
        const Cell(1, 1),
        const Cell(2, 0),
        const Cell(3, 0),
        const Cell(3, 1),
        const Cell(4, 0),
      },
    ],
    [
      [
        {
          const Cell(2, 1),
          const Cell(2, 2),
          const Cell(3, 2),
          const Cell(4, 1),
          const Cell(4, 2),
        },
        {const Cell(0, 0), const Cell(0, 1), const Cell(0, 2)},
      ],
      [
        {
          const Cell(1, 0),
          const Cell(1, 1),
          const Cell(2, 0),
          const Cell(3, 0),
          const Cell(4, 0),
        },
      ],
    ],
    black: {const Cell(0, 0), const Cell(2, 1), const Cell(3, 0)},
    white: {const Cell(1, 2)},
  ),
  _authored(
    6,
    3,
    ['LJ', 'PA'],
    [
      {
        const Cell(0, 0),
        const Cell(1, 0),
        const Cell(2, 0),
        const Cell(3, 0),
        const Cell(3, 1),
        const Cell(4, 0),
        const Cell(5, 0),
        const Cell(5, 1),
        const Cell(5, 2),
      },
      {
        const Cell(0, 1),
        const Cell(0, 2),
        const Cell(1, 1),
        const Cell(1, 2),
        const Cell(2, 1),
        const Cell(2, 2),
        const Cell(3, 2),
        const Cell(4, 1),
        const Cell(4, 2),
      },
    ],
    [
      [
        {
          const Cell(0, 0),
          const Cell(1, 0),
          const Cell(2, 0),
          const Cell(3, 0),
          const Cell(3, 1),
        },
        {const Cell(5, 0), const Cell(5, 1), const Cell(5, 2)},
      ],
      [
        {
          const Cell(0, 1),
          const Cell(0, 2),
          const Cell(1, 1),
          const Cell(1, 2),
          const Cell(2, 1),
        },
        {const Cell(3, 2), const Cell(4, 1), const Cell(4, 2)},
      ],
    ],
    black: {const Cell(1, 0), const Cell(1, 1), const Cell(5, 0)},
    white: {const Cell(2, 2)},
  ),
]);

final quadStatueParkCourse = List<StatueParkLevel>.unmodifiable([
  _authored(
    4,
    4,
    ['D', 'M', 'A', 'D'],
    _quad(2, 2),
    [
      [
        {const Cell(0, 0), const Cell(0, 1)},
      ],
      [
        {const Cell(2, 0)},
      ],
      [
        {const Cell(0, 2), const Cell(0, 3), const Cell(1, 2)},
      ],
      [
        {const Cell(2, 2), const Cell(2, 3)},
      ],
    ],
    black: {const Cell(0, 2)},
    white: {},
    quad: true,
  ),
  _authored(
    6,
    4,
    ['A', 'O', 'J', 'D'],
    _quad(3, 2),
    [
      [
        {const Cell(0, 0), const Cell(0, 1), const Cell(1, 0)},
      ],
      [
        {
          const Cell(3, 0),
          const Cell(3, 1),
          const Cell(4, 0),
          const Cell(4, 1),
        },
      ],
      [
        {const Cell(0, 2), const Cell(1, 2), const Cell(2, 2)},
      ],
      [
        {const Cell(3, 2), const Cell(3, 3)},
      ],
    ],
    black: {const Cell(0, 0)},
    white: {},
    quad: true,
  ),
  _authored(
    6,
    6,
    ['DM', 'U', 'DM', 'Q'],
    _quad(3, 3),
    [
      [
        {const Cell(0, 0), const Cell(0, 1)},
        {const Cell(2, 0)},
      ],
      [
        {
          const Cell(3, 0),
          const Cell(3, 1),
          const Cell(3, 2),
          const Cell(4, 0),
          const Cell(4, 2),
        },
      ],
      [
        {const Cell(0, 3), const Cell(0, 4)},
        {const Cell(2, 3)},
      ],
      [
        {
          const Cell(4, 4),
          const Cell(5, 3),
          const Cell(5, 4),
          const Cell(5, 5),
        },
      ],
    ],
    black: {const Cell(0, 3), const Cell(5, 5)},
    white: {const Cell(1, 3)},
    quad: true,
  ),
]);

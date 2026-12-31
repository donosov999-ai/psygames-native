import 'garland.dart';
import 'model.dart';
import 'partition.dart';

const _tetrominoes = <String, Piece>{
  'I4': [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0)],
  'L4': [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)],
  'O4': [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1)],
  'T4': [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1)],
};

final garlandCourse = List<GarlandLevel>.unmodifiable([
  GarlandLevel(
    width: 4,
    height: 4,
    printed: {const Cell(2, 1): 5, const Cell(0, 3): 1},
    garland: {const Cell(1, 0): 7, const Cell(0, 2): 5},
    pieces: {
      GarlandSide.penta: [pentominoShapes['W']!],
      GarlandSide.tetra: [_tetrominoes['T4']!],
    },
    needsGarland: GarlandSide.tetra,
    exampleAnchor: const Cell(2, 0),
    solution: {
      GarlandSide.penta: [
        {
          const Cell(0, 1),
          const Cell(0, 2),
          const Cell(1, 2),
          const Cell(1, 3),
          const Cell(2, 3),
        },
      ],
      GarlandSide.tetra: [
        {
          const Cell(0, 2),
          const Cell(1, 1),
          const Cell(1, 2),
          const Cell(1, 3),
        },
      ],
    },
  ),
  GarlandLevel(
    width: 5,
    height: 5,
    printed: {const Cell(2, 0): 7, const Cell(2, 1): 7, const Cell(0, 4): 3},
    garland: {const Cell(0, 1): 5, const Cell(1, 0): 4, const Cell(1, 2): 3},
    pieces: {
      GarlandSide.penta: [pentominoShapes['U']!, pentominoShapes['N']!],
      GarlandSide.tetra: [_tetrominoes['T4']!, _tetrominoes['L4']!],
    },
    needsGarland: GarlandSide.penta,
    exampleAnchor: const Cell(2, 1),
    solution: {
      GarlandSide.penta: [
        {
          const Cell(3, 2),
          const Cell(3, 4),
          const Cell(4, 2),
          const Cell(4, 3),
          const Cell(4, 4),
        },
        {
          const Cell(0, 2),
          const Cell(0, 3),
          const Cell(1, 0),
          const Cell(1, 1),
          const Cell(1, 2),
        },
      ],
      GarlandSide.tetra: [
        {
          const Cell(2, 4),
          const Cell(3, 3),
          const Cell(3, 4),
          const Cell(4, 4),
        },
        {
          const Cell(0, 0),
          const Cell(0, 1),
          const Cell(0, 2),
          const Cell(1, 2),
        },
      ],
    },
  ),
  GarlandLevel(
    width: 6,
    height: 5,
    printed: {
      const Cell(0, 0): 3,
      const Cell(1, 0): 3,
      const Cell(4, 2): 5,
      const Cell(1, 4): 3,
    },
    garland: {
      const Cell(3, 0): 7,
      const Cell(3, 1): 4,
      const Cell(0, 3): 4,
      const Cell(2, 2): 5,
    },
    pieces: {
      GarlandSide.penta: [
        pentominoShapes['U']!,
        pentominoShapes['L']!,
        pentominoShapes['Y']!,
      ],
      GarlandSide.tetra: [
        _tetrominoes['T4']!,
        _tetrominoes['L4']!,
        _tetrominoes['I4']!,
      ],
    },
    needsGarland: GarlandSide.tetra,
    exampleAnchor: const Cell(2, 1),
    solution: {
      GarlandSide.penta: [
        {
          const Cell(3, 0),
          const Cell(3, 1),
          const Cell(4, 1),
          const Cell(5, 0),
          const Cell(5, 1),
        },
        {
          const Cell(0, 1),
          const Cell(0, 2),
          const Cell(0, 3),
          const Cell(0, 4),
          const Cell(1, 1),
        },
        {
          const Cell(2, 4),
          const Cell(3, 4),
          const Cell(4, 3),
          const Cell(4, 4),
          const Cell(5, 4),
        },
      ],
      GarlandSide.tetra: [
        {
          const Cell(0, 2),
          const Cell(1, 2),
          const Cell(1, 3),
          const Cell(2, 2),
        },
        {
          const Cell(3, 4),
          const Cell(4, 4),
          const Cell(5, 3),
          const Cell(5, 4),
        },
        {
          const Cell(2, 0),
          const Cell(3, 0),
          const Cell(4, 0),
          const Cell(5, 0),
        },
      ],
    },
  ),
]);

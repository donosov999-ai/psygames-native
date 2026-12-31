import 'model.dart';
import 'planet_rings.dart';

class NeptuneLevel {
  const NeptuneLevel(this.solution, this.clues, this.shaded);
  final PlanetRings solution;
  final Map<Cell, int> clues;
  final Set<Cell> shaded;

  PlanetRings get start => PlanetRings(solution.sectors);
}

final neptuneCourse = List<NeptuneLevel>.unmodifiable([
  NeptuneLevel(
    PlanetRings(5, offsets: [0, 1, 3]),
    {
      Cell(2, 0): 6,
      Cell(2, 1): 3,
      Cell(3, 0): 2,
      Cell(4, 2): 6,
      Cell(0, 2): 1,
      Cell(3, 1): 3,
    },
    {Cell(3, 0), Cell(4, 0), Cell(1, 1), Cell(4, 1), Cell(0, 2), Cell(2, 2)},
  ),
  NeptuneLevel(
    PlanetRings(6, offsets: [0, 1, 4]),
    {
      Cell(2, 2): 3,
      Cell(0, 1): 12,
      Cell(4, 1): 2,
      Cell(4, 2): 3,
      Cell(5, 0): 2,
      Cell(2, 1): 1,
    },
    {Cell(5, 0), Cell(2, 1), Cell(4, 1), Cell(2, 2), Cell(3, 2), Cell(4, 2)},
  ),
  NeptuneLevel(
    PlanetRings(7, offsets: [0, 1, 5]),
    {
      Cell(5, 0): 1,
      Cell(6, 2): 9,
      Cell(3, 2): 9,
      Cell(3, 0): 9,
      Cell(2, 1): 2,
      Cell(6, 1): 5,
      Cell(4, 1): 5,
    },
    {
      Cell(0, 0),
      Cell(5, 0),
      Cell(0, 1),
      Cell(2, 1),
      Cell(3, 1),
      Cell(0, 2),
      Cell(2, 2),
    },
  ),
]);

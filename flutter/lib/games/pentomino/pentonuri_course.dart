import 'model.dart';
import 'pento_paint_course.dart';
import 'pentonuri.dart';

final pentonuriCourse = List<ShadePartitionLevel>.unmodifiable([
  ShadePartitionLevel(
    PentonuriPuzzle(5, 4, {
      const Cell(0, 1): 'III',
      const Cell(0, 3): 'L',
      const Cell(2, 2): 'I',
      const Cell(2, 3): 'U',
      const Cell(4, 2): 'VI',
    }),
    ['.0...', '.011.', '.0.1.', '0011.'],
  ),
  ShadePartitionLevel(
    PentonuriPuzzle(5, 5, {
      const Cell(0, 0): 'I',
      const Cell(0, 2): 'Y',
      const Cell(1, 2): 'I',
      const Cell(1, 4): 'I',
      const Cell(2, 1): 'W',
      const Cell(3, 3): 'II',
      const Cell(4, 1): 'V',
      const Cell(4, 2): 'V',
    }),
    ['.0...', '200..', '2.001', '22..1', '2.111'],
  ),
  ShadePartitionLevel(
    PentonuriPuzzle(6, 5, {
      const Cell(0, 0): 'I',
      const Cell(1, 1): 'N',
      const Cell(1, 4): 'I',
      const Cell(2, 1): 'I',
      const Cell(3, 0): 'U',
      const Cell(4, 1): 'VII',
      const Cell(5, 2): 'L',
      const Cell(5, 4): 'I',
    }),
    ['.01133', '00.1.3', '0.11.3', '0....3', '22222.'],
  ),
]);

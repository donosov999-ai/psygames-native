import '../diogen/logic_model.dart';

class DominoHitoriPuzzle {
  DominoHitoriPuzzle({required this.side, required List<int> numbers})
    : layout = LogicLayout.square(side, side),
      numbers = List.unmodifiable(numbers) {
    if (side < 2 ||
        numbers.length != side * side ||
        numbers.any((number) => number < 1)) {
      throw ArgumentError('Invalid Domino Hitori board');
    }
  }

  final int side;
  final LogicLayout layout;
  final List<int> numbers;
  late final _lines = [...layout.rows, ...layout.columns];

  bool contains(int cell) => cell >= 0 && cell < numbers.length;

  Set<int> duplicates(Set<int> shaded) {
    final collisions = <int>{};
    for (final line in _lines) {
      final first = <int, int>{};
      for (final cell in line.where((cell) => !shaded.contains(cell))) {
        final number = numbers[cell];
        if (first[number] case final previous?) {
          collisions.add(previous);
          collisions.add(cell);
        } else {
          first[number] = cell;
        }
      }
    }
    return collisions;
  }

  Iterable<Set<int>> dominoComponents(Set<int> shaded) =>
      components(layout, shaded);

  bool won(Set<int> shaded) {
    if (!shaded.every(contains) || duplicates(shaded).isNotEmpty) return false;
    final white = [
      for (var cell = 0; cell < numbers.length; cell++)
        if (!shaded.contains(cell)) cell,
    ];
    return dominoComponents(shaded).every((part) => part.length == 2) &&
        components(layout, white).length == 1;
  }
}

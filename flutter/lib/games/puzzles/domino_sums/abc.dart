import '../domino_layout.dart';

typedef DominoGiven = ({int first, int second, DominoPips tile, bool reverse});

class DominoAbc extends DominoLayout {
  DominoAbc({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required DominoGiven given,
  }) : super(
         width: 8,
         height: 8,
         stock: {
           for (var a = 1; a <= 5; a++)
             for (var b = a + 1; b <= 5; b++) (first: a, second: b): 2,
         },
       ) {
    if (!place(given.first, given.second, given.tile, reverse: given.reverse)) {
      throw ArgumentError.value(given, 'given', 'Invalid given domino');
    }
    _fixed.addAll([given.first, given.second]);
  }

  factory DominoAbc.level() => DominoAbc(
    left: const [5, 4, 1, 3, 4, 1, 3, 2],
    right: const [3, 2, 5, 1, 1, 4, 4, 5],
    top: const [5, 2, 3, 1, 4, 2, 1, 3],
    bottom: const [2, 3, 4, 2, 1, 5, 2, 4],
    given: const (
      first: 0,
      second: 8,
      tile: (first: 4, second: 5),
      reverse: true,
    ),
  );

  final List<int> left, right, top, bottom;
  final _fixed = <int>{};

  @override
  bool locked(int cell) => _fixed.contains(cell);

  Iterable<int> line(int index, {required bool vertical}) sync* {
    for (var offset = 0; offset < (vertical ? height : width); offset++) {
      final cell = vertical ? offset * width + index : index * width + offset;
      if (pipAt(cell) case final pips?) yield pips;
    }
  }

  bool? lineCorrect(int index, {required bool vertical}) {
    final values = line(index, vertical: vertical).toList();
    if (values.toSet().length != values.length) return false;
    if (values.length < 5) return null;
    final start = (vertical ? top : left)[index];
    final end = (vertical ? bottom : right)[index];
    return values.length == 5 && values.first == start && values.last == end;
  }

  @override
  bool get solved =>
      stockPlaced &&
      Iterable<int>.generate(width)
          .every((index) => lineCorrect(index, vertical: true) == true) &&
      Iterable<int>.generate(height)
          .every((index) => lineCorrect(index, vertical: false) == true);
}

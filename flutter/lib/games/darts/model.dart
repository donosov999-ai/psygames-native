import '../diogen/logic_model.dart';

class DartsPuzzle extends LogicPuzzle {
  DartsPuzzle({
    required List<int> spots,
    required this.throws,
    required this.target,
    required Set<int> witness,
  }) : spots = List.unmodifiable(spots),
       super(
         layout: LogicLayout.square(spots.length, 1),
         domain: const [0, 1],
         solution: [
           for (var i = 0; i < spots.length; i++) witness.contains(i) ? 1 : 0,
         ],
         authoredBlanks: List.filled(spots.length, '1').join(),
         symbols: LogicSymbols.shading,
         rules: [
           LogicRule.finalValues(sequence(spots.length, start: 0), (values) {
             final hits = [
               for (final (i, value) in values.indexed)
                 if (value == 1) spots[i],
             ];
             return hits.length == throws &&
                 hits.toSet().length == throws &&
                 hits.fold(0, (sum, points) => sum + points) == target;
           }),
         ],
       ) {
    if (!{9, 13}.contains(spots.length) ||
        spots.toSet().length != spots.length) {
      throw ArgumentError(
        'Darts requires distinct targets in concentric rings',
      );
    }
  }

  final List<int> spots;
  final int throws;
  final int target;

  int get rings => (spots.length - 1) ~/ 4;
  int hits(List<int> marks) => marks.where((mark) => mark == 1).length;
  int points(List<int> marks) => [
    for (final (index, mark) in marks.indexed)
      if (mark == 1) spots[index],
  ].fold(0, (sum, points) => sum + points);

  bool canToggle(List<int> marks, int index) =>
      marks[index] == 1 || hits(marks) < throws;

  bool complete(List<int> marks) => hits(marks) == throws;

  @override
  bool won(List<int> values) =>
      super.won([for (final value in values) value == unentered ? 0 : value]);
}

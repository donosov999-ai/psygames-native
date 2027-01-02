import 'exact_arithmetic.dart';

enum BracketGoal { minimum, maximum }

class BracketPuzzle {
  BracketPuzzle(List<int> digits, List<ArithmeticSign> signs)
    : numbers = List.unmodifiable(digits),
      signs = List.unmodifiable(signs) {
    assert(numbers.length >= 2 && signs.length == numbers.length - 1);
  }

  final List<int> numbers;
  final List<ArithmeticSign> signs;

  static BracketPuzzle _practice(List<int> numbers, String operators) =>
      BracketPuzzle(numbers, [
        for (final symbol in operators.split(''))
          switch (symbol) {
            '+' => ArithmeticSign.add,
            '-' => ArithmeticSign.subtract,
            '*' => ArithmeticSign.multiply,
            '/' => ArithmeticSign.divide,
            _ => throw ArgumentError.value(symbol),
          },
      ]);

  static final boards = List.unmodifiable([
    BracketPuzzle(
      [4, 6, 3, 2],
      [ArithmeticSign.subtract, ArithmeticSign.divide, ArithmeticSign.add],
    ),
    BracketPuzzle(
      [5, 4, 2, 3, 2],
      [
        ArithmeticSign.divide,
        ArithmeticSign.subtract,
        ArithmeticSign.add,
        ArithmeticSign.divide,
      ],
    ),
    BracketPuzzle(
      [7, 4, 3, 2, 5, 2],
      [
        ArithmeticSign.divide,
        ArithmeticSign.subtract,
        ArithmeticSign.add,
        ArithmeticSign.divide,
        ArithmeticSign.add,
      ],
    ),
    _practice([8, 3, 2, 4], '-*+'),
    _practice([7, 2, 3, 6], '+*-'),
    _practice([9, 4, 2, 3], '-/+'),
    _practice([8, 2, 5, 3], '/-*'),
    _practice([9, 3, 3, 2, 5], '/-+*'),
    _practice([4, 7, 2, 5, 3], '*+/-'),
    _practice([6, 2, 8, 3, 4], '-*/+'),
    _practice([5, 8, 4, 2, 6], '+/-*'),
    _practice([9, 6, 3, 4, 2, 7], '-/+*-'),
    _practice([6, 5, 2, 4, 3, 8], '*/-+*'),
    _practice([8, 2, 7, 4, 5, 3], '/+*-/'),
    _practice([3, 8, 2, 5, 4, 7], '+*/-+'),
  ]);

  late final List<BracketGroup> initialGroups = List.unmodifiable([
    for (var index = 0; index < numbers.length; index++)
      BracketGroup(
        index + 1,
        numbers[index].toString(),
        ExactNumber.integer(numbers[index]),
      ),
  ]);

  late final List<ExactNumber> _magnitudes =
      _outcomes().map((value) => value.absolute).toList()..sort();

  ExactNumber target(BracketGoal goal) =>
      goal == BracketGoal.minimum ? _magnitudes.first : _magnitudes.last;

  Set<ExactNumber> _outcomes() {
    final intervals = <(int, int), Set<ExactNumber>>{};
    Set<ExactNumber> outcomes(int start, int end) =>
        intervals.putIfAbsent((start, end), () {
          if (end == start + 1) return {initialGroups[start].value};
          return {
            for (var split = start + 1; split < end; split++)
              for (final left in outcomes(start, split))
                for (final right in outcomes(split, end))
                  ?signs[split - 1].apply(left, right),
          };
        });

    return outcomes(0, numbers.length);
  }
}

class BracketGroup {
  const BracketGroup(this.end, this.text, this.value);

  final int end;
  final String text;
  final ExactNumber value;
}

enum BracketMove { grouped, divisionByZero }

class BracketRound {
  BracketRound(this.puzzle, this.goal) : _groups = puzzle.initialGroups;

  final BracketPuzzle puzzle;
  final BracketGoal goal;
  final _undo = <List<BracketGroup>>[];
  List<BracketGroup> _groups;

  bool get canUndo => _undo.isNotEmpty;
  int get moves => _groups.length - 1;
  ExactNumber? get result => moves == 0 ? _groups.single.value : null;
  bool get solved => result?.absolute == puzzle.target(goal);

  ArithmeticSign _sign(int index) => puzzle.signs[_groups[index].end - 1];

  String get expression => [
    for (var index = 0; index < _groups.length; index++) ...[
      if (index > 0) _sign(index - 1).label,
      _groups[index].text,
    ],
  ].join(' ');

  String choice(int index) =>
      '${_groups[index].text} ${_sign(index).label} ${_groups[index + 1].text}';

  BracketMove group(int index) {
    final left = _groups[index];
    final right = _groups[index + 1];
    final value = _sign(index).apply(left.value, right.value);
    if (value == null) return BracketMove.divisionByZero;
    final merged = BracketGroup(right.end, '(${choice(index)})', value);
    _undo.add(_groups);
    _groups = [..._groups.take(index), merged, ..._groups.skip(index + 2)];
    return BracketMove.grouped;
  }

  void undo() {
    if (canUndo) _groups = _undo.removeLast();
  }

  void reset() {
    _groups = puzzle.initialGroups;
    _undo.clear();
  }
}

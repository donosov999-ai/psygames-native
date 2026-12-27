import 'robot_calculator.dart' show sevenSegments;

class SegmentMultiplication {
  const SegmentMultiplication(this.clues);

  final List<List<int>> clues;

  bool fits(int row, int column, int digit) =>
      digit >= 0 &&
      digit < sevenSegments.length &&
      clues[row][column] & sevenSegments[digit] == clues[row][column];

  bool solves(List<List<int?>> digits) {
    if (digits.length != clues.length) return false;
    final numbers = <int>[];
    for (final (row, input) in digits.indexed) {
      if (input.isEmpty ||
          input.length != clues[row].length ||
          (input.length > 1 && input.first == 0)) {
        return false;
      }
      var value = 0;
      for (final (column, digit) in input.indexed) {
        if (digit == null || !fits(row, column, digit)) return false;
        value = value * 10 + digit;
      }
      numbers.add(value);
    }
    final first = numbers[0];
    final second = numbers[1];
    if (first == 0 || second == 0 || numbers.last != first * second) {
      return false;
    }
    if (digits[1].length != digits.length - 3) return false;
    for (var place = 0; place < digits[1].length; place++) {
      final factor = digits[1][digits[1].length - 1 - place]!;
      if (numbers[place + 2] != first * factor) return false;
    }
    return true;
  }

  static const puzzles = [
    SegmentMultiplication([
      [91, 127],
      [111],
      [27, 45, 91],
      [83, 101, 91],
    ]),
    SegmentMultiplication([
      [6, 102],
      [6, 47],
      [6, 91, 61],
      [111, 111],
      [6, 6, 63, 125],
    ]),
    SegmentMultiplication([
      [88, 61, 30],
      [2, 109, 6],
      [25, 117, 27],
      [2, 70, 63, 58],
      [83, 109, 58],
      [79, 107, 91, 108, 15],
    ]),
  ];
}

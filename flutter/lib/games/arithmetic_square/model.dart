/// Arithmetic Square uses exact rational arithmetic, applying each operator
/// in the order it appears. There is no multiplication precedence.
int? arithmeticSquareTotal(List<int> digits, String operators) {
  if (digits.length != operators.length + 1 ||
      digits.any((digit) => digit < 1 || digit > 9)) {
    return null;
  }
  var numerator = digits.first;
  var denominator = 1;
  for (final (index, operator) in operators.split('').indexed) {
    final right = digits[index + 1];
    switch (operator) {
      case '+':
        numerator += right * denominator;
      case '-':
        numerator -= right * denominator;
      case '*':
        numerator *= right;
      case '/':
        denominator *= right;
      default:
        return null;
    }
  }
  return numerator % denominator == 0 ? numerator ~/ denominator : null;
}

const arithmeticSquareLines = [
  [0, 1, 2],
  [3, 4, 5],
  [6, 7, 8],
  [0, 3, 6],
  [1, 4, 7],
  [2, 5, 8],
];

class ArithmeticSquare {
  ArithmeticSquare({
    required List<String> operators,
    required List<int> totals,
    Map<int, int> givens = const {},
  }) : operators = List.unmodifiable(operators),
       totals = List.unmodifiable(totals),
       givens = Map.unmodifiable(givens) {
    if (operators.length != arithmeticSquareLines.length ||
        totals.length != arithmeticSquareLines.length ||
        operators.any((ops) => !RegExp(r'^[+*/-]{2}$').hasMatch(ops)) ||
        givens.entries.any(
          (entry) =>
              entry.key < 0 ||
              entry.key >= 9 ||
              entry.value < 1 ||
              entry.value > 9,
        ) ||
        givens.values.toSet().length != givens.length) {
      throw ArgumentError('Malformed Arithmetic Square clues');
    }
  }

  final List<String> operators;
  final List<int> totals;
  final Map<int, int> givens;

  bool solved(List<int> digits) =>
      digits.length == 9 &&
      digits.every((digit) => digit >= 1 && digit <= 9) &&
      digits.toSet().length == 9 &&
      givens.entries.every((entry) => digits[entry.key] == entry.value) &&
      arithmeticSquareLines.indexed.every((entry) {
        final (index, cells) = entry;
        return arithmeticSquareTotal([
              for (final cell in cells) digits[cell],
            ], operators[index]) ==
            totals[index];
      });
}

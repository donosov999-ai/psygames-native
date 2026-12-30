class LongDivisionStep {
  const LongDivisionStep(this.endColumn, this.partial, this.product);

  final int endColumn;
  final String partial;
  final String product;
}

class LongDivisionDeal {
  const LongDivisionDeal({
    required this.dividend,
    required this.divisor,
    required this.quotient,
    required this.steps,
    required this.remainder,
  });

  final String dividend;
  final String divisor;
  final String quotient;
  final List<LongDivisionStep> steps;
  final String remainder;

  Iterable<String> get words sync* {
    yield dividend;
    yield divisor;
    yield quotient;
    for (final step in steps) {
      yield step.partial;
      yield step.product;
    }
    yield remainder;
  }

  Set<String> get letters => {for (final word in words) ...word.split('')};

  Set<String> get leadingLetters => {
    for (final word in words)
      if (word.length > 1) word[0],
  };

  bool solved(Map<String, int> values) {
    final symbols = letters;
    if (symbols.length != values.length ||
        !symbols.every(values.containsKey) ||
        values.values.any((digit) => digit < 0 || digit > 9) ||
        values.values.toSet().length != values.length ||
        leadingLetters.any((letter) => values[letter] == 0) ||
        steps.length != quotient.length) {
      return false;
    }

    int decode(String word) => word
        .split('')
        .fold(0, (number, letter) => 10 * number + values[letter]!);
    final by = decode(divisor);
    if (by == 0 || values[quotient[0]] == 0) return false;

    // Replay each printed subtraction and the digit brought down for it.
    var partial = 0;
    var stepIndex = 0;
    for (var column = 0; column < dividend.length; column++) {
      partial = partial * 10 + values[dividend[column]]!;
      final digit = partial ~/ by;
      if (stepIndex == 0 && digit == 0) continue;
      if (stepIndex >= steps.length) return false;
      final step = steps[stepIndex];
      final product = by * digit;
      if (step.endColumn != column ||
          values[quotient[stepIndex]] != digit ||
          decode(step.partial) != partial ||
          decode(step.product) != product) {
        return false;
      }
      partial -= product;
      stepIndex++;
    }
    return stepIndex == steps.length && decode(remainder) == partial;
  }
}

enum ArithmeticSign {
  add('+'),
  subtract('−'),
  multiply('×'),
  divide('÷');

  const ArithmeticSign(this.label);
  final String label;

  bool get isProduct => this == multiply || this == divide;

  ExactNumber? apply(ExactNumber left, ExactNumber right) {
    final ExactNumber(:numerator, :denominator) = left;
    final ExactNumber(numerator: other, denominator: divisor) = right;
    return switch (this) {
      add => ExactNumber(
        numerator * divisor + other * denominator,
        denominator * divisor,
      ),
      subtract => ExactNumber(
        numerator * divisor - other * denominator,
        denominator * divisor,
      ),
      multiply => ExactNumber(numerator * other, denominator * divisor),
      divide when other == BigInt.zero => null,
      divide => ExactNumber(numerator * divisor, denominator * other),
    };
  }
}

class ExactNumber implements Comparable<ExactNumber> {
  factory ExactNumber(BigInt numerator, BigInt denominator) {
    assert(denominator != BigInt.zero);
    final divisor = numerator.gcd(denominator) * BigInt.from(denominator.sign);
    return ExactNumber._(numerator ~/ divisor, denominator ~/ divisor);
  }

  ExactNumber.integer(int value) : this._(BigInt.from(value), BigInt.one);

  const ExactNumber._(this.numerator, this.denominator);

  final BigInt numerator;
  final BigInt denominator;

  ExactNumber get absolute => ExactNumber._(numerator.abs(), denominator);

  @override
  int compareTo(ExactNumber other) =>
      (numerator * other.denominator).compareTo(other.numerator * denominator);

  @override
  bool operator ==(Object other) =>
      other is ExactNumber &&
      numerator == other.numerator &&
      denominator == other.denominator;

  @override
  int get hashCode => Object.hash(numerator, denominator);

  @override
  String toString() =>
      denominator == BigInt.one ? '$numerator' : '$numerator/$denominator';
}

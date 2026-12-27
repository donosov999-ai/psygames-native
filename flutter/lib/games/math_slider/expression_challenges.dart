import 'exact_arithmetic.dart';
import 'exact_expression.dart';

enum ExpressionChallenge { pi, consecutivePrimes }

enum ChallengeOutcome { invalid, wrongValue, improve, solved }

typedef ExpressionCheck = ({
  ChallengeOutcome outcome,
  ExactNumber? value,
  int? spread,
});

class ExpressionChallenges {
  static const maxLength = 96;
  static const primeLimit = 999999;

  static final pi = ExactNumber(
    BigInt.parse('31415926535897932384626433832795'),
    BigInt.from(10).pow(31),
  );
  static final _benchmark = ExactNumber(BigInt.from(355), BigInt.from(113));
  static final _benchmarkError = piError(_benchmark);

  static final _digits = RegExp(r'[0-9]+');
  static final _characters = RegExp(r'^[0-9+*/()×÷−-]+$');

  static ExpressionCheck check(ExpressionChallenge challenge, String input) {
    if (input.length > maxLength || !_characters.hasMatch(input)) {
      return (outcome: ChallengeOutcome.invalid, value: null, spread: null);
    }
    final expression = input
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-');
    return switch (challenge) {
      ExpressionChallenge.pi => _checkPi(expression),
      ExpressionChallenge.consecutivePrimes => _checkPrimes(expression),
    };
  }

  static ExactNumber piError(ExactNumber value) =>
      ArithmeticSign.subtract.apply(value, pi)!.absolute;

  static ExpressionCheck _checkPi(String expression) {
    const required = '0123456789+-*/';
    final used = expression.replaceAll(RegExp(r'[()]'), '').split('')..sort();
    final expected = required.split('')..sort();
    if (used.join() != expected.join()) {
      return (outcome: ChallengeOutcome.invalid, value: null, spread: null);
    }
    final value = ExactExpression.evaluate(expression);
    if (value == null) {
      return (outcome: ChallengeOutcome.invalid, value: null, spread: null);
    }
    final outcome = piError(value).compareTo(_benchmarkError) <= 0
        ? ChallengeOutcome.solved
        : ChallengeOutcome.improve;
    return (outcome: outcome, value: value, spread: null);
  }

  static ExpressionCheck _checkPrimes(String expression) {
    final invalid = (
      outcome: ChallengeOutcome.invalid,
      value: null,
      spread: null,
    );
    final numbers = [
      for (final match in _digits.allMatches(expression))
        int.tryParse(match.group(0)!),
    ];
    if (numbers.isEmpty) return invalid;
    int? previous;
    for (final number in numbers) {
      if (number == null || number > primeLimit || !_isPrime(number)) {
        return invalid;
      }
      if (previous != null && _nextPrime(previous) != number) return invalid;
      previous = number;
    }
    final value = ExactExpression.evaluate(expression);
    if (value == null) return invalid;
    final spread = numbers.last! - numbers.first!;
    final outcome = value != ExactNumber.integer(2005)
        ? ChallengeOutcome.wrongValue
        : spread > 6
        ? ChallengeOutcome.improve
        : ChallengeOutcome.solved;
    return (outcome: outcome, value: value, spread: spread);
  }

  static bool _isPrime(int number) {
    if (number < 2 || (number.isEven && number != 2)) return false;
    for (var divisor = 3; divisor * divisor <= number; divisor += 2) {
      if (number % divisor == 0) return false;
    }
    return true;
  }

  static int _nextPrime(int number) {
    var candidate = number + 1;
    while (!_isPrime(candidate)) {
      candidate++;
    }
    return candidate;
  }
}

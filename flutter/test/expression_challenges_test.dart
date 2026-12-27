import 'package:flutter_test/flutter_test.dart';

import 'package:psygames_flutter/games/math_slider/exact_arithmetic.dart';
import 'package:psygames_flutter/games/math_slider/expression_challenges.dart';

void main() {
  ExpressionCheck pi(String input) =>
      ExpressionChallenges.check(ExpressionChallenge.pi, input);

  ExpressionCheck primes(String input) =>
      ExpressionChallenges.check(ExpressionChallenge.consecutivePrimes, input);

  test('π accepts an original 355/113 expression and checks accuracy', () {
    final answer = pi('(0+5)÷(482−369)×71');
    expect(answer.value, ExactNumber(BigInt.from(355), BigInt.from(113)));
    expect(answer.outcome, ChallengeOutcome.solved);
    final lessAccurate = pi('(0+5)/(482-369)*17');
    expect(lessAccurate.value, isNotNull);
    expect(lessAccurate.outcome, ChallengeOutcome.improve);
  });

  test(
    'π rejects repeated digits or operators, decimals and a zero divisor',
    () {
      for (final invalid in [
        '(0+5)/(482-369)*77',
        '(0+5)/(482-369)+71',
        '(0+5)/(48.2-369)*71',
        '(5+1)/(0*4)*(823-679)',
        '(5+1)/0*(823-4679)',
      ]) {
        expect(pi(invalid).outcome, ChallengeOutcome.invalid, reason: invalid);
      }
    },
  );

  test('2005 requires the best spread, even for a correct result', () {
    final shortest = primes('−1997+1999+2003');
    expect(shortest.value, ExactNumber.integer(2005));
    expect(shortest.spread, 6);
    expect(shortest.outcome, ChallengeOutcome.solved);

    final wider = primes('(-1979+1987+1993+1997)/1999+2003');
    expect(wider.value, ExactNumber.integer(2005));
    expect(wider.spread, 24);
    expect(wider.outcome, ChallengeOutcome.improve);
  });

  test('2005 rejects composite, skipped, unordered and repeated primes', () {
    for (final invalid in [
      '2005',
      '1997+2003',
      '2003-1997+1999',
      '1997+1997+1999',
      '1997+01999+2003',
      '1997+(1999-2003',
    ]) {
      expect(
        primes(invalid).outcome,
        ChallengeOutcome.invalid,
        reason: invalid,
      );
    }
    expect(primes('1997+1999+2003').outcome, ChallengeOutcome.wrongValue);
  });
}

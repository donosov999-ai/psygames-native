import '../math_slider/exact_arithmetic.dart';

/// Exercises authored for the app. Each round checks either an integer entry or
/// the index of a choice. The archive operands are not part of the app bank.
typedef ArchiveExercise = ({String prompt, int answer, List<String> choices});

enum ArchiveExerciseKind {
  fractions('fraction-compare', 'fraction_compare', 'champFractionCompare'),
  largest('largest-result', 'largest_result', 'champLargestResult'),
  denominator('closest-denominator', 'closest_denominator', 'champDenominator'),
  numerator('fraction-sum', 'fraction_sum', 'champFractionSum'),
  factorRoot('product-root', 'product_root', 'champProductRoot'),
  remainder('division-remainder', 'division_remainder', 'champRemainder'),
  verify('product-check', 'product_check', 'champProductCheck');

  const ArchiveExerciseKind(this.mode, this.progressId, this.textKey);
  final String mode;
  final String progressId;
  final String textKey;
}

const archiveExerciseLevels = 12;

ArchiveExercise archiveExercise(ArchiveExerciseKind kind, int level) =>
    switch (kind) {
      ArchiveExerciseKind.fractions => _fractions(level),
      ArchiveExerciseKind.largest => _largest(level),
      ArchiveExerciseKind.denominator => _denominator(level),
      ArchiveExerciseKind.numerator => _numerator(level),
      ArchiveExerciseKind.factorRoot => _factorRoot(level),
      ArchiveExerciseKind.remainder => _remainder(level),
      ArchiveExerciseKind.verify => _verify(level),
    };

ArchiveExercise _fractions(int level) {
  const operands = [
    (2, 3, 3, 5),
    (4, 7, 5, 8),
    (7, 9, 5, 6),
    (5, 12, 4, 11),
    (9, 17, 8, 15),
    (14, 23, 11, 19),
    (25, 32, 29, 37),
    (17, 23, 20, 27),
    (41, 67, 52, 85),
    (37, 61, 51, 83),
    (54, 77, 61, 87),
    (53, 86, 63, 102),
  ];
  final (a, b, c, d) = operands[level - 1];
  return (
    prompt: '$a/$b  ?  $c/$d',
    answer: a * d < c * b ? 0 : 1,
    choices: const ['<', '>'],
  );
}

int _power(int n, int exponent) {
  var result = 1;
  for (var i = 0; i < exponent; i++) {
    result *= n;
  }
  return result;
}

ArchiveExercise _largest(int level) {
  const operands = [
    (50, 27, 2, 37, 5),
    (21, 16, 3, 24, 5),
    (31, 24, 2, 27, 5),
    (71, 29, 2, 41, 5),
    (43, 19, 3, 34, 5),
    (84, 18, 4, 71, 8),
    (72, 17, 4, 77, 9),
    (61, 28, 2, 70, 9),
    (91, 22, 3, 69, 7),
    (106, 34, 2, 95, 9),
    (118, 23, 3, 87, 8),
    (156, 19, 4, 87, 7),
  ];
  final (radicand, tenths, exponent, top, bottom) = operands[level - 1];
  final tenth = '${tenths ~/ 10}.${tenths % 10}';
  final power = const {2: '²', 3: '³', 4: '⁴'}[exponent]!;
  final labels = ['√$radicand', '$tenth$power', '$top/$bottom'];
  // Candidates are positive, so exact comparison of their squares is enough.
  final squares = [
    ExactNumber.integer(radicand),
    ExactNumber(
      BigInt.from(_power(tenths, exponent * 2)),
      BigInt.from(_power(10, exponent * 2)),
    ),
    ExactNumber(BigInt.from(top * top), BigInt.from(bottom * bottom)),
  ];
  final order = [
    for (var i = 0; i < labels.length; i++) (i + level) % labels.length,
  ];
  var winner = 0;
  for (var i = 1; i < order.length; i++) {
    if (squares[order[i]].compareTo(squares[order[winner]]) > 0) winner = i;
  }
  return (
    prompt: '',
    answer: winner,
    choices: [for (final i in order) labels[i]],
  );
}

ArchiveExercise _denominator(int level) {
  const operands = [
    (2, 11),
    (3, 16),
    (5, 19),
    (7, 23),
    (11, 49),
    (13, 61),
    (19, 71),
    (23, 88),
    (29, 109),
    (41, 153),
    (53, 191),
    (67, 239),
  ];
  final (radicand, numerator) = operands[level - 1];
  // n/d decreases over positive d. Check the two fractions bracketing the
  // root, comparing the latter to their exact midpoint.
  var low = 1;
  while ((low + 1) * (low + 1) * radicand <= numerator * numerator) {
    low++;
  }
  final high = low + 1;
  final midpointTop = numerator * (low + high);
  final midpointBottom = 2 * low * high;
  final answer =
      radicand * midpointBottom * midpointBottom > midpointTop * midpointTop
      ? low
      : high;
  return (
    prompt: '√$radicand ≈ $numerator/?',
    answer: answer,
    choices: const [],
  );
}

ArchiveExercise _numerator(int level) {
  const operands = [
    (2, 1, 1, 2),
    (3, 1, 4, 2),
    (4, 3, 2, 5),
    (5, 2, 3, 1),
    (6, 5, 7, 8),
    (7, 2, 9, 4),
    (8, 7, 3, 7),
    (9, 4, 11, 8),
    (11, 9, 14, 13),
    (12, 7, 17, 20),
    (13, 9, 8, 17),
    (15, 13, 19, 23),
  ];
  final (d, a, b, c) = operands[level - 1];
  return (
    prompt: '$a/$d + $b/${2 * d} + $c/${3 * d} = ?/${6 * d}',
    answer: 6 * a + 3 * b + 2 * c,
    choices: const [],
  );
}

ArchiveExercise _factorRoot(int level) {
  const factors = [
    (2, 3, 4),
    (2, 5, 3),
    (3, 5, 4),
    (3, 7, 2),
    (4, 5, 6),
    (4, 7, 3),
    (5, 7, 6),
    (5, 8, 3),
    (6, 7, 5),
    (7, 9, 4),
    (8, 9, 5),
    (9, 11, 6),
  ];
  final (a, b, c) = factors[level - 1];
  return (
    prompt: '√(${a * b} × ${a * c} × ${b * c})',
    answer: a * b * c,
    choices: const [],
  );
}

ArchiveExercise _remainder(int level) {
  const operands = [
    (17, 5),
    (26, 7),
    (39, 6),
    (56, 8),
    (123, 11),
    (239, 12),
    (475, 16),
    (603, 25),
    (1229, 17),
    (1876, 24),
    (2371, 29),
    (4679, 37),
  ];
  final (dividend, divisor) = operands[level - 1];
  return (
    prompt: '$dividend ÷ $divisor',
    answer: dividend % divisor,
    choices: const [],
  );
}

ArchiveExercise _verify(int level) {
  final fault = (level * 2) % 3;
  final choices = <String>[];
  for (var i = 0; i < 3; i++) {
    final a = 7 + level + i * 3;
    final b = 3 + (i * 2 + level) % 9;
    final product = a * b;
    final slip = i == fault ? (level.isEven ? 1 : -1) * b : 0;
    choices.add('$a × $b = ${product + slip}');
  }
  return (prompt: '', answer: fault, choices: choices);
}

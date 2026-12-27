import 'exact_arithmetic.dart';
import 'exact_expression.dart';

typedef LensPair = (int, int);

class OpticRay {
  const OpticRay(this.cells, this.total);

  final List<int> cells;
  final int total;
}

class OpticGlasses {
  OpticGlasses(
    this.radius,
    this.power,
    this.fixedLabels,
    this.fixedPairs,
    this.rays,
  );

  final int radius;
  final int power;
  final Map<int, String> fixedLabels;
  final Set<LensPair> fixedPairs;
  final List<OpticRay> rays;

  static const dark = 's';
  static final _expression = RegExp(r'^[1-9][0-9]*(?:[+-][0-9]+)+$');
  static final _digit = RegExp(r'^[1-8]$');

  late final cells = [
    for (var r = -radius; r <= radius; r++)
      for (var q = -radius; q <= radius; q++)
        if ((q + r).abs() <= radius && (q != 0 || r != 0)) (q, r),
  ];

  static LensPair pair(int a, int b) => a < b ? (a, b) : (b, a);

  bool adjacent(int a, int b) {
    if (a < 0 || b < 0 || a >= cells.length || b >= cells.length) return false;
    final dq = cells[a].$1 - cells[b].$1;
    final dr = cells[a].$2 - cells[b].$2;
    return a != b && dq.abs() <= 1 && dr.abs() <= 1 && (dq + dr).abs() <= 1;
  }

  ExactNumber? rayValue(OpticRay ray, List<String?> labels) {
    final ordered = ray.cells.map((cell) => labels[cell]).toList();
    if (ordered.any((value) => value == null)) return null;
    final expression = ordered.where((value) => value != dark).join();
    return _expression.hasMatch(expression)
        ? ExactExpression.evaluate(expression)
        : null;
  }

  bool solves(List<String?> labels, Set<LensPair> pairs) {
    if (labels.length != cells.length ||
        pairs.length * 2 != cells.length ||
        !pairs.containsAll(fixedPairs) ||
        fixedLabels.entries.any((entry) => labels[entry.key] != entry.value)) {
      return false;
    }
    final covered = <int>{};
    final prescriptions = <String>{};
    var sunglasses = 0;
    for (final (a, b) in pairs) {
      if (!adjacent(a, b) || !covered.add(a) || !covered.add(b)) return false;
      final first = labels[a];
      final second = labels[b];
      if (first == dark && second == dark) {
        sunglasses++;
        continue;
      }
      final isFirstSign = first == '+' || first == '-';
      final sign = isFirstSign ? first : second;
      final number = isFirstSign ? second : first;
      if ((sign != '+' && sign != '-') ||
          number == null ||
          !_digit.hasMatch(number)) {
        return false;
      }
      final prescription = int.parse(number);
      if (prescription > power || !prescriptions.add('$sign$number')) {
        return false;
      }
    }
    return prescriptions.length == power * 2 &&
        sunglasses == cells.length ~/ 2 - power * 2 &&
        rays.every(
          (ray) => rayValue(ray, labels) == ExactNumber.integer(ray.total),
        );
  }

  static final boards = [
    OpticGlasses(
      2,
      4,
      {
        0: '1',
        2: '2',
        3: '+',
        4: '+',
        5: '3',
        7: '4',
        8: '2',
        9: '-',
        11: '+',
        12: '-',
        14: dark,
        15: '4',
        17: '1',
      },
      {
        (0, 3),
        (7, 11),
        (4, 8),
        (9, 5),
        (13, 14),
        (12, 15),
      }.map((edge) => pair(edge.$1, edge.$2)).toSet(),
      const [
        OpticRay([0, 1, 2], -1),
        OpticRay([2, 1, 0], 1),
        OpticRay([7, 8, 9, 10], 39),
        OpticRay([10, 9, 8, 7], -21),
        OpticRay([15, 16, 17], 3),
        OpticRay([17, 16, 15], -3),
        OpticRay([7, 11, 15], 8),
        OpticRay([0, 4, 13, 17], 2),
        OpticRay([2, 6, 10], 5),
        OpticRay([0, 3, 7], 5),
        OpticRay([2, 5, 12, 15], 19),
        OpticRay([15, 12, 5, 2], -28),
      ],
    ),
    OpticGlasses(
      3,
      8,
      const {},
      const {(0, 1), (12, 13), (30, 31)},
      const [
        OpticRay([0, 1, 2, 3], -78),
        OpticRay([3, 2, 1, 0], 24),
        OpticRay([15, 16, 17, 18, 19, 20], -6753),
        OpticRay([20, 19, 18, 17, 16, 15], 4575),
        OpticRay([27, 28, 29, 30, 31], 14),
        OpticRay([15, 21, 27, 32], -66),
        OpticRay([32, 27, 21, 15], 75),
        OpticRay([0, 5, 11, 24, 30, 35], 1),
        OpticRay([35, 30, 24, 11, 5, 0], -1),
        OpticRay([3, 8, 14, 20], -22),
        OpticRay([20, 14, 8, 3], 40),
        OpticRay([0, 4, 9, 15], 44),
        OpticRay([15, 9, 4, 0], -53),
        OpticRay([2, 6, 11, 17, 22, 27], -4),
        OpticRay([27, 22, 17, 11, 6, 2], -8),
        OpticRay([20, 26, 31, 35], 7),
      ],
    ),
  ];
}

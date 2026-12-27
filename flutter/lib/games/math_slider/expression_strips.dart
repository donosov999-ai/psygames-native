import 'dart:math';

/// A deal starts from true equations, then rotates each column independently.
class ExpressionStrips {
  ExpressionStrips(Random random, {int rows = 3})
    : _equations = List.generate(max(2, rows), (_) {
        final left = 50 + random.nextInt(50);
        final right = 50 + random.nextInt(50);
        return '$left+$right=${left + right}';
      }),
      _offsets = List.generate(columns, (_) => random.nextInt(max(2, rows))),
      _target = max(2, rows) {
    if (solved) {
      // Use a known mixed board if random rotation preserved every equation.
      _equations[0] = '81+72=153';
      _equations[1] = '64+57=121';
      _offsets.fillRange(0, columns, 0);
      _offsets[0] = 1;
    }
  }

  ExpressionStrips.challenge()
    : _equations = _challengeRows,
      _offsets = [1, 0, 0, 0, 0, 0, 0, 0, 0],
      _target = _challengeMaximum;

  static const _challengeRows = ['50+56=106', '12×12=144', '56−62=117'];
  static final _challengeMaximum = _maximum(_challengeRows);

  static int _maximum(List<String> rows) {
    final offsets = List.filled(columns, 0);
    final mutable = [
      for (var col = 0; col < columns; col++)
        if (rows.any((row) => row[col] != rows.first[col])) col,
    ];
    var best = 0;
    void visit(int next) {
      if (best == rows.length) return;
      if (next == mutable.length) {
        best = max(
          best,
          Iterable<int>.generate(rows.length)
              .where(
                (row) => _correct(
                  (col) => rows[(row + offsets[col]) % rows.length][col],
                ),
              )
              .length,
        );
        return;
      }
      final col = mutable[next];
      for (var offset = 0; offset < rows.length; offset++) {
        offsets[col] = offset;
        visit(next + 1);
      }
    }

    visit(0);
    return best;
  }

  static const columns = 9;
  final List<String> _equations;
  final List<int> _offsets;
  final int _target;

  int get target => _target;
  bool canShift(int column) =>
      _equations.any((row) => row[column] != _equations.first[column]);

  int get rows => _equations.length;
  String symbol(int row, int column) =>
      _equations[(row + _offsets[column]) % rows][column];

  void shift(int column, int step) {
    if (canShift(column)) _offsets[column] = (_offsets[column] + step) % rows;
  }

  bool correct(int row) => _correct((column) => symbol(row, column));

  static bool _correct(String Function(int) symbol) {
    final left = int.parse('${symbol(0)}${symbol(1)}');
    final right = int.parse('${symbol(3)}${symbol(4)}');
    final total = int.parse('${symbol(6)}${symbol(7)}${symbol(8)}');
    return switch (symbol(2)) {
      '+' => left + right == total,
      '−' => left - right == total,
      '×' => left * right == total,
      '÷' => right != 0 && left == total * right,
      _ => false,
    };
  }

  int get score => Iterable<int>.generate(rows).where(correct).length;
  bool get solved => score == target;
}

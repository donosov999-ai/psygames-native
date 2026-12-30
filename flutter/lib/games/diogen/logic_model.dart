const unentered = -1;

typedef LogicPoint = ({int x, int y});

class LogicLayout {
  LogicLayout(this.cells, {this.hex = false});

  factory LogicLayout.square(int width, int height) => LogicLayout([
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++) (x: x, y: y),
  ]);

  factory LogicLayout.hexagon(int radius) => LogicLayout([
    for (var y = -radius; y <= radius; y++)
      for (var x = -radius; x <= radius; x++)
        if ((x + y).abs() <= radius) (x: x, y: y),
  ], hex: true);

  final List<LogicPoint> cells;
  final bool hex;

  late final index = {for (final (i, cell) in cells.indexed) cell: i};

  List<List<int>> get rows => _lines((p) => p.y, (p) => p.x);
  List<List<int>> get columns => _lines((p) => p.x, (p) => p.y);
  List<List<int>> get diagonals => _lines((p) => p.x + p.y, (p) => p.y);

  List<List<int>> _lines(
    int Function(LogicPoint) axis,
    int Function(LogicPoint) order,
  ) {
    final groups = <int, List<int>>{};
    for (final (i, cell) in cells.indexed) {
      (groups[axis(cell)] ??= []).add(i);
    }
    return [
      for (final key in groups.keys.toList()..sort())
        groups[key]!
          ..sort((a, b) => order(cells[a]).compareTo(order(cells[b]))),
    ];
  }

  Iterable<int> neighbors(int i, {bool corners = false}) sync* {
    final p = cells[i];
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        if (dx != 0 && dy != 0 && (hex ? dx == dy : !corners)) continue;
        final other = index[(x: p.x + dx, y: p.y + dy)];
        if (other != null) yield other;
      }
    }
  }
}

/// Each rule receives only the values in its scope. Partial rules may reject
/// a move before all cells have a value. Final rules wait for the entire scope.
class LogicRule {
  const LogicRule(this.cells, this.allows);

  factory LogicRule.finalValues(
    List<int> cells,
    bool Function(List<int>) accepts,
  ) => LogicRule(
    cells,
    (values) => values.contains(unentered) || accepts(values),
  );

  final List<int> cells;
  final bool Function(List<int>) allows;

  bool accepts(List<int> board) => allows([for (final i in cells) board[i]]);

  static bool distinct(List<int> values, {bool ignoreZero = false}) {
    final seen = <int>{};
    return values.every(
      (v) => v == unentered || (ignoreZero && v == 0) || seen.add(v),
    );
  }
}

enum LogicSymbols {
  digits,
  gaps,
  letters,
  land,
  clouds,
  shading,
  ribbons,
  pieces;

  bool get usesSudokuKeys => switch (this) {
    digits || gaps || letters => true,
    _ => false,
  };
}

enum LogicClueKind { edge, corner, gap, center }

class LogicClue {
  const LogicClue(
    this.cells,
    this.label,
    this.kind, {
    this.end = false,
    this.direction,
  });

  final List<int> cells;
  final String label;
  final LogicClueKind kind;
  final bool end;
  final LogicPoint? direction;
}

class LogicPuzzle {
  LogicPuzzle({
    required this.layout,
    required this.domain,
    required this.solution,
    required this.rules,
    this.symbols = LogicSymbols.digits,
    this.clues = const [],
    this.regions = const [],
    this.cellLabels = const {},
    this.fixed = const {},
    this.candidates = const [],
    this.authoredBlanks,
  }) {
    if (solution.length != layout.cells.length ||
        solution.any((v) => !domain.contains(v)) ||
        rules.any((rule) => !rule.accepts(solution))) {
      throw ArgumentError('The authored position violates its rules.');
    }
  }

  final LogicLayout layout;
  final List<int> domain;
  final List<int> solution;
  final List<LogicRule> rules;
  final LogicSymbols symbols;
  final List<LogicClue> clues;
  final List<List<int>> regions;
  final Map<int, String> cellLabels;
  final Set<int> fixed;

  /// A deterministic order of givens to try removing for this tutorial board.
  final List<int> candidates;
  final String? authoredBlanks;

  late final usesDecimalEntry =
      (symbols == LogicSymbols.digits || symbols == LogicSymbols.gaps) &&
      domain.any((value) => value > 9);

  bool hasLongerNumberStartingWith(int number) =>
      number > 0 &&
      domain.any((value) => value > number && '$value'.startsWith('$number'));

  late final _byCell = [
    for (var i = 0; i < solution.length; i++)
      rules.where((r) => r.cells.contains(i)).toList(),
  ];

  late final givens = List<int>.unmodifiable(_makeGivens());

  List<int> _makeGivens() {
    final board = [...solution];
    if (authoredBlanks case final mask?) {
      for (var i = 0; i < mask.length; i++) {
        if (mask[i] == '1') board[i] = unentered;
      }
      return board;
    }
    for (final cell in candidates) {
      if (fixed.contains(cell)) continue;
      board[cell] = unentered;
      if (countSolutions(board) != 1) board[cell] = solution[cell];
    }
    return board;
  }

  bool canRestore(List<int> values) =>
      values.length == givens.length &&
      values.indexed.every((entry) {
        final (i, v) = entry;
        return givens[i] == unentered
            ? v == unentered || domain.contains(v)
            : givens[i] == v;
      });

  bool won(List<int> values) =>
      canRestore(values) &&
      !values.contains(unentered) &&
      rules.every((r) => r.accepts(values));

  bool conflicts(int cell, List<int> values) =>
      _byCell[cell].any((r) => !r.accepts(values));

  bool localConflict(int cell, List<int> values) => _byCell[cell].any(
    (rule) => rule.cells.length < values.length && !rule.accepts(values),
  );

  int countSolutions(List<int> position, {int limit = 2}) {
    final board = [...position];
    if (board.length != layout.cells.length ||
        board.any((v) => v != unentered && !domain.contains(v)) ||
        rules.any((r) => !r.accepts(board))) {
      return 0;
    }

    int visit(int target) {
      var selected = -1;
      var options = <int>[];
      for (var i = 0; i < board.length; i++) {
        if (board[i] != unentered) continue;
        final available = <int>[];
        for (final v in domain) {
          board[i] = v;
          if (!conflicts(i, board)) available.add(v);
        }
        board[i] = unentered;
        if (available.isEmpty) return 0;
        if (selected == -1 || available.length < options.length) {
          selected = i;
          options = available;
          if (options.length == 1) break;
        }
      }
      if (selected == -1) return 1;

      var found = 0;
      for (final v in options) {
        board[selected] = v;
        found += visit(target - found);
        if (found >= target) break;
      }
      board[selected] = unentered;
      return found;
    }

    return visit(limit);
  }
}

List<int> sequence(int length, {int start = 1}) =>
    List.generate(length, (i) => start + i);

int total(Iterable<int> values) => values.fold(0, (a, b) => a + b);

Iterable<Set<int>> components(LogicLayout layout, Iterable<int> cells) sync* {
  final remaining = cells.toSet();
  while (remaining.isNotEmpty) {
    final queue = [remaining.first];
    remaining.remove(queue.first);
    for (var i = 0; i < queue.length; i++) {
      queue.addAll(layout.neighbors(queue[i]).where(remaining.remove));
    }
    yield queue.toSet();
  }
}

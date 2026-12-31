import '../diogen/logic_model.dart';

class KakuroPuzzle extends LogicPuzzle {
  factory KakuroPuzzle({
    required List<String> shape,
    required Map<int, int> across,
    required Map<int, int> down,
    required List<int> solution,
  }) {
    final width = shape.first.length;
    final height = shape.length;
    if (shape.any(
      (row) => row.length != width || !RegExp(r'^[.#]+$').hasMatch(row),
    )) {
      throw ArgumentError(
        'A Kakuro sheet must be a rectangle of white and clue squares',
      );
    }
    final pattern = shape.join();
    final blocked = {
      for (var i = 0; i < pattern.length; i++)
        if (pattern[i] == '#') i,
    };
    final rules = <LogicRule>[];
    for (final (clues, dx, dy) in [(across, 1, 0), (down, 0, 1)]) {
      final covered = <int>{};
      for (final entry in clues.entries) {
        if (!blocked.contains(entry.key)) {
          throw ArgumentError('A sum needs a clue square');
        }
        final cells = <int>[];
        var x = entry.key % width + dx;
        var y = entry.key ~/ width + dy;
        while (x < width && y < height && !blocked.contains(y * width + x)) {
          final cell = y * width + x;
          if (!covered.add(cell)) {
            throw ArgumentError('Overlapping Kakuro runs');
          }
          cells.add(cell);
          x += dx;
          y += dy;
        }
        if (cells.length < 2 || cells.length > 9) {
          throw ArgumentError('Each Kakuro run needs two to nine squares');
        }
        rules.add(_sumRule(cells, entry.value));
      }
      if (covered.length != width * height - blocked.length) {
        throw ArgumentError(
          'Every playable square needs a sum in both directions',
        );
      }
    }
    final white = [
      for (var i = 0; i < pattern.length; i++)
        if (!blocked.contains(i)) i,
    ];
    if (solution.length != pattern.length ||
        blocked.any((cell) => solution[cell] != 0)) {
      throw ArgumentError('Clue squares cannot hold a digit');
    }
    return KakuroPuzzle._(
      width: width,
      height: height,
      across: Map.unmodifiable(across),
      down: Map.unmodifiable(down),
      layout: LogicLayout.square(width, height),
      rules: rules,
      fixed: blocked,
      solution: solution,
      authoredBlanks: [
        for (var i = 0; i < pattern.length; i++) white.contains(i) ? '1' : '0',
      ].join(),
    );
  }

  KakuroPuzzle._({
    required this.width,
    required this.height,
    required this.across,
    required this.down,
    required super.layout,
    required super.rules,
    required super.fixed,
    required super.solution,
    required super.authoredBlanks,
  }) : super(domain: sequence(10, start: 0));

  final int width, height;
  final Map<int, int> across, down;

  @override
  bool canRestore(List<int> values) =>
      super.canRestore(values) &&
      values.indexed.every(
        (entry) => fixed.contains(entry.$1) || entry.$2 != 0,
      );

  static LogicRule _sumRule(List<int> cells, int target) {
    final validMasks = <int>[];
    void choose(int digit, int slots, int sum, int mask) {
      if (slots == 0) {
        if (sum == target) validMasks.add(mask);
        return;
      }
      for (
        var next = digit;
        next <= 10 - slots && sum + next <= target;
        next++
      ) {
        choose(next + 1, slots - 1, sum + next, mask | (1 << next));
      }
    }

    choose(1, cells.length, 0, 0);
    return LogicRule(cells, (values) {
      var selected = 0;
      for (final value in values) {
        if (value == unentered) continue;
        if (value < 1 || value > 9) return false;
        final bit = 1 << value;
        if ((selected & bit) != 0) return false;
        selected |= bit;
      }
      return validMasks.any((mask) => (mask & selected) == selected);
    });
  }
}

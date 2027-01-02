/// Untimed attention-conflict games. A level is a rule change, not a clock.
enum ConflictGame { numberSize, nestedShapes, opposite, oddDigit }

enum ConflictRule { value, size, outer, inner, direct, reverse, unique }

class ConflictTrial {
  const ConflictTrial({
    required this.rule,
    required this.items,
    required this.options,
    required this.correct,
    this.emphasis = const [],
    this.showOuter = true,
    this.showInner = true,
    this.distractors = const [],
  });

  final ConflictRule rule;

  /// Values displayed to the player. Nested shapes use [outer, inner].
  final List<String> items;
  final List<String> options;
  final String correct;

  /// Relative font sizes for the number game, in display order.
  final List<double> emphasis;
  final bool showOuter;
  final bool showInner;
  final List<String> distractors;
}

/// The order is persisted as the level number; append rather than reorder.
const conflictLevelCounts = <ConflictGame, int>{
  ConflictGame.numberSize: 6,
  ConflictGame.nestedShapes: 6,
  ConflictGame.opposite: 5,
  ConflictGame.oddDigit: 5,
};

/// Reproducible trials allow an interrupted attempt to resume at its position.
ConflictTrial conflictTrial(ConflictGame game, int level, int index) {
  final max = conflictLevelCounts[game]!;
  if (level < 1 || level > max || index < 0) {
    throw RangeError('Invalid level or trial');
  }
  final flip = index.isOdd;
  switch (game) {
    case ConflictGame.numberSize:
      const pairs = [('1', '3'), ('2', '8'), ('4', '6')];
      final (small, large) = pairs[(index ~/ 2) % pairs.length];
      final left = flip ? large : small;
      final right = flip ? small : large;
      final rule =
          level == 2 || level == 5 || (level == 6 && (index ~/ 6).isOdd)
          ? ConflictRule.size
          : ConflictRule.value;
      // Level 3 aligns the larger font and value; 4+ introduces conflict.
      final conflict = level >= 4 && (level != 6 || (index ~/ 2).isOdd);
      final leftLarge = level == 1
          ? false
          : (conflict ? left == small : left == large);
      final sizes = level == 1
          ? <double>[1, 1]
          : <double>[leftLarge ? 1.5 : 1, leftLarge ? 1 : 1.5];
      return ConflictTrial(
        rule: rule,
        items: [left, right],
        options: [left, right],
        correct: rule == ConflictRule.value
            ? large
            : (leftLarge ? left : right),
        emphasis: sizes,
      );
    case ConflictGame.nestedShapes:
      const shapes = ['circle', 'square', 'triangle'];
      final outer = shapes[index % shapes.length];
      final inner = level <= 3 ? outer : shapes[(index + 1) % shapes.length];
      final rule = level == 2 || level == 5 || (level == 6 && flip)
          ? ConflictRule.inner
          : ConflictRule.outer;
      return ConflictTrial(
        rule: rule,
        items: [outer, inner],
        options: shapes,
        correct: rule == ConflictRule.outer ? outer : inner,
        showOuter: level != 2,
        showInner: level != 1,
      );
    case ConflictGame.opposite:
      final directions = level <= 3
          ? const ['left', 'right']
          : const ['left', 'right', 'up', 'down'];
      final direction = directions[index % directions.length];
      final rule =
          level == 1 || (level >= 3 && (index ~/ directions.length).isOdd)
          ? ConflictRule.direct
          : ConflictRule.reverse;
      const opposite = {
        'left': 'right',
        'right': 'left',
        'up': 'down',
        'down': 'up',
      };
      return ConflictTrial(
        rule: rule,
        items: [direction],
        options: directions,
        correct: rule == ConflictRule.direct ? direction : opposite[direction]!,
        distractors: level == 5
            ? [opposite[direction]!, opposite[direction]!]
            : const [],
      );
    case ConflictGame.oddDigit:
      final unique = level == 1
          ? '${index % 3 + 1}'
          : '${(index ~/ 3) % 3 + 1}';
      final repeated = unique == '2' ? '1' : '2';
      final position = level == 1
          ? 0
          : (level == 3
                ? int.parse(unique) % 3
                : level == 4
                ? index % 3
                : level == 5
                ? index % 5
                : index % 3);
      final items = List<String>.filled(level >= 4 ? 5 : 3, repeated)
        ..[position] = unique;
      return ConflictTrial(
        rule: ConflictRule.unique,
        items: items,
        options: const ['1', '2', '3'],
        correct: unique,
      );
  }
}

enum GroupLayout { hexagons, polygons }

typedef BoardPoint = ({double x, double y});

class NumberGroup {
  const NumberGroup(this.cells, this.target, [this.center]);

  final List<int> cells;
  final int target;
  final BoardPoint? center;

  bool matches(List<int?> values) {
    final digits = cells.map((index) => values[index]).toList();
    return digits.every((digit) => digit != null && digit >= 1 && digit <= 9) &&
        digits.toSet().length == cells.length &&
        digits.cast<int>().fold(0, (sum, digit) => sum + digit) == target;
  }
}

class NumberGroups {
  const NumberGroups(this.cells, this.groups, this.givens);

  final List<BoardPoint> cells;
  final List<NumberGroup> groups;
  final Map<int, int> givens;

  bool solves(List<int?> values) =>
      values.length == cells.length &&
      values.every((digit) => digit != null && digit >= 1 && digit <= 9) &&
      givens.entries.every((entry) => values[entry.key] == entry.value) &&
      groups.every((group) => group.matches(values));

  static BoardPoint _hex(int q, int r) => (x: q + r / 2, y: r * 0.8660254038);

  static NumberGroups _honeycomb(
    List<(int, int, int)> clues,
    Map<int, int> givens,
  ) {
    const neighbors = [(1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1), (0, 1)];
    final axial =
        {
          for (final (q, r, _) in clues)
            for (final (dq, dr) in neighbors) (q + dq, r + dr),
        }.toList()..sort((a, b) {
          final row = a.$2.compareTo(b.$2);
          return row != 0 ? row : a.$1.compareTo(b.$1);
        });
    return NumberGroups(
      [for (final (q, r) in axial) _hex(q, r)],
      [
        for (final (q, r, target) in clues)
          NumberGroup(
            [for (final (dq, dr) in neighbors) axial.indexOf((q + dq, r + dr))],
            target,
            _hex(q, r),
          ),
      ],
      givens,
    );
  }

  static final honeycombs = [
    _honeycomb(
      [(0, 0, 32), (2, 0, 30)],
      {0: 9, 2: 7, 3: 6, 4: 6, 6: 3, 7: 3, 9: 4, 10: 8},
    ),
    _honeycomb(
      [(0, 0, 32), (2, 0, 33), (0, 2, 35), (2, 2, 33)],
      {0: 2, 2: 4, 3: 8, 6: 5, 7: 5, 8: 9, 11: 8, 12: 8, 14: 4, 15: 4, 18: 5},
    ),
  ];

  static const polygons = [
    NumberGroups(
      [
        (x: 0, y: 0),
        (x: 1.4, y: 0),
        (x: 2.8, y: 0),
        (x: 0, y: 1.4),
        (x: 1.4, y: 1.4),
        (x: 2.8, y: 1.4),
      ],
      [
        NumberGroup([0, 1, 4, 3], 20),
        NumberGroup([1, 2, 4], 14),
        NumberGroup([2, 5, 4], 16),
      ],
      {0: 2, 2: 3, 3: 7},
    ),
    NumberGroups(
      [
        (x: 0, y: 0),
        (x: 1.4, y: 0),
        (x: 2.8, y: 0),
        (x: 0, y: 1.4),
        (x: 1.4, y: 1.4),
        (x: 2.8, y: 1.4),
        (x: 0, y: 2.8),
        (x: 1.4, y: 2.8),
        (x: 2.8, y: 2.8),
      ],
      [
        NumberGroup([0, 1, 4, 3], 19),
        NumberGroup([1, 2, 4], 10),
        NumberGroup([2, 5, 4], 15),
        NumberGroup([3, 4, 7, 6], 18),
        NumberGroup([4, 5, 8, 7], 28),
      ],
      {0: 7, 2: 2, 6: 3, 8: 9},
    ),
  ];

  static List<NumberGroups> stages(GroupLayout layout) => switch (layout) {
    GroupLayout.hexagons => honeycombs,
    GroupLayout.polygons => polygons,
  };
}

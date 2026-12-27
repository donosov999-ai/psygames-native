import 'logic_model.dart';

List<int> _binary(List<String> rows) => [
  for (final row in rows)
    for (var i = 0; i < row.length; i++) int.parse(row[i]),
];

List<int> _cellsWith(List<int> values, int value) => [
  for (final (i, v) in values.indexed)
    if (v == value) i,
];

List<LogicClue> _edgeCounts(LogicLayout layout, List<int> solution) => [
  for (final (axes, vector) in [
    (layout.rows, (x: 1, y: 0)),
    (layout.columns, (x: 0, y: 1)),
  ])
    for (final line in axes)
      LogicClue(
        line,
        '${total(line.map((i) => solution[i]))}',
        LogicClueKind.edge,
        direction: vector,
        end: true,
      ),
];

LogicPuzzle _streetMap() {
  final layout = LogicLayout.square(5, 5);
  final solution = _binary(['10111', '11101', '01111', '11010', '11111']);
  const clueCells = [0, 3, 6, 9, 11, 16, 18, 22, 24];
  final rules = [
    LogicRule.finalValues(sequence(25, start: 0), (board) {
      final network = components(layout, _cellsWith(board, 1));
      return network.length == 1;
    }),
  ];
  final clues = <LogicClue>[];
  for (final cell in clueCells) {
    final p = layout.cells[cell];
    final lines = <List<int>>[];
    for (final d in const [
      (x: 1, y: 0),
      (x: 0, y: 1),
      (x: -1, y: 0),
      (x: 0, y: -1),
    ]) {
      final line = <int>[];
      for (var x = p.x + d.x, y = p.y + d.y; ; x += d.x, y += d.y) {
        final i = layout.index[(x: x, y: y)];
        if (i == null) break;
        line.add(i);
      }
      lines.add(line);
    }
    final scope = [cell, ...lines.expand((a) => a)];
    int visible(List<int> values) {
      final board = Map.fromIterables(scope, values);
      return 1 +
          total(lines.map((ray) => ray.takeWhile((i) => board[i] == 1).length));
    }

    final count = visible(scope.map((i) => solution[i]).toList());
    clues.add(LogicClue([cell], '$count', LogicClueKind.center));
    rules.add(
      LogicRule.finalValues(scope, (v) => v.first == 1 && visible(v) == count),
    );
  }
  return LogicPuzzle(
    layout: layout,
    domain: const [0, 1],
    solution: solution,
    rules: rules,
    symbols: LogicSymbols.land,
    clues: clues,
    fixed: clueCells.toSet(),
    candidates: sequence(25, start: 0),
  );
}

LogicPuzzle _nurikabe() {
  final layout = LogicLayout.square(5, 5);
  final solution = _binary(['11011', '00000', '10110', '10000', '00111']);
  final clues = {
    for (final island in components(layout, _cellsWith(solution, 1)))
      island.first: island.length,
  };
  return LogicPuzzle(
    layout: layout,
    domain: const [0, 1],
    solution: solution,
    rules: [
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++)
          LogicRule.finalValues([
            y * 5 + x,
            y * 5 + x + 1,
            (y + 1) * 5 + x,
            (y + 1) * 5 + x + 1,
          ], (v) => v.contains(1)),
      LogicRule(sequence(25, start: 0), (board) {
        if (clues.keys.any((i) => board[i] == 0)) return false;
        final land = _cellsWith(board, 1);
        final sea = _cellsWith(board, 0);
        final unknown = _cellsWith(board, unentered);
        final islands = components(layout, land);
        for (final island in islands) {
          final numbers = island.where(clues.containsKey).toList();
          if (numbers.length > 1) return false;
          if (numbers.length == 1 && island.length > clues[numbers.single]!) {
            return false;
          }
          final boundary = island
              .expand(layout.neighbors)
              .any(unknown.contains);
          if (!boundary &&
              (numbers.length != 1 || island.length != clues[numbers.single])) {
            return false;
          }
        }
        for (final possible in components(layout, [...land, ...unknown])) {
          if (total(possible.map((i) => clues[i] ?? 0)) > possible.length) {
            return false;
          }
          if (possible.any(land.contains) && !possible.any(clues.containsKey)) {
            return false;
          }
        }
        final openWater = components(layout, [...sea, ...unknown]);
        return openWater.where((area) => area.any(sea.contains)).length <= 1 &&
            (unknown.isNotEmpty || sea.isNotEmpty);
      }),
    ],
    symbols: LogicSymbols.land,
    clues: [
      for (final e in clues.entries)
        LogicClue([e.key], '${e.value}', LogicClueKind.center),
    ],
    fixed: clues.keys.toSet(),
    candidates: [0, 1, 3, 4, 10, 12, 13, 15, 23, 24, ...sequence(25, start: 0)],
  );
}

LogicPuzzle _clouds() {
  final layout = LogicLayout.square(10, 10);
  const rectangles = [
    (0, 0, 2, 2),
    (3, 0, 3, 2),
    (7, 0, 3, 2),
    (0, 3, 3, 2),
    (4, 3, 2, 2),
    (7, 3, 2, 3),
    (0, 7, 3, 3),
    (5, 7, 4, 2),
  ];
  final solution = [
    for (final p in layout.cells)
      rectangles.any(
            (r) =>
                p.x >= r.$1 &&
                p.x < r.$1 + r.$3 &&
                p.y >= r.$2 &&
                p.y < r.$2 + r.$4,
          )
          ? 1
          : 0,
  ];
  return LogicPuzzle(
    layout: layout,
    domain: const [0, 1],
    solution: solution,
    rules: [
      for (final line in [...layout.rows, ...layout.columns])
        LogicRule(line, (v) {
          final count = total(line.map((i) => solution[i]));
          final clouds = v.where((i) => i == 1).length;
          return clouds <= count &&
              clouds + v.where((i) => i < 0).length >= count;
        }),
      LogicRule.finalValues(sequence(100, start: 0), (board) {
        final clouds = components(layout, _cellsWith(board, 1)).toList();
        if (clouds.length != 8) return false;
        for (final land in clouds) {
          final points = land.map((i) => layout.cells[i]);
          final width = points.map((p) => p.x).toSet().length;
          final height = points.map((p) => p.y).toSet().length;
          if (width < 2 || height < 2 || width * height != land.length) {
            return false;
          }
          for (final i in land) {
            if (layout
                .neighbors(i, corners: true)
                .any((j) => board[j] == 1 && !land.contains(j))) {
              return false;
            }
          }
        }
        return true;
      }),
    ],
    symbols: LogicSymbols.clouds,
    clues: _edgeCounts(layout, solution),
    candidates: [
      3,
      13,
      0,
      11,
      9,
      18,
      22,
      32,
      52,
      43,
      55,
      65,
      74,
      10,
      80,
      91,
      73,
      76,
      78,
      87,
      17,
      38,
      58,
      59,
      42,
      69,
      30,
      56,
      67,
      97,
      82,
      88,
      50,
      24,
      27,
      89,
    ],
  );
}

class RibbonPuzzle extends LogicPuzzle {
  RibbonPuzzle._({
    required super.layout,
    required super.domain,
    required super.solution,
    required super.rules,
    required super.clues,
    required this.strips,
  }) : super(symbols: LogicSymbols.ribbons);

  factory RibbonPuzzle() {
    final layout = LogicLayout.square(5, 5);
    const lengths = {
      0: 3,
      3: 2,
      4: 3,
      5: 3,
      6: 2,
      11: 3,
      16: 2,
      17: 2,
      18: 2,
      19: 2,
      20: 1,
      2: 3,
      12: 3,
      9: 3,
    };
    final strips = <List<int>>[];
    for (final line in [...layout.rows, ...layout.columns]) {
      for (var start = 0; start < line.length; start++) {
        for (var end = start + 1; end <= line.length; end++) {
          final cells = line.sublist(start, end);
          final clues = [for (final i in cells) ?lengths[i]];
          if (clues.isEmpty || clues.any((size) => size != cells.length)) {
            continue;
          }
          if (!strips.any(
            (old) => old.first == cells.first && old.last == cells.last,
          )) {
            strips.add(cells);
          }
        }
      }
    }

    const authorPieces = [
      [0, 1, 2],
      [3, 8],
      [4, 9, 14],
      [5, 10, 15],
      [6, 7],
      [11, 12, 13],
      [16, 21],
      [17, 22],
      [18, 23],
      [19, 24],
      [20],
    ];
    final solution = List.filled(25, unentered);
    for (final band in authorPieces) {
      final id = strips.indexWhere(
        (s) => s.first == band.first && s.last == band.last,
      );
      for (final i in band) {
        solution[i] = id;
      }
    }
    final domain = sequence(strips.length, start: 0);
    return RibbonPuzzle._(
      layout: layout,
      solution: solution,
      domain: domain,
      strips: strips,
      clues: [
        for (final e in lengths.entries)
          LogicClue([e.key], '${e.value}', LogicClueKind.center),
      ],
      rules: [
        LogicRule.finalValues(
          sequence(25, start: 0),
          (values) => domain.every((id) {
            final cells = _cellsWith(values, id);
            return cells.isEmpty || _sameStrip(cells, strips[id]);
          }),
        ),
      ],
    );
  }

  final List<List<int>> strips;

  @override
  List<int> get givens => _blank;

  late final _blank = List<int>.unmodifiable(
    List.filled(solution.length, unentered),
  );

  static bool _sameStrip(List<int> a, List<int> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

  List<int>? place(List<int> values, int a, int b) {
    final start = a < b ? a : b, end = a < b ? b : a;
    final id = strips.indexWhere((s) => s.first == start && s.last == end);
    if (id < 0) return null;
    final strip = strips[id];
    if (strip.any((i) => values[i] != unentered && values[i] != id)) {
      return null;
    }
    final result = [...values];
    for (final i in strip) {
      result[i] = id;
    }
    return result;
  }

  List<int> remove(List<int> values, int cell) => [
    for (final v in values)
      if (v == values[cell]) unentered else v,
  ];

  @override
  bool canRestore(List<int> values) =>
      super.canRestore(values) &&
      domain.every((id) {
        final cells = _cellsWith(values, id);
        return cells.isEmpty || _sameStrip(cells, strips[id]);
      });

  @override
  int countSolutions(List<int> position, {int limit = 2}) {
    if (!canRestore(position)) return 0;
    final unpainted = _cellsWith(position, unentered).toSet();
    int cover(Set<int> remaining, int cap) {
      if (remaining.isEmpty) return 1;
      final first = remaining.first;
      var found = 0;
      for (final strip in strips) {
        if (!strip.contains(first) || !strip.every(remaining.contains)) {
          continue;
        }
        found += cover(remaining.difference(strip.toSet()), cap - found);
        if (found >= cap) break;
      }
      return found;
    }

    return cover(unpainted, limit);
  }
}

final streetMap = _streetMap();
final nurikabe = _nurikabe();
final cloudPuzzle = _clouds();
final ribbonPuzzle = RibbonPuzzle();

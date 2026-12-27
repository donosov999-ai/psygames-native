import 'dart:math';

import 'logic_course_seeds.dart';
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

LogicPuzzle _streetMap([int level = 1]) {
  final n = level == 1 || level >= 5 ? 5 : 4;
  final layout = LogicLayout.square(n, n);
  final random = Random(81019 + level);
  final order = sequence(n * n, start: 0)..shuffle(random);
  final solution = level == 1
      ? _binary(['10111', '11101', '01111', '11010', '11111'])
      : List.filled(n * n, 1);
  if (level != 1) {
    for (final i in order.take(n + level ~/ 2)) {
      solution[i] = 0;
      if (components(layout, _cellsWith(solution, 1)).length != 1) {
        solution[i] = 1;
      }
    }
  }
  final clueCells = level == 1
      ? const [0, 3, 6, 9, 11, 16, 18, 22, 24]
      : order.where((i) => solution[i] == 1).take(n + 2).toList();
  final rules = [
    LogicRule.finalValues(sequence(n * n, start: 0), (board) {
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
    candidates: level == 1
        ? sequence(25, start: 0)
        : order.take(9 + level * 2).toList(),
  );
}

LogicPuzzle _nurikabe([int level = 1]) {
  final (rows, anchors) = level == 1
      ? (
          const ['11011', '00000', '10110', '10000', '00111'],
          const <int, int>{},
        )
      : islandThemes[level - 2];
  final n = rows.length;
  final layout = LogicLayout.square(n, n);
  final solution = _binary(rows);
  final clues = level == 1
      ? {
          for (final island in components(layout, _cellsWith(solution, 1)))
            island.first: island.length,
        }
      : anchors;
  return LogicPuzzle(
    layout: layout,
    domain: const [0, 1],
    solution: solution,
    rules: [
      for (var y = 0; y < n - 1; y++)
        for (var x = 0; x < n - 1; x++)
          LogicRule.finalValues([
            y * n + x,
            y * n + x + 1,
            (y + 1) * n + x,
            (y + 1) * n + x + 1,
          ], (v) => v.contains(1)),
      LogicRule(sequence(n * n, start: 0), (board) {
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
    candidates: level == 1
        ? [0, 1, 3, 4, 10, 12, 13, 15, 23, 24, ...sequence(25, start: 0)]
        : (sequence(n * n, start: 0)..shuffle(Random(16001 + level)))
              .where((i) => !clues.containsKey(i))
              .take(9 + level * 2)
              .toList(),
  );
}

LogicPuzzle _clouds([int level = 1]) {
  final layout = LogicLayout.square(10, 10);
  final random = Random(105123 + level);
  const original = [
    (0, 0, 2, 2),
    (3, 0, 3, 2),
    (7, 0, 3, 2),
    (0, 3, 3, 2),
    (4, 3, 2, 2),
    (7, 3, 2, 3),
    (0, 7, 3, 3),
    (5, 7, 4, 2),
  ];
  final rectangles = level == 1 ? original : _cloudRectangles(random, level);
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
    candidates: level == 1
        ? [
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
          ]
        : (sequence(
            100,
            start: 0,
          )..shuffle(random)).take(25 + 4 * level).toList(),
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

  factory RibbonPuzzle({int level = 1}) {
    if (level != 1) return _ribbonAt(level);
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
    return RibbonPuzzle._fromPieces(5, lengths, authorPieces);
  }

  factory RibbonPuzzle._fromPieces(
    int n,
    Map<int, int> lengths,
    List<List<int>> authorPieces,
  ) {
    final layout = LogicLayout.square(n, n);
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

    final solution = List.filled(n * n, unentered);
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
          sequence(n * n, start: 0),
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

LogicPuzzle shapedLogicAt(String id, int level) => switch (id) {
  '016' => _nurikabe(level),
  '081' => _streetMap(level),
  '096' => RibbonPuzzle(level: level),
  '105' => _clouds(level),
  _ => throw ArgumentError.value(id, 'id'),
};

List<(int, int, int, int)> _cloudRectangles(Random random, int level) {
  final shapes = [
    for (var h = 2; h <= 3; h++)
      for (var w = 2; w <= 3; w++)
        for (var y = 0; y + h <= 10; y++)
          for (var x = 0; x + w <= 10; x++) (x, y, w, h),
  ];
  for (var attempt = 0; attempt < 300; attempt++) {
    shapes.shuffle(random);
    final selected = <(int, int, int, int)>[];
    for (final shape in shapes) {
      final (x, y, w, h) = shape;
      if (selected.any((other) {
        final (a, b, c, d) = other;
        return x <= a + c && y <= b + d && a <= x + w && b <= y + h;
      })) {
        continue;
      }
      selected.add(shape);
      if (selected.length == 8) return selected;
    }
  }
  throw StateError('Missing cloud layout $level');
}

RibbonPuzzle _ribbonAt(int level) {
  final n = level < 4 ? 4 : 5;
  final random = Random(96017 + level);
  for (var attempt = 0; attempt < 100; attempt++) {
    final remaining = sequence(n * n, start: 0).toSet();
    final strips = <List<int>>[];
    while (remaining.isNotEmpty) {
      final first = remaining.first;
      final options = [
        for (final stride in [1, n])
          for (var size = 2; size <= 4; size++)
            if ((stride == 1 ? first % n : first ~/ n) + size <= n)
              [for (var i = 0; i < size; i++) first + stride * i],
      ].where((strip) => strip.every(remaining.contains)).toList();
      final strip = options.isEmpty
          ? [first]
          : options[random.nextInt(options.length)];
      remaining.removeAll(strip);
      strips.add(strip);
    }
    if (strips.where((strip) => strip.length > 1).length < n) continue;
    final clues = {
      for (final strip in strips)
        for (final cell in strip) cell: strip.length,
    };
    for (final cell in (clues.keys.toList()..shuffle(random))) {
      if (strips.any(
        (strip) =>
            strip.contains(cell) && strip.where(clues.containsKey).length == 1,
      )) {
        continue;
      }
      final old = clues.remove(cell)!;
      final puzzle = RibbonPuzzle._fromPieces(n, clues, strips);
      if (puzzle.countSolutions(puzzle.givens) != 1) clues[cell] = old;
    }
    final puzzle = RibbonPuzzle._fromPieces(n, clues, strips);
    if (puzzle.countSolutions(puzzle.givens) == 1) return puzzle;
  }
  throw StateError('Missing ribbon layout $level');
}

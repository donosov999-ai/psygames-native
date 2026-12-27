import 'logic_course_seeds.dart';
import 'logic_model.dart';

class MagicPiecesPuzzle extends LogicPuzzle {
  MagicPiecesPuzzle._({
    required super.layout,
    required super.solution,
    required super.domain,
    required super.rules,
    required super.candidates,
    required this.boardLayout,
    required this.pieces,
    required this.printed,
    required this.shape,
  }) : super(symbols: LogicSymbols.pieces);

  factory MagicPiecesPuzzle({int level = 1}) {
    const original = [
      [3, 6, 7, 8, 9, 1, 2, 4, 5],
      [6, 9, 1, 2, 3, 4, 5, 7, 8],
      [9, 3, 4, 5, 6, 7, 8, 1, 2],
    ];
    final (shape, pieces) = level == 1
        ? (originalShape, original)
        : magicPieceThemes[level - 2];
    final board = LogicLayout([
      for (var row = 0; row < 3; row++)
        for (var col = 0; col < 3; col++)
          for (final p in shape) (x: p.x + 3 * col, y: p.y + 3 * row),
    ]);
    // Identical copies are interchangeable. Codes identify the printed pattern,
    // while the inventory tracks how many physical copies are available.
    const solution = [0, 1, 2, 1, 2, 0, 2, 0, 1];
    const extraClues = [
      [8, 18, 38, 55, 72],
      [1, 12, 27, 47, 68],
      [7, 20, 49, 75],
      [5, 31, 46],
    ];
    final printed = level == 1
        ? const {0: 3, 21: 5, 42: 8, 71: 5}
        : {
            for (final i in extraClues[level - 2])
              i: pieces[solution[i ~/ shape.length]][i % shape.length],
          };
    final rules = [
      LogicRule(
        sequence(9, start: 0),
        (v) => [
          0,
          1,
          2,
        ].every((kind) => v.where((code) => code == kind).length <= 3),
      ),
      for (final (i, value) in printed.entries.map((e) => (e.key, e.value)))
        LogicRule.finalValues([
          i ~/ shape.length,
        ], (v) => pieces[v.single][i % shape.length] == value),
      for (final line in [...board.rows, ...board.columns])
        _pieceLine(line, pieces, shape.length),
    ];
    return MagicPiecesPuzzle._(
      layout: LogicLayout.square(3, 3),
      domain: const [0, 1, 2],
      solution: solution,
      rules: rules,
      candidates: const [7, 2, 0, 3, 8, 6, 4, 1, 5],
      boardLayout: board,
      pieces: pieces,
      printed: printed,
      shape: shape,
    );
  }

  static const originalShape = [
    (x: 2, y: 0),
    (x: 1, y: 1),
    (x: 2, y: 1),
    (x: 3, y: 1),
    (x: 0, y: 2),
    (x: 1, y: 2),
    (x: 2, y: 2),
    (x: 0, y: 3),
    (x: 1, y: 3),
  ];
  final LogicLayout boardLayout;
  final List<LogicPoint> shape;
  final List<List<int>> pieces;
  final Map<int, int> printed;

  late final slots = [
    for (var i = 0; i < solution.length; i++)
      sequence(shape.length, start: i * shape.length),
  ];

  int? digitAt(List<int> values, int cell) {
    final id = values[cell ~/ shape.length];
    return id == unentered ? printed[cell] : pieces[id][cell % shape.length];
  }

  int remaining(List<int> values, int id) =>
      3 - values.where((p) => p == id).length;

  @override
  bool canRestore(List<int> values) =>
      super.canRestore(values) &&
      domain.every((id) => remaining(values, id) >= 0);
}

LogicRule _pieceLine(List<int> line, List<List<int>> pieces, int tileSize) {
  final slots = line.map((i) => i ~/ tileSize).toSet().toList();
  return LogicRule(slots, (values) {
    final board = Map.fromIterables(slots, values);
    final digits = [
      for (final i in line)
        if (board[i ~/ tileSize] case final int code)
          if (code != unentered) pieces[code][i % tileSize],
    ];
    return LogicRule.distinct(digits);
  });
}

final magicPieces = MagicPiecesPuzzle();

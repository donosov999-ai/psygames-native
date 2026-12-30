import 'dart:typed_data';

/// Петли чемпионатных задач: сетка, запись хода и разбор линии.
/// Файл не знает о Flutter: им же пользуется генератор досок
/// `tools/gen_world_loops.dart`, поэтому проверка у игры и у банка одна.

/// Стороны: вверх 1, вправо 2, вниз 4, влево 8.
const loopUp = 1, loopRight = 2, loopDown = 4, loopLeft = 8;

int loopOpposite(int side) => switch (side) {
  loopUp => loopDown,
  loopDown => loopUp,
  loopLeft => loopRight,
  _ => loopLeft,
};

int sideOf(String arrow) => switch (arrow) {
  'u' => loopUp,
  'r' => loopRight,
  'd' => loopDown,
  _ => loopLeft,
};

/// Прямоугольная сетка узлов. Ход игрока — набор рёбер между соседями, бит на
/// ребро: сначала горизонтальные построчно, затем вертикальные. Поле до 6×6
/// (60 рёбер) целиком помещается в одно число.
final class LoopGrid {
  LoopGrid(this.w, this.h);

  final int w, h;
  int get size => w * h;
  int get _horizontal => (w - 1) * h;
  int get edgeCount => _horizontal + w * (h - 1);

  int rightEdge(int cell) => cell ~/ w * (w - 1) + cell % w;
  int downEdge(int cell) => _horizontal + cell;

  (int, int) ends(int edge) {
    if (edge < _horizontal) {
      final a = edge ~/ (w - 1) * w + edge % (w - 1);
      return (a, a + 1);
    }
    final a = edge - _horizontal;
    return (a, a + w);
  }

  /// Ребро между соседями или -1.
  int between(int a, int b) {
    final low = a < b ? a : b, high = a < b ? b : a;
    if (high - low == w) return downEdge(low);
    if (high - low == 1 && low ~/ w == high ~/ w) return rightEdge(low);
    return -1;
  }

  int step(int cell, int side) => switch (side) {
    loopUp => cell >= w ? cell - w : -1,
    loopDown => cell + w < size ? cell + w : -1,
    loopLeft => cell % w > 0 ? cell - 1 : -1,
    _ => cell % w + 1 < w ? cell + 1 : -1,
  };

  Iterable<int> neighbours(int cell) => [
    for (final side in const [loopUp, loopRight, loopDown, loopLeft])
      if (step(cell, side) case final next when next >= 0) next,
  ];

  /// Клетки луча, не считая исходной.
  Iterable<int> ray(int cell, int side) sync* {
    for (var at = step(cell, side); at >= 0; at = step(at, side)) {
      yield at;
    }
  }

  Uint8List masks(int edges) {
    // Рёбра большего поля не входят в одно число.
    assert(edgeCount <= 62);
    final masks = Uint8List(size);
    for (var rest = edges; rest != 0; rest &= rest - 1) {
      final edge = (rest & -rest).bitLength - 1;
      final (a, b) = ends(edge);
      if (b - a == 1) {
        masks[a] |= loopRight;
        masks[b] |= loopLeft;
      } else {
        masks[a] |= loopDown;
        masks[b] |= loopUp;
      }
    }
    return masks;
  }
}

int sidesIn(int mask) =>
    (mask & 1) + (mask >> 1 & 1) + (mask >> 2 & 1) + (mask >> 3 & 1);

bool isStraight(int mask) =>
    mask == loopUp | loopDown || mask == loopLeft | loopRight;

/// Одна замкнутая линия. [order] — обход по узлам; узел пересечения стоит в нём
/// дважды. Две петли, хвост или развилка сюда не попадают: [read] вернёт null.
final class LoopTrace {
  LoopTrace._(this.grid, this.edges, this.mask, this.order, this.out);

  final LoopGrid grid;
  final int edges;
  final Uint8List mask;
  final List<int> order;

  /// Сторона, в которую линия выходит из узла на каждом шаге обхода.
  final List<int> out;

  int get length => order.length;
  bool visits(int cell) => mask[cell] != 0;
  bool turnAt(int i) => out[i] != out[(i + length - 1) % length];

  /// Рёбер от шага [i] до ближайшего поворота вперёд.
  int ahead(int i) {
    var n = 1;
    while (n < length && !turnAt((i + n) % length)) {
      n++;
    }
    return n;
  }

  int behind(int i) {
    var n = 1;
    while (n < length && !turnAt((i - n + length) % length)) {
      n++;
    }
    return n;
  }

  /// [cross] — узлы, где линия вправе пройти дважды. При [bend] двойной проход
  /// состоит из двух поворотов, иначе из двух прямых.
  static LoopTrace? read(
    LoopGrid grid,
    int edges, {
    Set<int> cross = const {},
    bool bend = false,
  }) => all(grid, edges, cross: cross, bend: bend).firstOrNull;

  static Iterable<LoopTrace> all(
    LoopGrid grid,
    int edges, {
    Set<int> cross = const {},
    bool bend = false,
  }) sync* {
    if (edges == 0) return;
    final mask = grid.masks(edges);
    final doubles = <int>[];
    var start = -1, steps = 0;
    for (var cell = 0; cell < grid.size; cell++) {
      final degree = sidesIn(mask[cell]);
      if (degree == 0) continue;
      steps += degree ~/ 2;
      if (degree == 4 && cross.contains(cell)) {
        doubles.add(cell);
      } else if (degree != 2) {
        return;
      } else if (start < 0) {
        start = cell;
      }
    }
    if (start < 0) return;
    final variants = bend ? 1 << doubles.length : 1;
    for (var pick = 0; pick < variants; pick++) {
      final order = <int>[], out = <int>[];
      var at = start;
      var side = mask[start] & -mask[start];
      do {
        order.add(at);
        out.add(side);
        at = grid.step(at, side);
        final from = loopOpposite(side);
        if (mask[at] == 15) {
          if (!bend) {
            side = loopOpposite(from);
          } else {
            // Две непересекающиеся пары: верх-право с низ-лево либо наоборот.
            final flipped = pick >> doubles.indexOf(at) & 1 == 1;
            side = switch (from) {
              loopUp => flipped ? loopLeft : loopRight,
              loopRight => flipped ? loopDown : loopUp,
              loopDown => flipped ? loopRight : loopLeft,
              _ => flipped ? loopUp : loopDown,
            };
          }
        } else {
          side = mask[at] ^ from;
        }
      } while ((at != start) && order.length <= steps);
      if (at == start && order.length == steps) {
        yield LoopTrace._(grid, edges, mask, order, out);
      }
    }
  }
}

/// Подсказка. [at] — узел, клетка между узлами (для задач по точкам), ребро
/// либо любой узел области: что именно, решает [kind].
final class LoopClue {
  const LoopClue(this.kind, this.at, {this.n = -1, this.text = ''});

  final String kind, text;
  final int at, n;

  String encode() => '$kind:$at:$n:$text';
  static LoopClue decode(String row) {
    final part = row.split(':');
    return LoopClue(
      part[0],
      int.parse(part[1]),
      n: int.parse(part[2]),
      text: part[3],
    );
  }
}

final class LoopBoard {
  LoopBoard({
    required int w,
    required int h,
    this.regions = '',
    this.shaded = const {},
    this.blocked = const {},
    this.clues = const [],
    this.words = const [],
    this.number = 0,
    this.solution = 0,
  }) : grid = LoopGrid(w, h);

  /// `6x5|regions|shaded|blocked|clue clue|word word|number|solution`
  factory LoopBoard.parse(String row) {
    final part = row.split('|');
    final size = part[0].split('x');
    Set<int> cells(String s) =>
        s.isEmpty ? const {} : s.split(',').map(int.parse).toSet();
    List<String> list(String s) => s.isEmpty ? const [] : s.split(' ');
    return LoopBoard(
      w: int.parse(size[0]),
      h: int.parse(size[1]),
      regions: part[1],
      shaded: cells(part[2]),
      blocked: cells(part[3]),
      clues: [for (final clue in list(part[4])) LoopClue.decode(clue)],
      words: list(part[5]),
      number: int.parse(part[6]),
      solution: int.parse(part[7], radix: 36),
    );
  }

  String encode() => [
    '${grid.w}x${grid.h}',
    regions,
    shaded.join(','),
    blocked.join(','),
    clues.map((clue) => clue.encode()).join(' '),
    words.join(' '),
    '$number',
    solution.toRadixString(36),
  ].join('|');

  final LoopGrid grid;

  /// Буква области для каждого узла, точка — вне областей.
  final String regions;

  /// Особые клетки: лёд, огонь, вода, серые знаки.
  final Set<int> shaded;
  final Set<int> blocked;
  final List<LoopClue> clues;
  final List<String> words;
  final int number;

  /// Петля, найденная перебором; нужна только подсказке и пробам.
  final int solution;

  late final Map<String, List<int>> regionCells = () {
    final cells = <String, List<int>>{};
    for (var i = 0; i < regions.length; i++) {
      if (regions[i] != '.') (cells[regions[i]] ??= []).add(i);
    }
    return cells;
  }();

  /// Связные куски особых клеток.
  late final List<List<int>> patches = () {
    final left = shaded.toSet();
    final found = <List<int>>[];
    while (left.isNotEmpty) {
      final patch = [left.first];
      left.remove(patch.first);
      for (var i = 0; i < patch.length; i++) {
        for (final next in grid.neighbours(patch[i])) {
          if (left.remove(next)) patch.add(next);
        }
      }
      found.add(patch..sort());
    }
    return found;
  }();

  LoopBoard copyWith({String? regions, List<LoopClue>? clues, int? solution}) =>
      LoopBoard(
        w: grid.w,
        h: grid.h,
        regions: regions ?? this.regions,
        shaded: shaded,
        blocked: blocked,
        clues: clues ?? this.clues,
        words: words,
        number: number,
        solution: solution ?? this.solution,
      );
}

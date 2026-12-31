import 'model.dart';
import 'regions.dart' show freeCell, joinsOf, regionList, takeCell;

/// Ход игрока. Линии и области живут в [edges], числа и закраска — в [cells].
final class WorldState {
  const WorldState({this.edges = 0, this.cells = const []});
  final int edges;
  final List<int> cells;

  WorldState withCell(int cell, int value) =>
      WorldState(edges: edges, cells: [...cells]..[cell] = value);

  bool same(WorldState other) {
    if (edges != other.edges || cells.length != other.cells.length) {
      return false;
    }
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != other.cells[i]) return false;
    }
    return true;
  }
}

/// Что нарисовано на клетках помимо подсказок.
enum WorldInk {
  line,
  regions,
  numbers,
  dashes,
  slashes,
  shade,
  stones,
  trail,
  knot,
}

/// Один режим чемпионатных задач. Экран, разбор, превью и генератор знают
/// только этот интерфейс.
abstract interface class WorldMode implements Enum {
  /// Номер строки ведомости 77 позиций.
  String get ww;
  String get slug;
  String get route;
  String get gameId;
  String get titleKey;
  String get ruleKey;

  /// Подсказка под полем: каким жестом делается ход.
  String get cueKey;
  WorldInk get ink;

  /// Линия идёт по точкам между клетками, а не по центрам клеток.
  bool get dots;

  WorldState start(LoopBoard b);
  WorldState answer(LoopBoard b);

  /// Доска доведена до вида, который пора проверять.
  bool isReady(LoopBoard b, WorldState s);
  bool isSolved(LoopBoard b, WorldState s);

  /// Номера подсказок, которым ход противоречит.
  List<int> brokenClues(LoopBoard b, WorldState s);

  /// Клетки, ломающие саму механику.
  Set<int> brokenCells(LoopBoard b, WorldState s);

  /// Палец прошёл из клетки в соседнюю. [draw] — рисует жест или стирает;
  /// null у первого участка, тогда решает он сам.
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  );

  /// Нажатие. null — клетка просто получает пометку. [picked] — выбранная
  /// клетка; второе значение — какая выбрана после хода.
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked);

  /// Ходы от пустого поля до ответа: по ним идут разбор и подсказка.
  List<WorldState Function(WorldState)> steps(LoopBoard b);

  /// Следующая верная правка из текущего положения.
  WorldState hint(LoopBoard b, WorldState s);
}

/// Режимы, где ведут линию.
mixin LineMode implements WorldMode {
  bool ready(LoopBoard b, int edges);
  bool solved(LoopBoard b, int edges);
  List<int> broken(LoopBoard b, int edges);

  /// Участки ответа в том порядке, в котором их рисует разбор.
  List<int> drawing(LoopBoard b) => [
    for (var rest = b.solution; rest != 0; rest &= rest - 1) rest & -rest,
  ];

  @override
  String get cueKey => 'worldLoopCue';
  @override
  WorldInk get ink => WorldInk.line;
  @override
  bool get dots => false;
  @override
  WorldState start(LoopBoard b) => const WorldState();
  @override
  WorldState answer(LoopBoard b) => WorldState(edges: b.solution);
  @override
  bool isReady(LoopBoard b, WorldState s) => ready(b, s.edges);
  @override
  bool isSolved(LoopBoard b, WorldState s) => solved(b, s.edges);
  @override
  List<int> brokenClues(LoopBoard b, WorldState s) => broken(b, s.edges);
  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) => const {};

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) {
    final edge = b.grid.between(from, to);
    if (edge < 0 || b.blocked.contains(from) || b.blocked.contains(to)) {
      return null;
    }
    final bit = 1 << edge;
    final paint = draw ?? s.edges & bit == 0;
    return (WorldState(edges: paint ? s.edges | bit : s.edges & ~bit), paint);
  }

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) =>
      null;

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) => [
    for (final bit in drawing(b)) (s) => WorldState(edges: s.edges | bit),
  ];

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final extra = s.edges & ~b.solution;
    if (extra != 0) return WorldState(edges: s.edges & ~(extra & -extra));
    final order = drawing(b);
    final have = order.indexWhere((bit) => s.edges & bit != 0);
    for (var i = 0; i < order.length; i++) {
      final bit = order[((have < 0 ? 0 : have) + i) % order.length];
      if (s.edges & bit == 0) return WorldState(edges: s.edges | bit);
    }
    return s;
  }
}

/// Режимы, где поле режут на области: палец растягивает область.
mixin RegionMode implements WorldMode {
  bool ready(LoopBoard b, int joins);
  bool solved(LoopBoard b, int joins);
  List<int> broken(LoopBoard b, int joins);

  @override
  String get cueKey => 'worldRegionCue';
  @override
  WorldInk get ink => WorldInk.regions;
  @override
  bool get dots => false;
  @override
  WorldState start(LoopBoard b) => const WorldState();
  @override
  WorldState answer(LoopBoard b) => WorldState(edges: b.solution);
  @override
  bool isReady(LoopBoard b, WorldState s) => ready(b, s.edges);
  @override
  bool isSolved(LoopBoard b, WorldState s) => solved(b, s.edges);
  @override
  List<int> brokenClues(LoopBoard b, WorldState s) => broken(b, s.edges);
  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) => const {};

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) => (WorldState(edges: takeCell(b.grid, s.edges, from, to)), true);

  /// Нажатие вынимает клетку из области.
  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) =>
      (WorldState(edges: freeCell(b.grid, s.edges, cell)), null);

  WorldState _whole(LoopBoard b, WorldState s, List<int> region) {
    var joins = s.edges;
    for (final c in region) {
      joins = freeCell(b.grid, joins, c);
    }
    return WorldState(edges: joins | joinsOf(b.grid, region));
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) => [
    for (final region in regionList(b.grid, b.solution))
      if (region.length > 1) (s) => _whole(b, s, region),
  ];

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    for (final region in regionList(b.grid, b.solution)) {
      final next = _whole(b, s, region);
      if (next.edges != s.edges) return next;
    }
    return s;
  }
}

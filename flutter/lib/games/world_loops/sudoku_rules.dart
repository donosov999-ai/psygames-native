import 'mode.dart';
import 'model.dart';

part 'sudoku_conditions.dart';
part 'sudoku_free.dart';

/// Классическое судоку 9×9 с одним условием сверху. Условие записано один раз,
/// в [SudokuJudge]: по нему играет экран и доказывается единственность.
///
/// Ход: первые клетки [WorldState.cells] — цифры, вторая половина — пометки
/// карандашом, по биту на цифру.
enum SudokuRule implements WorldMode {
  entropic('WW-323', 'sudoku-entropic', 'Entropic'),
  missingArrow('WW-416', 'sudoku-missing-arrow', 'MissingArrow'),
  missingThermo('WW-417', 'sudoku-missing-thermo', 'MissingThermo'),
  noThree('WW-423', 'sudoku-no-three', 'NoThree'),
  apartLine('WW-424', 'sudoku-apart-line', 'ApartLine'),
  tunnel('WW-354', 'sudoku-tunnel', 'Tunnel'),
  slot('WW-343', 'sudoku-slot', 'Slot'),
  trishula('WW-353', 'sudoku-trishula', 'Trishula'),
  consecutive('WW-375', 'sudoku-consecutive', 'Consecutive'),
  transparent('WW-352', 'sudoku-transparent', 'Transparent'),
  termination('WW-348', 'sudoku-termination', 'Termination'),
  squares('WW-336', 'sudoku-squares', 'Squares'),
  enemies('WW-322', 'sudoku-enemies', 'Enemies'),
  friends('WW-328', 'sudoku-friends', 'Friends'),
  sameNeighbours('WW-447', 'sudoku-same-neighbours', 'SameNeighbours'),
  mirror('WW-332', 'sudoku-mirror', 'Mirror'),
  escape('WW-324', 'sudoku-escape', 'Escape'),
  diagonalApart('WW-378', 'sudoku-diagonal-apart', 'DiagonalApart'),
  search6('WW-451', 'sudoku-search-6', 'Search6'),
  weighted('WW-356', 'sudoku-weighted', 'Weighted'),
  sandwich('WW-389', 'sudoku-even-sandwich', 'Sandwich'),
  outside('WW-431', 'sudoku-outside', 'Outside'),
  outside234('WW-430', 'sudoku-outside-234', 'Outside234'),
  antiOutside('WW-364', 'sudoku-anti-outside', 'AntiOutside'),
  firstParity('WW-393', 'sudoku-first-parity', 'FirstParity'),
  beforeNine('WW-371', 'sudoku-before-nine', 'BeforeNine'),
  maximin('WW-414', 'sudoku-maximin', 'Maximin'),
  minimax('WW-415', 'sudoku-minimax', 'Minimax'),
  nextNine('WW-421', 'sudoku-next-to-nine', 'NextNine'),
  nextX('WW-422', 'sudoku-next-to-x', 'NextX'),
  distances('WW-383', 'sudoku-distances', 'Distances'),
  unordered('WW-466', 'sudoku-unordered-distances', 'Unordered'),
  primeRun('WW-438', 'sudoku-prime-run', 'PrimeRun'),
  indexOne('WW-400', 'sudoku-index-to-one', 'IndexOne'),
  magicSword('WW-411', 'sudoku-magic-sword', 'MagicSword'),
  rossini('WW-445', 'sudoku-rossini', 'Rossini'),
  pole('WW-437', 'sudoku-pole-position', 'Pole'),
  antiDiagonal('WW-363', 'sudoku-anti-diagonal', 'AntiDiagonal'),
  multiDiagonal('WW-418', 'sudoku-multi-diagonal', 'MultiDiagonal'),
  queen('WW-441', 'sudoku-queen', 'Queen'),
  disguisedQueen('WW-381', 'sudoku-disguised-queen', 'DisguisedQueen'),
  antiWindoku('WW-365', 'sudoku-anti-windoku', 'AntiWindoku'),
  labyrinth('WW-427', 'sudoku-odd-labyrinth', 'Labyrinth'),
  ticTacToe('WW-464', 'sudoku-tic-tac-toe', 'TicTacToe'),
  fractal('WW-395', 'sudoku-fractal', 'Fractal'),
  touchy('WW-465', 'sudoku-touchy', 'Touchy'),
  topBottom('WW-455', 'sudoku-top-bottom', 'TopBottom'),
  parityDomino('WW-380', 'sudoku-parity-domino', 'ParityDomino'),
  inequality('WW-402', 'sudoku-inequality', 'Inequality'),
  relation('WW-442', 'sudoku-relation-parity', 'Relation'),
  repeated('WW-444', 'sudoku-repeated-neighbours', 'Repeated'),
  battenburg('WW-370', 'sudoku-battenburg', 'Battenburg'),
  differences('WW-379', 'sudoku-differences', 'Differences'),
  exclusion('WW-390', 'sudoku-exclusion', 'Exclusion'),
  equalSums('WW-388', 'sudoku-equal-sums', 'EqualSums'),
  plusMinus('WW-339', 'sudoku-plus-minus', 'PlusMinus'),
  dotSum('WW-386', 'sudoku-dot-sum', 'DotSum'),
  products('WW-419', 'sudoku-multiplication', 'Products'),
  divisor('WW-385', 'sudoku-divisor-pairs', 'Divisor'),
  diagonalBars('WW-377', 'sudoku-diagonal-consecutive', 'DiagonalBars'),
  sameParity('WW-360', 'sudoku-same-parity', 'SameParity'),
  antiXv('WW-366', 'sudoku-anti-xv', 'AntiXv'),
  fortress('WW-394', 'sudoku-fortress', 'Fortress'),
  sameProduct('WW-448', 'sudoku-same-product', 'SameProduct'),
  sameSum('WW-449', 'sudoku-same-sum', 'SameSum'),
  sequences('WW-456', 'sudoku-sequences', 'Sequences'),
  upperRight('WW-467', 'sudoku-upper-right', 'UpperRight'),
  selfJoint('WW-453', 'sudoku-self-joint', 'SelfJoint'),
  alive('WW-425', 'sudoku-number-five', 'Alive'),
  disparity('WW-420', 'sudoku-disparity', 'Disparity'),
  leader('WW-369', 'sudoku-attack-leader', 'Leader'),
  insideTowers('WW-405', 'sudoku-inside-skyscraper', 'InsideTowers'),
  pointing('WW-436', 'sudoku-pointing-digits', 'Pointing'),
  pointNext('WW-435', 'sudoku-point-to-next', 'PointNext'),
  sumDetector('WW-462', 'sudoku-sum-detector', 'SumDetector'),
  hundred('WW-330', 'sudoku-hundred', 'Hundred'),
  hundredDisjoint('WW-382', 'sudoku-hundred-disjoint', 'HundredDisjoint'),
  hundredEdge('WW-387', 'sudoku-hundred-edge', 'HundredEdge'),
  hundredDiagonal('WW-362', 'sudoku-hundred-anti-diagonal', 'HundredDiagonal'),
  hundredOutside('WW-429', 'sudoku-hundred-outside', 'HundredOutside'),
  hundredInequality('WW-401', 'sudoku-hundred-inequality', 'HundredInequality'),
  hundredSequence('WW-454', 'sudoku-hundred-sequence', 'HundredSequence'),
  hundredTowers('WW-458', 'sudoku-hundred-skyscraper', 'HundredTowers'),
  coded('WW-374', 'sudoku-coded', 'Coded'),

  // Свободная сетка: размер, пустоты и области записаны в доске.
  parityLines('WW-433', 'sudoku-parity-lines', 'ParityLines'),
  index258('WW-358', 'sudoku-index-258', 'Index258'),
  letterSpots('WW-446', 'sudoku-letter-spots', 'LetterSpots'),
  extraZone('WW-392', 'sudoku-extra-zone', 'ExtraZone'),
  searchNine('WW-452', 'sudoku-search-9', 'SearchNine'),
  threeUp('WW-359', 'sudoku-three-up', 'ThreeUp'),
  pointingEvens('WW-373', 'sudoku-pointing-evens', 'PointingEvens'),
  pyramids('WW-440', 'sudoku-pyramids', 'Pyramids'),
  clocks('WW-319', 'sudoku-clocks', 'Clocks'),
  fractions('WW-327', 'sudoku-fractions', 'Fractions'),
  names('WW-460', 'sudoku-names', 'Names'),
  zeroDots('WW-357', 'sudoku-zero-dots', 'ZeroDots'),
  zeroArrow('WW-368', 'sudoku-zero-arrow', 'ZeroArrow'),
  shapes('WW-342', 'sudoku-shapes', 'Shapes'),
  toroidal('WW-351', 'sudoku-toroidal', 'Toroidal'),
  shifted('WW-457', 'sudoku-shifted-boxes', 'Shifted'),
  surplus('WW-347', 'sudoku-surplus', 'Surplus'),
  deficit('WW-376', 'sudoku-deficit', 'Deficit'),
  wideTiles('WW-350', 'sudoku-wide-tiles', 'WideTiles'),
  expanded('WW-391', 'sudoku-expanded', 'Expanded'),
  tenBoxes('WW-463', 'sudoku-ten-boxes', 'TenBoxes'),
  greySums('WW-461', 'sudoku-grey-sums', 'GreySums'),
  eight('WW-335', 'sudoku-eight-of-nine', 'Eight'),
  eightSquares('WW-434', 'sudoku-eight-squares', 'EightSquares'),
  eightResults('WW-367', 'sudoku-eight-results', 'EightResults'),
  eightQuotients('WW-384', 'sudoku-eight-quotients', 'EightQuotients'),
  eightProducts('WW-439', 'sudoku-eight-products', 'EightProducts'),
  eightCages('WW-410', 'sudoku-eight-cages', 'EightCages'),
  pips('WW-338', 'sudoku-pips', 'Pips'),
  halfCells('WW-329', 'sudoku-half-cells', 'HalfCells'),
  halfOutside('WW-398', 'sudoku-half-outside', 'HalfOutside'),
  halfThermo('WW-399', 'sudoku-half-thermo', 'HalfThermo'),
  halfCages('WW-397', 'sudoku-half-cages', 'HalfCages'),
  flower('WW-326', 'sudoku-flower', 'Flower'),
  mastermind('WW-318', 'sudoku-mastermind', 'Mastermind'),
  diceLink('WW-396', 'sudoku-dice-link', 'DiceLink'),
  spotOne('WW-344', 'sudoku-spot-one', 'SpotOne'),
  layers('WW-346', 'sudoku-layers', 'Layers'),
  overlaid('WW-355', 'sudoku-overlaid', 'Overlaid'),
  samuraiMix('WW-450', 'sudoku-samurai-mix', 'SamuraiMix'),
  disjoint('WW-459', 'sudoku-disjoint', 'Disjoint'),
  chain('WW-468', 'sudoku-chain', 'Chain'),
  ring('WW-341', 'sudoku-turning-ring', 'Ring'),
  patchwork('WW-334', 'sudoku-patchwork', 'Patchwork'),
  donor('WW-412', 'sudoku-donor', 'Donor'),
  pieceDots('WW-403', 'sudoku-piece-dots', 'PieceDots'),
  pieceNext('WW-404', 'sudoku-piece-next', 'PieceNext'),
  pieceSquares('WW-406', 'sudoku-piece-squares', 'PieceSquares'),
  pieceCages('WW-408', 'sudoku-piece-cages', 'PieceCages'),
  pieceResults('WW-413', 'sudoku-piece-results', 'PieceResults'),
  pieceLess('WW-443', 'sudoku-piece-less', 'PieceLess');

  const SudokuRule(this.ww, this.slug, this._key);
  @override
  final String ww, slug;
  final String _key;
  @override
  String get route => '/games/world-$slug';
  @override
  String get gameId => 'world_${slug.replaceAll('-', '_')}';
  @override
  String get titleKey => 'worldSudoku$_key';
  @override
  String get ruleKey => 'worldSudoku${_key}Rules';
  @override
  String get cueKey => switch (this) {
    names => 'worldSudokuCueLetter',
    fractions => 'worldSudokuCueFraction',
    _ => 'worldSudokuCue',
  };
  @override
  bool get dots => false;
  @override
  WorldInk get ink => WorldInk.numbers;

  /// Подсказки за краем занимают верхнюю строку и левый столбец.
  bool get header => const {
    sandwich, outside, outside234, antiOutside, firstParity, beforeNine, //
    maximin, minimax, nextNine, nextX, distances, unordered, primeRun,
    indexOne, magicSword, rossini, hundredEdge, hundredOutside, hundredTowers,
  }.contains(this);

  /// Поле любой формы: разметку читает [FreeSudoku].
  bool get free => index >= parityLines.index;

  /// Режимы с нулём: он хранится десяткой, потому что 0 — пустая клетка.
  bool get zero => this == zeroDots || this == zeroArrow;

  /// Цифр на одну больше, чем клеток в ряду.
  bool get spare => index >= eight.index && index <= eightCages.index;

  /// Условие режима — сама форма поля, отдельных знаков нет.
  bool get shapeOnly => const {
    toroidal, shifted, surplus, deficit, wideTiles, expanded, tenBoxes, //
    eight, halfCells, overlaid,
  }.contains(this);

  /// Клетки с разрезом хранят и половину, в которой стоит цифра.
  bool get halved => index >= halfCells.index && index <= halfCages.index;

  List<int> digits(LoopBoard b) => free
      ? [for (var d = 1; d <= b.number + (spare ? 1 : 0); d++) d, if (zero) 10]
      : const [1, 2, 3, 4, 5, 6, 7, 8, 9];

  /// Надпись цифры на клавише и в клетке.
  String label(LoopBoard b, int d) => switch (this) {
    fractions => () {
      final (n, m) = fractionsOf(b.number)[d - 1];
      return '$n/$m';
    }(),
    names => (b.number == 6 ? 'AELNOR' : 'AEILMNORS')[d - 1],
    _ => '${sudokuFace(d) % 10}',
  };

  bool get isHundred => index >= hundred.index && index <= hundredTowers.index;

  /// Условие записано кружками на границах клеток.
  bool get dotted => const {
    consecutive, transparent, termination, squares, parityDomino, //
  }.contains(this);

  /// Отмечены все подходящие пары, поэтому и пустая граница — условие.
  bool get allMarked => const {
    termination, squares, rossini, repeated, battenburg, equalSums, //
    diagonalBars, upperRight, selfJoint, fractions, zeroDots, eightSquares, //
    pieceDots, pieceSquares,
  }.contains(this);

  static final _judges = Expando<SudokuJudge>();
  SudokuJudge judge(LoopBoard b) => _judges[b] ??= SudokuJudge(this, b);

  @override
  WorldState start(LoopBoard b) {
    final cells = List.filled(b.grid.size * 2, 0);
    for (final c in b.clues) {
      if (c.kind == 'giv') cells[c.at] = c.n;
    }
    return WorldState(cells: cells);
  }

  @override
  WorldState answer(LoopBoard b) => WorldState(
    cells: [
      for (final c in b.words.first.split('')) int.parse(c, radix: 36),
      ...List.filled(b.grid.size, 0),
    ],
  );

  bool fixed(LoopBoard b, int cell) =>
      b.blocked.contains(cell) || judge(b).given.contains(cell);

  @override
  bool isReady(LoopBoard b, WorldState s) =>
      judge(b).inner.every((c) => s.cells[c] != 0);
  @override
  bool isSolved(LoopBoard b, WorldState s) =>
      isReady(b, s) &&
      b.clues.every((c) => c.kind != 'giv' || s.cells[c.at] == c.n) &&
      judge(b).ok(s.cells);

  @override
  List<int> brokenClues(LoopBoard b, WorldState s) =>
      (judge(b)..explain(s.cells)).badClues.toList()..sort();
  @override
  Set<int> brokenCells(LoopBoard b, WorldState s) =>
      (judge(b)..explain(s.cells)).badCells.toSet();

  @override
  (WorldState, bool)? drag(
    LoopBoard b,
    WorldState s,
    int from,
    int to,
    bool? draw,
  ) => null;

  @override
  (WorldState, int?)? tap(LoopBoard b, WorldState s, int cell, int? picked) =>
      b.blocked.contains(cell)
      ? (s, picked)
      : (s, fixed(b, cell) ? null : cell);

  /// Поставить цифру: пометки клетки гаснут, а у соседей уходит эта цифра.
  WorldState put(LoopBoard b, WorldState s, int cell, int digit) {
    final cells = [...s.cells], n = b.grid.size;
    final (:peers, :twins, :given, :allowed) = judge(b)._links;
    // Разрезанная клетка: та же цифра ещё раз — в другую половину.
    if (halved && digit > 0 && allowed[cell] >> 10 > 1) {
      if (cells[cell] == digit && digit <= 10) digit += 10;
    }
    for (final c in {cell, ...twins[cell]}) {
      if (c != cell && given.contains(c)) continue;
      cells[c] = digit;
      cells[n + c] = 0;
      if (digit == 0) continue;
      for (final x in peers[c]) {
        cells[n + x] &= ~(1 << digit);
      }
    }
    return WorldState(cells: cells);
  }

  /// Карандаш: пометка ставится и снимается той же клавишей.
  WorldState note(LoopBoard b, WorldState s, int cell, int digit) {
    if (s.cells[cell] != 0) return s;
    final at = b.grid.size + cell;
    return s.withCell(at, s.cells[at] ^ 1 << digit);
  }

  @override
  List<WorldState Function(WorldState)> steps(LoopBoard b) {
    final want = answer(b).cells;
    return [
      for (final c in judge(b).inner)
        // Плитка заполняется одним ходом, вторая её клетка — не ход.
        if (!fixed(b, c) && judge(b).twins[c].every((x) => x > c))
          (s) => put(b, s, c, want[c]),
    ];
  }

  @override
  WorldState hint(LoopBoard b, WorldState s) {
    final want = answer(b).cells, inner = judge(b).inner;
    for (final c in inner) {
      if (s.cells[c] != 0 && s.cells[c] != want[c]) {
        return put(b, s, c, want[c]);
      }
    }
    for (final c in inner) {
      if (s.cells[c] == 0) return put(b, s, c, want[c]);
    }
    return s;
  }
}

typedef SudokuPair = (int cell, bool Function(int mine, int other) ok, int clue);
typedef SudokuCheck = (List<int> cells, bool Function(List<int> v) ok, int clue);

const squareNumbers = {16, 25, 36, 49, 64, 81};

/// Судья: строки, столбцы, блоки и условие режима. Ноль — пустая клетка,
/// и отказ значит, что дополнить поле уже нельзя.
final class SudokuJudge {
  SudokuJudge(this.rule, this.b, {bool plain = false})
    : w = b.grid.w,
      from = rule.header ? 1 : 0 {
    if (rule.free) {
      inner.addAll([
        for (var c = 0; c < b.grid.size; c++)
          if (!b.blocked.contains(c)) c,
      ]);
    } else {
      for (var y = from; y < w; y++) {
        for (var x = from; x < w; x++) {
          inner.add(y * w + x);
        }
      }
    }
    given = {
      for (final c in b.clues)
        if (c.kind == 'giv') c.at,
    };
    final n = b.grid.size;
    peers = List.generate(n, (_) => {});
    pairs = List.generate(n, (_) => []);
    checks = List.generate(n, (_) => []);
    digits = rule.digits(b);
    allowed = List.filled(n, digits.fold(0, (m, d) => m | 1 << d));
    twins = List.generate(n, (_) => {});
    if (rule.free) {
      _open(plain: plain);
      return;
    }
    for (final a in inner) {
      for (final z in inner) {
        if (a == z) continue;
        final (ax, ay) = _at(a);
        final (zx, zy) = _at(z);
        if (ax == zx || ay == zy || ax ~/ 3 == zx ~/ 3 && ay ~/ 3 == zy ~/ 3) {
          peers[a].add(z);
        }
      }
    }
    if (!plain) _condition();
  }

  final SudokuRule rule;
  final LoopBoard b;
  final int w, from;
  final inner = <int>[];
  late final Set<int> given;
  late final List<Set<int>> peers;
  late final List<List<SudokuPair>> pairs;
  late final List<List<SudokuCheck>> checks;

  late final List<int> digits;

  /// Клетки, где стоит одна и та же цифра: широкая плитка, второй слой.
  late final List<Set<int>> twins;

  /// Цифры, возможные в клетке сами по себе, битами.
  late final List<int> allowed;
  final badCells = <int>{}, badClues = <int>{};

  ({
    List<Set<int>> peers,
    List<Set<int>> twins,
    Set<int> given,
    List<int> allowed,
  })
  get _links => (peers: peers, twins: twins, given: given, allowed: allowed);

  (int, int) _at(int c) => (c % w - from, c ~/ w - from);
  int _cell(int x, int y) => (y + from) * w + x + from;

  void _pair(int a, int z, bool Function(int a, int z) ok, [int clue = -1]) {
    pairs[a].add((z, ok, clue));
    pairs[z].add((a, (mine, other) => ok(other, mine), clue));
  }

  void _check(List<int> cells, bool Function(List<int>) ok, [int clue = -1]) {
    for (final c in cells) {
      checks[c].add((cells, ok, clue));
    }
  }

  static List<int> path(String text) => text.split('.').map(int.parse).toList();

  void _condition() {
    final marks = <int, int>{}; // Граница между клетками → номер подсказки.
    final rings = <int>[];
    for (final (i, c) in b.clues.indexed) {
      switch (c.kind) {
        case 'path':
          _line(path(c.text), i);
        case 'tree':
          final legs = [for (final leg in c.text.split('/')) path(leg)];
          _check({for (final leg in legs) ...leg}.toList(), (v) {
            return _thermo(legs, v);
          }, i);
        case 'fork':
          final part = c.text.split('/').map(path).toList();
          _check([...part[0], ...part[1]], (v) {
            final hand = [for (final x in part[0]) v[x]];
            if (hand.contains(0)) {
              // Ручка ещё не полна: острия уже задают её границы и сумму.
              final tips = [for (final x in part[1]) v[x]]..sort();
              if (tips.first == 0) return true;
              var low = 0, high = 0;
              for (final d in hand) {
                if (d != 0 && (d < tips.first || d > tips.last)) return false;
                low += d == 0 ? tips.first : d;
                high += d == 0 ? tips.last : d;
              }
              final sum = tips[1] * hand.length;
              return low <= sum && sum <= high;
            }
            hand.sort();
            final sum = hand.fold(0, (s, x) => s + x);
            if (sum % hand.length != 0) return false;
            final want = [hand.first, sum ~/ hand.length, hand.last];
            return part[1].every((x) => v[x] == 0 || want.remove(v[x]));
          }, i);
        case 'dot':
          marks[c.at] = i;
        case 'ring':
          rings.add(c.at);
          if (rule == SudokuRule.sameNeighbours) {
            final near = [for (final x in b.grid.neighbours(c.at)) x];
            _check(near, (v) {
              final seen = [for (final x in near) v[x]];
              return seen.contains(0) || seen.toSet().length < seen.length;
            }, i);
          }
        case 'arr' when rule == SudokuRule.search6:
          final (x, y) = _at(c.at);
          final (dx, dy) = switch (c.text) {
            'u' => (0, -1),
            'r' => (1, 0),
            'd' => (0, 1),
            _ => (-1, 0),
          };
          var far = 0;
          for (var k = 1; k < 9; k++) {
            final a = x + dx * k, z = y + dy * k;
            if (a < 0 || z < 0 || a > 8 || z > 8) break;
            far = k;
            _pair(
              c.at,
              _cell(a, z),
              (mine, other) => (mine == k) == (other == 6),
              i,
            );
          }
          allowed[c.at] &= (1 << far + 1) - 2;
        case 'cage' when rule == SudokuRule.weighted:
          final cells = path(c.text);
          for (final (k, a) in cells.indexed) {
            for (final z in cells.skip(k + 1)) {
              _pair(a, z, (p, q) => p != q, i);
            }
          }
          _check(cells, (v) {
            var low = 0, high = 0;
            for (final x in cells) {
              final m = b.shaded.contains(x) ? 2 : 1;
              low += m * (v[x] == 0 ? 1 : v[x]);
              high += m * (v[x] == 0 ? 9 : v[x]);
            }
            return low <= c.n && c.n <= high;
          }, i);
        case 'list':
          final own = c.at < w
              ? [for (var y = 0; y < 9; y++) _cell(c.at - from, y)]
              : [for (var x = 0; x < 9; x++) _cell(x, c.at ~/ w - from)];
          final want = c.text == '-'
              ? <int>{}
              : c.text.split('.').map(int.parse).toSet();
          _check(own, (v) => _between(own, want, v), i);
      }
    }
    if (rings.length > 1 &&
        (rule == SudokuRule.enemies || rule == SudokuRule.friends)) {
      final same = rule == SudokuRule.friends;
      for (final (k, a) in rings.indexed) {
        for (final z in rings.skip(k + 1)) {
          _pair(a, z, (p, q) => (p == q) == same);
        }
      }
    }
    for (final a in inner) {
      final (x, y) = _at(a);
      for (final (dx, dy) in const [(1, 0), (0, 1)]) {
        if (x + dx > 8 || y + dy > 8) continue;
        final z = _cell(x + dx, y + dy);
        final mark = marks[b.grid.between(a, z)];
        if (!rule.dotted || mark == null && !rule.allMarked) continue;
        _pair(
          a,
          z,
          (p, q) => pairFits(rule, p, q) == (mark != null),
          mark ?? -1,
        );
      }
      if (rule == SudokuRule.diagonalApart && y < 8) {
        for (final dx in const [-1, 1]) {
          if (x + dx < 0 || x + dx > 8) continue;
          _pair(a, _cell(x + dx, y + 1), (p, q) => (p - q).abs() != 1);
        }
      }
      if (rule == SudokuRule.mirror && b.shaded.contains(a) && a < 40) {
        _pair(a, 80 - a, (p, q) => p == q);
      }
    }
    if (rule == SudokuRule.slot) {
      final lines = [
        for (final (i, c) in b.clues.indexed)
          if (c.kind == 'same') (path(c.text), i),
      ];
      for (final (k, (one, i)) in lines.indexed) {
        for (final (two, _) in lines.skip(k + 1)) {
          _check([...one, ...two], (v) => _turned(one, two, v), i);
        }
      }
    }
    if (rule == SudokuRule.escape) _check([...inner], _escapes);
    _more();
  }

  void _line(List<int> p, int i) {
    switch (rule) {
      case SudokuRule.entropic:
        for (var k = 0; k < p.length; k++) {
          for (final z in p.skip(k + 1).take(2)) {
            _pair(p[k], z, (a, b) => (a - 1) ~/ 3 != (b - 1) ~/ 3, i);
          }
        }
      case SudokuRule.missingArrow:
        _check(p, (v) => _arrow(p, v) || _arrow(p.reversed.toList(), v), i);
      case SudokuRule.noThree:
        for (var k = 2; k < p.length; k++) {
          final three = p.sublist(k - 2, k + 1);
          _check(three, (v) {
            return three.any((x) => v[x] == 0) ||
                three.map((x) => v[x].isOdd).toSet().length == 2;
          }, i);
        }
      case SudokuRule.apartLine:
        for (var k = 1; k < p.length; k++) {
          _pair(p[k - 1], p[k], (a, b) => (a - b).abs() != 1, i);
        }
      case SudokuRule.tunnel:
        for (var k = 1; k < p.length; k++) {
          _pair(p[k - 1], p[k], (a, b) => (a - b).abs() <= 3, i);
          if (k == p.length - 1) break;
          for (final end in [p.first, p.last]) {
            _pair(p[k], end, (a, b) => a < b, i);
          }
        }
      default:
        break;
    }
  }

  static bool _arrow(List<int> p, List<int> v) {
    var low = 0, high = 0;
    for (final x in p.skip(1)) {
      low += v[x] == 0 ? 1 : v[x];
      high += v[x] == 0 ? 9 : v[x];
    }
    final head = v[p.first];
    return head == 0 ? low <= 9 : low <= head && head <= high;
  }

  /// Колба — один из открытых концов; от неё цифры растут по каждой ветви.
  static bool _thermo(List<List<int>> legs, List<int> v) {
    final near = <int, Set<int>>{};
    for (final leg in legs) {
      for (var k = 1; k < leg.length; k++) {
        (near[leg[k - 1]] ??= {}).add(leg[k]);
        (near[leg[k]] ??= {}).add(leg[k - 1]);
      }
    }
    bool grows(int at, int back, int least) {
      final here = v[at] == 0 ? least : v[at];
      if (here < least || here > 9) return false;
      return near[at]!.every((x) => x == back || grows(x, at, here + 1));
    }

    return near.keys.any((c) => near[c]!.length == 1 && grows(c, -1, 1));
  }

  static bool _turned(List<int> one, List<int> two, List<int> v) {
    final n = one.length;
    for (var turn = 0; turn < n; turn++) {
      var fits = true;
      for (var k = 0; k < n && fits; k++) {
        final a = v[one[k]], z = v[two[(k + turn) % n]];
        fits = a == 0 || z == 0 || a == z;
      }
      if (fits) return true;
    }
    return false;
  }

  static bool _between(List<int> line, Set<int> want, List<int> v) {
    final seen = <int>{};
    var open = false;
    for (var k = 1; k < 8; k++) {
      final a = v[line[k - 1]], m = v[line[k]], z = v[line[k + 1]];
      if (a == 0 || m == 0 || z == 0) {
        open = true;
        continue;
      }
      if (a.isOdd || z.isOdd) continue;
      if (!want.contains(m)) return false;
      seen.add(m);
    }
    return open || seen.length == want.length;
  }

  bool _escapes(List<int> v) {
    bool open(int c) => v[c] == 0 || v[c].isOdd;
    final centre = _cell(4, 4);
    if (!open(centre)) return false;
    final seen = {centre}, queue = [centre];
    var sides = 0;
    while (queue.isNotEmpty) {
      final c = queue.removeLast();
      final (x, y) = _at(c);
      if (x == 0) sides |= 1;
      if (x == 8) sides |= 2;
      if (y == 0) sides |= 4;
      if (y == 8) sides |= 8;
      if (sides == 15) return true;
      for (final z in b.grid.neighbours(c)) {
        if (open(z) && seen.add(z)) queue.add(z);
      }
    }
    return false;
  }

  /// Можно ли оставить цифру, которая уже стоит в клетке.
  bool fits(List<int> v, int c) {
    final d = v[c];
    if (allowed[c] >> d & 1 == 0) return false;
    for (final x in peers[c]) {
      if (v[x] == d) return false;
    }
    for (final (x, ok, _) in pairs[c]) {
      if (v[x] != 0 && !ok(d, v[x])) return false;
    }
    for (final (_, ok, _) in checks[c]) {
      if (!ok(v)) return false;
    }
    return true;
  }

  bool ok(List<int> v) => inner.every((c) => v[c] == 0 || fits(v, c));

  void explain(List<int> v) {
    badCells.clear();
    badClues.clear();
    for (final c in inner) {
      final d = v[c];
      if (d == 0) continue;
      if (allowed[c] >> d & 1 == 0) badCells.add(c);
      for (final x in peers[c]) {
        if (v[x] == d) badCells.addAll([c, x]);
      }
      for (final (x, ok, clue) in pairs[c]) {
        if (v[x] == 0 || ok(d, v[x])) continue;
        badCells.addAll([c, x]);
        if (clue >= 0) badClues.add(clue);
      }
      for (final (cells, ok, clue) in checks[c]) {
        if (ok(v)) continue;
        if (clue >= 0) badClues.add(clue);
        // Без подсказки виноваты чётные цифры на пути к краю.
        badCells.addAll(
          cells.length == 81
              ? cells.where(
                  (x) =>
                      (rule == SudokuRule.escape ||
                          rule == SudokuRule.labyrinth) &&
                      v[x] != 0 &&
                      v[x].isEven,
                )
              : cells.where((x) => v[x] != 0),
        );
      }
    }
  }
}

/// Подходит ли пара соседей под отметку; порядок — слева направо, сверху вниз.
bool pairFits(SudokuRule rule, int a, int z) => switch (rule) {
  SudokuRule.consecutive => (a - z).abs() == 1,
  SudokuRule.transparent => (a - z).abs() == 1 || a == 2 * z || z == 2 * a,
  SudokuRule.termination => (a + z) % 10 == 0 || a * z % 10 == 0,
  SudokuRule.parityDomino => (a + z).isOdd,
  SudokuRule.squares => squareNumbers.contains(a * 10 + z),
  _ => true,
};

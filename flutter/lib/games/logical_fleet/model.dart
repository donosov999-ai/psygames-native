import 'retrograde.dart';
import 'signal_clues.dart';

part 'hull_shape.dart';
part 'observer.dart';

typedef FleetCell = ({int row, int column});

enum FleetMode {
  classic('002'),
  doubleFleet('014'),
  colored('065'),
  japanese('072'),
  boarding('097'),
  distance('108'),
  aiming('120'),
  reconstruction('133'),
  chess('031'),
  observers('078'),
  lighthouse('WW-047'),
  minesweeper('WW-048'),
  garland('WW-049'),
  shapes('WW-246'),
  retrograde('WW-234');

  const FleetMode(this.id);
  final String id;
}

enum FleetChessPiece {
  king('♔'),
  queen('♕'),
  rook('♖'),
  bishop('♗'),
  knight('♘');

  const FleetChessPiece(this.symbol);
  final String symbol;

  // Ink 0 erases, 1 places a hull, and 2 is reserved for water.
  int get ink => index + 3;
  static FleetChessPiece? fromInk(int ink) =>
      ink >= values.first.ink && ink <= values.last.ink
      ? values[ink - values.first.ink]
      : null;

  bool get slides => this == queen || this == rook || this == bishop;

  bool threatens(FleetCell from, FleetCell to) {
    final rows = (from.row - to.row).abs();
    final columns = (from.column - to.column).abs();
    if (rows == 0 && columns == 0) return false;
    return switch (this) {
      king => rows <= 1 && columns <= 1,
      queen => rows == columns || rows == 0 || columns == 0,
      rook => rows == 0 || columns == 0,
      bishop => rows == columns,
      knight => rows * columns == 2,
    };
  }
}

enum FleetChessGoal {
  minimum(4),
  maximum(14);

  const FleetChessGoal(this.pieces);
  final int pieces;

  bool metBy(int count) => switch (this) {
    minimum => count <= pieces,
    maximum => count >= pieces,
  };
}

class FleetShip {
  FleetShip(this.color, Iterable<FleetCell> cells)
    : cells = Set.unmodifiable(cells);

  factory FleetShip.line(
    int color,
    int row,
    int column,
    int length, {
    int dr = 0,
    int dc = 1,
  }) => FleetShip(color, [
    for (var i = 0; i < length; i++)
      (row: row + dr * i, column: column + dc * i),
  ]);

  final int color;
  final Set<FleetCell> cells;
  int get length => cells.length;
}

enum FleetHeading {
  up(-1, 0, '↑'),
  right(0, 1, '→'),
  down(1, 0, '↓'),
  left(0, -1, '←');

  const FleetHeading(this.dr, this.dc, this.symbol);
  final int dr, dc;
  final String symbol;
}

class FleetPhoto {
  const FleetPhoto(this.label, this.rows, {this.fixedOrientation = false});

  final String label;
  final List<String> rows;
  final bool fixedOrientation;

  List<String> atTurns(int turns) {
    var result = rows;
    for (var i = 0; i < (fixedOrientation ? 0 : turns % 4); i++) {
      final previous = result;
      result = List.generate(
        previous.first.length,
        (column) => previous.reversed.map((row) => row[column]).join(),
      );
    }
    return result;
  }
}

typedef PhotoPlacement = ({FleetCell origin, int turns});

class FleetPuzzle {
  FleetPuzzle({
    required this.mode,
    required this.side,
    required List<FleetShip> authored,
    this.given = const {},
    this.distances = const {},
    this.signals = const FleetSignalClues(),
    this.crosses = const {},
    this.photos = const [],
  }) : retrograde = null,
       chessGoal = null,
       observers = const [],
       observerTarget = null,
       fleets = List.generate(
         authored.map((s) => s.color).reduce((a, b) => a > b ? a : b),
         (i) =>
             (authored
                 .where((s) => s.color == i + 1)
                 .map((s) => s.length)
                 .toList()
               ..sort()),
       ),
       hullShapes = mode == FleetMode.shapes
           ? List.unmodifiable(
               authored.map((ship) => fleetHullShape(ship.cells)),
             )
           : const [],
       _authorCells = {
         for (final ship in authored)
           for (final cell in ship.cells) cell: ship.color,
       };

  FleetPuzzle.chess(FleetChessGoal goal)
    : mode = FleetMode.chess,
      retrograde = null,
      side = 8,
      chessGoal = goal,
      observers = const [],
      observerTarget = null,
      fleets = const [
        [1, 1, 1, 1, 2, 2, 2, 3, 3, 4],
      ],
      given = const {},
      signals = const FleetSignalClues(),
      distances = const {},
      crosses = const {},
      photos = const [],
      hullShapes = const [],
      _authorCells = const {};

  FleetPuzzle.observers({
    required this.side,
    required List<int> lengths,
    required this.observers,
    required int target,
  }) : mode = FleetMode.observers,
       retrograde = null,
       observerTarget = target,
       chessGoal = null,
       fleets = [List.unmodifiable(lengths)],
       given = const {},
       signals = const FleetSignalClues(),
       distances = const {},
       crosses = const {},
       photos = const [],
       hullShapes = const [],
       _authorCells = const {};

  FleetPuzzle.retrograde(RetrogradeFleet board)
    : mode = FleetMode.retrograde,
      side = board.side,
      retrograde = board,
      chessGoal = null,
      observers = const [],
      observerTarget = null,
      fleets = [board.lengths],
      given = const {},
      signals = const FleetSignalClues(),
      distances = const {},
      crosses = const {},
      photos = const [],
      hullShapes = const [],
      _authorCells = const {};

  final RetrogradeFleet? retrograde;

  final List<FleetCell> observers;
  final int? observerTarget;

  final FleetChessGoal? chessGoal;

  int get highestInk =>
      chessGoal == null ? fleets.length + 1 : FleetChessPiece.values.last.ink;

  Iterable<FleetCell> get allCells sync* {
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        yield (row: row, column: column);
      }
    }
  }

  Set<FleetCell> attacked(Map<FleetCell, int> board) {
    bool clearRay(FleetCell from, FleetCell to) {
      final rowStep = (to.row - from.row).sign;
      final columnStep = (to.column - from.column).sign;
      for (
        var row = from.row + rowStep, column = from.column + columnStep;
        row != to.row || column != to.column;
        row += rowStep, column += columnStep
      ) {
        if ((board[(row: row, column: column)] ?? 0) != 0) return false;
      }
      return true;
    }

    return {
      for (final entry in board.entries)
        if (FleetChessPiece.fromInk(entry.value) case final piece?)
          for (final cell in allCells)
            if (piece.threatens(entry.key, cell) &&
                (!piece.slides || clearRay(entry.key, cell)))
              cell,
    };
  }

  bool _chessMatches(Map<FleetCell, int> board, FleetChessGoal goal) {
    final count = board.values
        .where((ink) => FleetChessPiece.fromInk(ink) != null)
        .length;
    if (!goal.metBy(count)) return false;
    final coverage = attacked(board);
    return allCells.every(
      (cell) => coverage.contains(cell) == ((board[cell] ?? 0) == 0),
    );
  }

  final FleetMode mode;
  final int side;
  final List<List<int>> fleets;
  final Map<FleetCell, int> given;
  final Map<FleetCell, int> distances;
  final FleetSignalClues signals;
  final Set<FleetCell> crosses;
  final List<FleetPhoto> photos;
  final List<String> hullShapes;
  final Map<FleetCell, int> _authorCells;

  bool contains(FleetCell cell) =>
      cell.row >= 0 &&
      cell.row < side &&
      cell.column >= 0 &&
      cell.column < side;

  bool locked(FleetCell cell) =>
      given.containsKey(cell) ||
      distances.containsKey(cell) ||
      signals.locks(cell);

  Iterable<FleetCell> neighbors(
    FleetCell cell, {
    required bool diagonal,
  }) sync* {
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0 || !diagonal && dr != 0 && dc != 0) continue;
        final next = (row: cell.row + dr, column: cell.column + dc);
        if (contains(next)) yield next;
      }
    }
  }

  Iterable<int> _line(
    Map<FleetCell, int> board,
    int index, {
    required bool column,
  }) => Iterable.generate(
    side,
    (i) =>
        board[column ? (row: i, column: index) : (row: index, column: i)] ?? 0,
  );

  List<int> _clue(
    Map<FleetCell, int> board,
    int index, {
    required bool column,
  }) {
    final line = _line(board, index, column: column);
    if (mode == FleetMode.distance || !signals.isEmpty) return const [];
    if (mode == FleetMode.japanese) {
      final runs = <int>[];
      var count = 0;
      for (final value in [...line, 1]) {
        if (value == 0) {
          count++;
        } else if (count > 0) {
          runs.add(count);
          count = 0;
        }
      }
      return runs;
    }
    if (mode == FleetMode.doubleFleet || mode == FleetMode.colored) {
      return [
        for (var color = 1; color <= fleets.length; color++)
          line.where((v) => v == color).length,
      ];
    }
    return [line.where((value) => value > 0).length];
  }

  List<int> clue(int index, {required bool column}) =>
      _clue(_authorCells, index, column: column);

  bool _equal(List<int> a, List<int> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((i) => a[i] == b[i]);

  List<FleetShip>? _ships(Map<FleetCell, int> board) {
    final unseen = board.keys.where((cell) => board[cell]! > 0).toSet();
    final diagonalLines = mode == FleetMode.colored;
    final ships = <FleetShip>[];
    while (unseen.isNotEmpty) {
      final first = unseen.first;
      final color = board[first]!;
      final cells = [first];
      unseen.remove(first);
      for (var i = 0; i < cells.length; i++) {
        for (final next in neighbors(cells[i], diagonal: diagonalLines)) {
          if (board[next] == color && unseen.remove(next)) cells.add(next);
        }
      }
      final straight =
          cells.every((c) => c.row == first.row) ||
          cells.every((c) => c.column == first.column) ||
          diagonalLines &&
              (cells.every(
                    (c) => c.row - c.column == first.row - first.column,
                  ) ||
                  cells.every(
                    (c) => c.row + c.column == first.row + first.column,
                  ));
      if (!straight && mode != FleetMode.shapes) return null;
      ships.add(FleetShip(color, cells));
    }
    if (!diagonalLines) {
      final owner = {
        for (final ship in ships)
          for (final cell in ship.cells) cell: ship,
      };
      for (final entry in owner.entries) {
        for (final next in neighbors(entry.key, diagonal: true)) {
          final other = owner[next];
          if (other != null &&
              other != entry.value &&
              (other.color == entry.value.color ||
                  mode == FleetMode.doubleFleet)) {
            return null;
          }
        }
      }
    }
    return ships;
  }

  bool _distancesMatch(Map<FleetCell, int> board) =>
      distances.entries.every((entry) {
        final cell = entry.key;
        final n = entry.value;
        final candidates = [
          (row: cell.row - n, column: cell.column),
          (row: cell.row + n, column: cell.column),
          (row: cell.row, column: cell.column - n),
          (row: cell.row, column: cell.column + n),
        ];
        return candidates.where((c) => (board[c] ?? 0) > 0).length == 1;
      });

  bool _boardingMatches(List<FleetShip> ships) {
    final boarded = <FleetCell>{};
    for (final pirate in ships.where((ship) => ship.color == 2)) {
      final targets = <Set<FleetCell>>[];
      for (final trader in ships.where(
        (ship) => ship.color == 1 && ship.length == pirate.length,
      )) {
        final contacts = {
          for (final cell in pirate.cells)
            ...neighbors(cell, diagonal: false).where(trader.cells.contains),
        };
        if (contacts.isNotEmpty) targets.add(contacts);
      }
      if (targets.length != 1 || targets.single.length != 1) return false;
      boarded.add(targets.single.single);
    }
    return boarded.length == crosses.length && boarded.containsAll(crosses);
  }

  bool _aimingMatches(
    List<FleetShip> ships,
    Map<FleetCell, FleetHeading> headings,
  ) {
    if (headings.length != ships.length) return false;
    final owners = {
      for (final ship in ships)
        for (final cell in ship.cells) cell: ship,
    };
    if (!headings.keys.every(owners.containsKey)) return false;
    final aimedAt = <FleetShip>{};
    for (final ship in ships) {
      final marks = ship.cells.where(headings.containsKey).toList();
      if (marks.length != 1) return false;
      final bow = marks.single;
      final direction = headings[bow]!;
      if (ship.cells.any(
        (cell) => direction.dr == 0
            ? cell.row != bow.row ||
                  (cell.column - bow.column) * direction.dc > 0
            : cell.column != bow.column ||
                  (cell.row - bow.row) * direction.dr > 0,
      )) {
        return false;
      }
      var next = (
        row: bow.row + direction.dr,
        column: bow.column + direction.dc,
      );
      while (contains(next) && !owners.containsKey(next)) {
        next = (
          row: next.row + direction.dr,
          column: next.column + direction.dc,
        );
      }
      final target = owners[next];
      if (target == null || !aimedAt.add(target)) return false;
    }
    return true;
  }

  bool edgeTotalsMatch(Map<FleetCell, int> board) {
    for (var i = 0; i < side; i++) {
      for (final column in [false, true]) {
        if (!_equal(clue(i, column: column), _clue(board, i, column: column))) {
          return false;
        }
      }
    }
    return true;
  }

  /// Parse the marked cells into exactly the supplied fleet. Mode-specific
  /// clue checks are separate so a quadrant can use edge visibility instead.
  List<FleetShip>? completeFleet(Map<FleetCell, int> board) {
    final ships = _ships(board);
    if (ships == null) return null;
    for (var i = 0; i < fleets.length; i++) {
      final lengths =
          ships
              .where((ship) => ship.color == i + 1)
              .map((ship) => ship.length)
              .toList()
            ..sort();
      if (!_equal(fleets[i], lengths)) return null;
    }
    return ships;
  }

  bool solved(
    Map<FleetCell, int> board, {
    Map<FleetCell, FleetHeading> headings = const {},
  }) {
    if (board.entries.any(
          (e) =>
              !contains(e.key) ||
              e.value < 0 ||
              (e.value > fleets.length &&
                  (chessGoal == null ||
                      FleetChessPiece.fromInk(e.value) == null)),
        ) ||
        given.entries.any((e) => (board[e.key] ?? 0) != e.value) ||
        distances.keys.any((cell) => (board[cell] ?? 0) > 0)) {
      return false;
    }
    if (retrograde case final boardRule?) return boardRule.accepts(board);
    final goal = chessGoal;
    if (goal == null ? !edgeTotalsMatch(board) : !_chessMatches(board, goal)) {
      return false;
    }
    if (!_distancesMatch(board) ||
        !signals.matches({
          for (final entry in board.entries)
            if (entry.value > 0) entry.key,
        })) {
      return false;
    }
    final ships = completeFleet(
      goal == null
          ? board
          : {
              for (final entry in board.entries)
                if (entry.value == 1) entry.key: entry.value,
            },
    );
    if (ships == null) return false;
    if (mode == FleetMode.shapes) {
      final inventory = fleetHullInventory(ships);
      for (final shape in hullShapes) {
        final remaining = inventory[shape];
        if (remaining == null || remaining == 0) return false;
        inventory[shape] = remaining - 1;
      }
    }
    return switch (mode) {
      FleetMode.boarding => _boardingMatches(ships),
      FleetMode.aiming => _aimingMatches(ships, headings),
      _ => true,
    };
  }
}

class FleetRound {
  FleetRound(
    this.puzzle, {
    List<int>? saved,
    Map<int, PhotoPlacement>? photos,
    Map<FleetCell, FleetHeading>? directions,
    List<ObservedShip> observedShips = const [],
  }) : cells = List<int>.filled(puzzle.side * puzzle.side, 0) {
    if (puzzle.photos.isEmpty &&
        saved != null &&
        saved.length == cells.length) {
      for (var i = 0; i < cells.length; i++) {
        cells[i] = saved[i].clamp(0, puzzle.highestInk);
      }
    }
    for (final entry in puzzle.given.entries) {
      cells[index(entry.key)] = entry.value == 0 ? water : entry.value;
    }
    for (final cell in [
      ...puzzle.distances.keys,
      ...puzzle.signals.lighthouses.keys,
      ...puzzle.signals.minesweeper.keys,
    ]) {
      cells[index(cell)] = water;
    }
    if (puzzle.mode == FleetMode.aiming && directions != null) {
      _directions.addEntries(
        directions.entries.where(
          (entry) => puzzle.contains(entry.key) && cells[index(entry.key)] == 1,
        ),
      );
    }
    for (final ship in observedShips) {
      observerFleet?.place(ship);
    }
    if (photos != null) {
      for (final entry in photos.entries) {
        placePhoto(entry.key, entry.value.origin, entry.value.turns);
      }
    }
  }

  final FleetPuzzle puzzle;
  final List<int> cells;
  late final ObserverFleet? observerFleet = puzzle.observerTarget == null
      ? null
      : ObserverFleet(puzzle);
  final _directions = <FleetCell, FleetHeading>{};
  Map<FleetCell, FleetHeading> get directions => Map.unmodifiable(_directions);
  FleetHeading? headingAt(FleetCell cell) => _directions[cell];

  void point(FleetCell cell, FleetHeading heading) {
    if (puzzle.mode != FleetMode.aiming ||
        !puzzle.contains(cell) ||
        cells[index(cell)] != 1) {
      return;
    }
    if (_directions[cell] == heading) {
      _directions.remove(cell);
    } else {
      _directions[cell] = heading;
    }
  }

  final _photoPlacements = <int, PhotoPlacement>{};
  final _photoOwners = <FleetCell, int>{};

  Map<int, PhotoPlacement> get photoPlacements =>
      Map.unmodifiable(_photoPlacements);
  int? photoAt(FleetCell cell) => _photoOwners[cell];

  bool placePhoto(int photo, FleetCell origin, int turns) {
    if (photo < 0 ||
        photo >= puzzle.photos.length ||
        _photoPlacements.containsKey(photo) ||
        turns < 0 ||
        turns > 3) {
      return false;
    }
    final piece = puzzle.photos[photo];
    if (piece.fixedOrientation && turns != 0) return false;
    final rows = piece.atTurns(turns);
    final values = {
      for (final (row, tiles) in rows.indexed)
        for (var col = 0; col < tiles.length; col++)
          (row: origin.row + row, column: origin.column + col):
              tiles[col] == '1' ? 1 : water,
    };
    if (values.entries.any(
      (entry) =>
          !puzzle.contains(entry.key) ||
          _photoOwners.containsKey(entry.key) ||
          puzzle.given.containsKey(entry.key) &&
              entry.value !=
                  (puzzle.given[entry.key] == 0
                      ? water
                      : puzzle.given[entry.key]),
    )) {
      return false;
    }
    _photoPlacements[photo] = (origin: origin, turns: turns);
    for (final entry in values.entries) {
      cells[index(entry.key)] = entry.value;
      _photoOwners[entry.key] = photo;
    }
    return true;
  }

  void removePhoto(int photo) {
    if (_photoPlacements.remove(photo) == null) return;
    _photoOwners.removeWhere((cell, owner) {
      if (owner != photo) return false;
      final given = puzzle.given[cell];
      cells[index(cell)] = given == null
          ? 0
          : given == 0
          ? water
          : given;
      return true;
    });
  }

  int get water => puzzle.fleets.length + 1;
  int index(FleetCell cell) => cell.row * puzzle.side + cell.column;

  void mark(FleetCell cell, int ink) {
    if (puzzle.photos.isNotEmpty ||
        observerFleet != null ||
        !puzzle.contains(cell) ||
        puzzle.locked(cell) ||
        ink < 0 ||
        ink > puzzle.highestInk) {
      return;
    }
    final i = index(cell);
    cells[i] = cells[i] == ink ? 0 : ink;
    if (cells[i] != 1) _directions.remove(cell);
  }

  Map<FleetCell, int> get positions => {
    for (var i = 0; i < cells.length; i++)
      if (cells[i] > 0 && cells[i] != water)
        (row: i ~/ puzzle.side, column: i % puzzle.side): cells[i],
  };

  bool get solved =>
      observerFleet?.solved ??
      (_photoPlacements.length == puzzle.photos.length &&
          puzzle.solved(positions, headings: _directions));
}

import '../sudoku/junior.dart';
import '../sudoku/levels.dart';
import '../sudoku/modes.dart';
import '../sudoku/one_map.dart';
import '../sudoku/reject_why.dart';
import '../sudoku/rules.dart';
import '../sudoku/symbols.dart';
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum SudokuRoadVariant {
  towers(810, SideMode.towers),
  unequal(811, SideMode.unequal),
  killer(812, SideMode.killer),
  junior(813, null);

  const SudokuRoadVariant(this.levelId, this.mode);
  final int levelId;
  final SideMode? mode;
}

typedef GridAddress = ({int r, int c});

/// Carries a freely chosen digit or animal. A tap lines up a row segment;
/// each gate leads to the corresponding square and commits one entry there.
/// Neither the offered lanes nor the selected cargo expose the answer key.
class SudokuVariantRoad extends BoardPathRunner {
  SudokuVariantRoad(this.variant, this.board, {required this.errorLimit})
    : symbols = variant == SudokuRoadVariant.junior
          ? (board.variant == friendsVariant
                ? SudokuSymbols.meow(board.n)
                : SudokuSymbols.animals(board.n))
          : SudokuSymbols.digits(board.n),
      givens = [
        for (final row in board.puzzle) [for (final v in row) v != 0],
      ],
      super(variant.levelId) {
    if (board.level != 1 ||
        board.blanks == 0 ||
        !_validSolution(board.solution)) {
      throw StateError('Invalid first board: ${variant.name}');
    }
    restart();
  }

  final SudokuRoadVariant variant;
  final SudokuBoard board;
  final SudokuSymbols symbols;
  final List<List<bool>> givens;
  final int errorLimit;
  late List<List<int>> grid;
  final _history = <(GridAddress, int)>[];
  int errors = 0;
  int? cargo;
  GridAddress? segment;
  String? correction;

  int get moves => _history.length;
  bool get canUndo => canEdit && _history.isNotEmpty;
  bool get animals => variant == SudokuRoadVariant.junior;
  int? get animalId {
    if (!animals) return null;
    final value = cargo;
    if (value == null || value == 0) return null;
    final glyph = symbols.glyph(value);
    for (final e in animalGlyphs.entries) {
      if (e.value == glyph) return e.key;
    }
    return null;
  }

  @override
  int get possible => board.blanks;
  @override
  int get goal => possible;
  @override
  int get score => [
    for (var r = 0; r < board.n; r++)
      for (var c = 0; c < board.n; c++)
        if (!givens[r][c] && grid[r][c] == board.solution[r][c]) 1,
  ].length;
  @override
  double get progress => score / possible;

  SideBoard get boardWithEdgeClues => SideBoard(
    step: board.level,
    n: board.n,
    br: board.br,
    bc: board.bc,
    puzzle: board.puzzle,
    solution: board.solution,
    geometry: board.geometry,
    geometryJson: board.geometryJson,
  );

  @override
  void resetBoard() {
    resetClock();
    grid = [
      for (final row in board.puzzle) [...row],
    ];
    cargo = null;
    segment = null;
    correction = null;
    errors = 0;
    _history.clear();
  }

  void carry(int value) {
    if (!canEdit || value < 0 || value > board.n) return;
    cargo = value;
    correction = null;
    refreshGateChoices();
  }

  void lineUp(int row, int col) {
    if (!canEdit || row < 0 || col < 0 || row >= board.n || col >= board.n) {
      return;
    }
    segment = (r: row, c: col ~/ 3 * 3);
    correction = null;
    refreshGateChoices();
  }

  void undo() {
    if (!canUndo) return;
    final (cell, was) = _history.removeLast();
    grid[cell.r][cell.c] = was;
    correction = null;
    refreshGateChoices();
  }

  GridAddress? cellForLane(int lane) {
    final row = segment;
    if (row == null || lane < 0 || lane >= 3 || row.c + lane >= board.n) {
      return null;
    }
    return (r: row.r, c: row.c + lane);
  }

  String cellName(GridAddress at) =>
      '${String.fromCharCode(65 + at.c)}${at.r + 1}';

  @override
  List<String> get gates => [
    for (var lane = 0; lane < 3; lane++)
      if (cellForLane(lane) case final cell?
          when cargo != null &&
              !givens[cell.r][cell.c] &&
              grid[cell.r][cell.c] != cargo)
        cellName(cell)
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    final choices = gates;
    var accepted = 0;
    // Only the road's crossing receipt reads this mask. The board and the
    // visible signs show all editable destinations, not which accepts cargo.
    for (var lane = 0; lane < choices.length; lane++) {
      if (choices[lane] == BoardPathRunner.blank) continue;
      final cell = cellForLane(lane)!;
      if (cargo == 0 || cargo == board.solution[cell.r][cell.c]) {
        accepted |= 1 << lane;
      }
    }
    return RunnerQuestion('', choices, -1, answerMask: accepted);
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final cell = cellForLane(lane)!;
    final value = cargo!;
    final before = grid[cell.r][cell.c];
    _history.add((cell, before));
    // The source game keeps even a wrong entry visible so it can be
    // corrected. Its error is not refunded by undo or erase.
    grid[cell.r][cell.c] = value;
    if (value != 0 && value != board.solution[cell.r][cell.c]) {
      errors++;
      correction =
          rejectionKey(
            grid,
            cell.r,
            cell.c,
            value,
            n: board.n,
            br: board.br,
            bc: board.bc,
            variant: board.variant,
            geometry: board.geometry,
          ) ??
          'runnerSudokuMisplaced';
      emitCue(RunnerCueKind.gateWrong);
      return errors >= errorLimit ? finish(false) : null;
    }
    correction = null;
    if (value == 0) {
      emitCue(RunnerCueKind.boardMove);
      return null;
    }
    if (score == possible && _validSolution(grid)) return finish(true);
    emitCue(RunnerCueKind.gateCorrect);
    return null;
  }

  bool _validSolution(List<List<int>> values) {
    final n = board.n;
    if (board.puzzle.length != n ||
        values.length != n ||
        board.puzzle.any((line) => line.length != n) ||
        values.any((line) => line.length != n)) {
      return false;
    }
    final copy = [
      for (final row in values) [...row],
    ];
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final v = copy[r][c];
        if (v < 1 || v > n || (givens[r][c] && board.puzzle[r][c] != v)) {
          return false;
        }
        copy[r][c] = 0;
        if (!isValid(
          copy,
          r,
          c,
          v,
          n,
          board.br,
          board.bc,
          variant: board.variant,
          geometry: board.geometry,
        )) {
          return false;
        }
        copy[r][c] = v;
      }
    }
    return board.variant != friendsVariant || friendsHold(values);
  }

  static Future<SudokuVariantRoad> load(
    SudokuRoadVariant variant,
    int seed,
  ) async {
    final modes = await SideModes.load();
    if (variant.mode case final mode?) {
      // Fresh profiles default to the size ladder used by the ordinary
      // setup screen. Keep its first size and source pool, not legacy 6/9×9.
      final side =
          modes.sizedBoard(mode, sudokuGrowthFirstSize, seed: seed) ??
          modes.boardFor(mode, 1, seed: seed);
      if (side == null) throw StateError('Missing source board: ${mode.name}');
      return SudokuVariantRoad(
        variant,
        SudokuBoard(
          level: side.step,
          n: side.n,
          br: side.br,
          bc: side.bc,
          variant: mode.name,
          puzzle: side.puzzle,
          solution: side.solution,
          geometry: side.geometry,
          geometryJson: side.geometryJson,
        ),
        errorLimit: 3,
      );
    }
    final kids = await KidsBoards.load();
    final kidsBoard = juniorMapBoard(
      juniorOneMap(kids, modes),
      kids,
      modes,
      1,
      seed,
    );
    if (kidsBoard == null) throw StateError('Missing first junior board');
    final levels = await SudokuLevels.load();
    return SudokuVariantRoad(
      variant,
      kidsBoard,
      errorLimit: levels.config(1).lives,
    );
  }
}

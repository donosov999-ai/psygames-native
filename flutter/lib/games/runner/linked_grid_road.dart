import 'dart:math' as math;

import '../cats/ladder.dart';
import '../cats/one_map.dart';
import '../cats/rules.dart' as cats;
import '../fractal/levels.dart';
import '../fractal/rules.dart' as fractal;
import '../samurai/levels.dart';
import '../samurai/rules.dart' as samurai;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'sudoku_variant_road.dart' show GridAddress;

/// One row segment of up to three cells is visible as three physical gates.
/// Pane navigation and tool selection do not commit a puzzle action.
abstract class LinkedGridRoad extends BoardPathRunner {
  LinkedGridRoad(super.levelId);

  GridAddress? segment;
  int errors = 0;
  int get paneSize;
  int get moves;
  bool get canUndo;
  void undo();
  String nameOf(GridAddress cell) =>
      '${String.fromCharCode(65 + cell.c)}${cell.r + 1}';
  bool canChange(GridAddress cell);
  bool roadAccepts(GridAddress cell);
  RoadStatus? applyCell(GridAddress cell);

  @override
  int get goal => possible;
  @override
  double get progress => score / possible;

  void resetLinked() {
    resetClock();
    segment = null;
    errors = 0;
  }

  void lineUp(int r, int c) {
    if (!canEdit || r < 0 || r >= paneSize || c < 0 || c >= paneSize) return;
    segment = (r: r, c: c ~/ 3 * 3);
    refreshGateChoices();
  }

  GridAddress? localCell(int lane) {
    final at = segment;
    if (at == null || lane < 0 || lane >= 3 || at.c + lane >= paneSize) {
      return null;
    }
    return (r: at.r, c: at.c + lane);
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < 3; i++)
      if (localCell(i) case final cell? when canChange(cell))
        nameOf(cell)
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    final options = gates;
    var mask = 0;
    for (var i = 0; i < options.length; i++) {
      if (options[i] != BoardPathRunner.blank && roadAccepts(localCell(i)!)) {
        mask |= 1 << i;
      }
    }
    return RunnerQuestion('', options, -1, answerMask: mask);
  }

  @override
  RoadStatus? submitGate(int lane) =>
      canAim(lane) ? applyCell(localCell(lane)!) : null;
}

abstract class DigitPaneRoad extends LinkedGridRoad {
  DigitPaneRoad(super.levelId);

  int? cargo;
  int get pane;
  int get paneCount;
  int valueAt(GridAddress at);
  bool fixedAt(GridAddress at);
  bool wrongAt(GridAddress at);
  void openPane(int pane);

  @override
  int get paneSize => 9;

  @override
  void resetLinked() {
    super.resetLinked();
    cargo = null;
  }

  void carry(int value) {
    if (!canEdit || value < 0 || value > 9) return;
    cargo = value;
    refreshGateChoices();
  }

  @override
  bool canChange(GridAddress cell) =>
      cargo != null && !fixedAt(cell) && valueAt(cell) != cargo;
}

class SamuraiPaneRoad extends DigitPaneRoad {
  SamuraiPaneRoad(this.board) : super(814) {
    restart();
  }

  final SamuraiBoard board;
  late List<List<int>> grid;
  final _history = <(GridAddress, int)>[];
  @override
  int pane = 0;
  @override
  int get paneCount => samurai.gridOrigins.length;
  int get errorLimit => samurai.samuraiLevelParams(board.level).maxErrors;
  @override
  int get moves => _history.length;
  @override
  bool get canUndo => canEdit && _history.isNotEmpty;
  @override
  int get possible => board.blanks;
  @override
  int get score => samurai.samuraiCells.where((at) {
    final r = at[0], c = at[1];
    return board.puzzle[r][c] == 0 && grid[r][c] == board.solution[r][c];
  }).length;

  GridAddress global(GridAddress at) {
    final origin = samurai.gridOrigins[pane];
    return (r: origin[0] + at.r, c: origin[1] + at.c);
  }

  bool shared(GridAddress at) {
    final (r: r, c: c) = global(at);
    return samurai.gridsOf(r, c).length > 1;
  }

  @override
  String nameOf(GridAddress cell) => super.nameOf(global(cell));

  @override
  int valueAt(GridAddress at) {
    final (r: r, c: c) = global(at);
    return grid[r][c];
  }

  @override
  bool fixedAt(GridAddress at) {
    final (r: r, c: c) = global(at);
    return board.puzzle[r][c] != 0;
  }

  @override
  bool wrongAt(GridAddress at) {
    final (r: r, c: c) = global(at);
    return samurai.cellWrong(grid, board.solution, r, c).error;
  }

  @override
  void openPane(int pane) {
    if (!canEdit || pane < 0 || pane >= paneCount || pane == this.pane) return;
    this.pane = pane;
    segment = null;
    refreshGateChoices();
  }

  @override
  void resetBoard() {
    resetLinked();
    pane = 0;
    grid = [
      for (final row in board.puzzle) [...row],
    ];
    _history.clear();
  }

  @override
  void undo() {
    if (!canUndo) return;
    final (at, previous) = _history.removeLast();
    grid[at.r][at.c] = previous;
    refreshGateChoices();
  }

  @override
  bool roadAccepts(GridAddress cell) {
    final (r: r, c: c) = global(cell);
    return cargo == 0 || board.solution[r][c] == cargo;
  }

  @override
  RoadStatus? applyCell(GridAddress cell) {
    final at = global(cell);
    final right = roadAccepts(cell);
    _history.add((at, grid[at.r][at.c]));
    grid[at.r][at.c] = cargo!;
    if (!right) {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
      return errors >= errorLimit ? finish(false) : null;
    }
    if (samurai.isSolved(grid, board.solution)) return finish(true);
    emitCue(cargo == 0 ? RunnerCueKind.boardMove : RunnerCueKind.gateCorrect);
    return null;
  }

  static Future<SamuraiPaneRoad> load(int seed) async {
    final board = (await SamuraiLevels.load()).boardFor(1, seed: seed);
    if (board == null) throw StateError('Missing first Samurai field');
    return SamuraiPaneRoad(board);
  }
}

class FractalPaneRoad extends DigitPaneRoad {
  FractalPaneRoad(this.puzzle) : super(815) {
    restart();
  }

  final fractal.FractalPuzzle puzzle;
  late fractal.FractalPlayState play;
  final _history = <fractal.FractalMove>[];
  bool undecided = false;
  @override
  int pane = 0;
  @override
  int get paneCount => puzzle.children.length + 1;
  int? get child => pane == 0 ? null : pane - 1;
  List<List<int>> get values =>
      child == null ? play.rootGrid : play.children[child!].grid;
  List<List<int>> get solution =>
      child == null ? puzzle.rootSolution : puzzle.children[child!].solution;
  int get unlocked => play.children.where((c) => c.done).length;
  @override
  int get moves => _history.length;
  @override
  bool get canUndo => canEdit && _history.isNotEmpty;

  int childProgress(int i) => fractal.solvedCount(
    play.children[i].grid,
    puzzle.children[i].solution,
    fractal.givenOf(puzzle.children[i].puzzle),
  );

  int? fedChild(int r, int c) {
    if (child != null) return null;
    for (var i = 0; i < puzzle.children.length; i++) {
      final at = puzzle.children[i].feedsCell;
      if (at[0] == r && at[1] == c) return i;
    }
    return null;
  }

  bool portalAt(GridAddress at) =>
      child != null && fractal.isPortalCell(puzzle.portals, child!, at.r, at.c);

  @override
  int get possible => puzzle.children.fold(
    puzzle.rootBlanks - puzzle.children.length,
    (total, ch) => total + ch.unlockCells,
  );

  @override
  int get score {
    if (fractal.rootSolved(play.rootGrid, puzzle.rootSolution)) return possible;
    var total = 0;
    for (var r = 0; r < paneSize; r++) {
      for (var c = 0; c < paneSize; c++) {
        if (fractal.rootEditable(puzzle.rootPuzzle, r, c) &&
            play.rootGrid[r][c] == puzzle.rootSolution[r][c]) {
          total++;
        }
      }
    }
    for (var i = 0; i < puzzle.children.length; i++) {
      final threshold = puzzle.children[i].unlockCells;
      total += play.children[i].done
          ? threshold
          : math.min(threshold, childProgress(i));
    }
    return total;
  }

  @override
  int valueAt(GridAddress at) => values[at.r][at.c];

  @override
  bool fixedAt(GridAddress at) => child == null
      ? !fractal.rootEditable(puzzle.rootPuzzle, at.r, at.c)
      : puzzle.children[child!].puzzle[at.r][at.c] != 0;

  @override
  bool wrongAt(GridAddress at) =>
      valueAt(at) != 0 &&
      (child == null
          ? valueAt(at) != solution[at.r][at.c]
          : fractal.conflictsInChild(values, at.r, at.c, valueAt(at)));

  @override
  void openPane(int pane) {
    if (!canEdit || pane < 0 || pane >= paneCount || pane == this.pane) return;
    this.pane = pane;
    segment = null;
    undecided = false;
    refreshGateChoices();
  }

  @override
  void lineUp(int r, int c) {
    if (fedChild(r, c) case final i?) {
      openPane(i + 1);
      return;
    }
    super.lineUp(r, c);
  }

  @override
  void resetBoard() {
    resetLinked();
    pane = 0;
    undecided = false;
    play = fractal.startPlayState(puzzle);
    _history.clear();
  }

  @override
  void undo() {
    if (!canUndo) return;
    final move = _history.removeLast();
    play = fractal.revertMove(play, puzzle, move);
    pane = (move.child ?? -1) + 1;
    segment = (r: move.r, c: move.c ~/ 3 * 3);
    undecided = false;
    refreshGateChoices();
  }

  @override
  bool roadAccepts(GridAddress cell) {
    final value = cargo!;
    if (value == 0) return true;
    // In a child, only a demonstrable local conflict is a counted error.
    return child == null
        ? value == solution[cell.r][cell.c]
        : !fractal.conflictsInChild(values, cell.r, cell.c, value);
  }

  @override
  RoadStatus? applyCell(GridAddress cell) {
    final value = cargo!;
    final right = value == solution[cell.r][cell.c];
    final accepted = roadAccepts(cell);
    final move = fractal.playDigit(play, puzzle, (
      child: child,
      r: cell.r,
      c: cell.c,
    ), value);
    if (move == null) return null;
    play = move.next;
    _history.add(move.move);
    undecided = value != 0 && accepted && !right;
    if (move.move.unlocked) {
      // The digit fed to the root is immediately visible, as in the source.
      pane = 0;
      segment = null;
    }
    if (!accepted) {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
    } else if (move.move.unlocked || move.move.mirror?.unlocked == true) {
      emitCue(RunnerCueKind.checkpoint, value: unlocked);
    } else if (right) {
      emitCue(RunnerCueKind.gateCorrect);
    } else {
      emitCue(RunnerCueKind.boardMove);
    }
    return fractal.rootSolved(play.rootGrid, puzzle.rootSolution)
        ? finish(true)
        : null;
  }

  static Future<FractalPaneRoad> load(int seed) async {
    final puzzle = (await FractalLevels.load()).gameFor(1, seed: seed);
    if (puzzle == null) throw StateError('Missing first Fractal field');
    return FractalPaneRoad(puzzle);
  }
}

class CatsPaneRoad extends LinkedGridRoad {
  CatsPaneRoad(this.board) : super(816) {
    restart();
  }

  final cats.CatsBoard board;
  final marks = <int, cats.CatMark>{};
  final _notes = <(int, cats.CatMark)>[];
  bool noteTool = false;
  int _moves = 0;
  static const errorLimit = 3;

  @override
  int get paneSize => board.n;
  @override
  int get moves => _moves;
  @override
  int get possible => board.n;
  @override
  int get score => found.length;
  Set<int> get found => {
    for (final e in marks.entries)
      if (e.value == cats.CatMark.cat) e.key,
  };
  int index(GridAddress cell) => cell.r * board.n + cell.c;
  bool revealed(int i) =>
      marks[i] == cats.CatMark.cat || marks[i] == cats.CatMark.miss;

  @override
  void resetBoard() {
    resetLinked();
    marks.clear();
    _notes.clear();
    noteTool = false;
    _moves = 0;
  }

  void setNoteTool(bool value) {
    if (!canEdit) return;
    noteTool = value;
    refreshGateChoices();
  }

  @override
  bool get canUndo => canEdit && _notes.any((entry) => !revealed(entry.$1));

  @override
  void undo() {
    if (!canUndo) return;
    while (_notes.isNotEmpty && revealed(_notes.last.$1)) {
      _notes.removeLast();
    }
    final (i, before) = _notes.removeLast();
    if (before == cats.CatMark.empty) {
      marks.remove(i);
    } else {
      marks[i] = before;
    }
    refreshGateChoices();
  }

  @override
  bool canChange(GridAddress cell) => !revealed(index(cell));

  @override
  bool roadAccepts(GridAddress cell) =>
      noteTool || board.solution[cell.r] == cell.c;

  @override
  RoadStatus? applyCell(GridAddress cell) {
    final i = index(cell);
    _moves++;
    if (noteTool) {
      final was = marks[i] ?? cats.CatMark.empty;
      _notes.add((i, was));
      if (was == cats.CatMark.cross) {
        marks.remove(i);
      } else {
        marks[i] = cats.CatMark.cross;
      }
      emitCue(RunnerCueKind.boardMove);
      return null;
    }
    final right = roadAccepts(cell);
    marks[i] = right ? cats.CatMark.cat : cats.CatMark.miss;
    if (right) {
      if (cats.catsSolved(board, found)) return finish(true);
      emitCue(RunnerCueKind.gateCorrect);
    } else {
      errors++;
      emitCue(RunnerCueKind.gateWrong);
      if (errors >= errorLimit) return finish(false);
    }
    return null;
  }

  static Future<CatsPaneRoad> load() async {
    final step = catsMapAt(1);
    final deal = step.size
        ? dealCatsSizeLevel(step.level, 0)
        : dealCatsLevel(step.level, 'cats|L${step.level}|A0');
    if (deal == null) throw StateError('Missing first Cats field');
    return CatsPaneRoad(deal.puzzle.board);
  }
}

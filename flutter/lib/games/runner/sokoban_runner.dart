import '../languages/json_asset.dart';
import '../puzzles/engine.dart';
import '../puzzles/fixed_task.dart';
import '../puzzles/frame.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Arrow gates send exactly one real direction to the native Sokoban
/// midend. Neither the gate nor the renderer reconstructs the puzzle rules.
class SokobanRunner extends LiveLaneRun with RunnerCueSource {
  SokobanRunner(this.engine, this.intro, this.task)
    : _game = engine.indexOf('Sokoban'),
      super(747) {
    if (_game < 0 || intro.mode != 'Sokoban' || task.mode != 'Sokoban') {
      throw StateError('Missing native Sokoban');
    }
    restart();
  }

  static Future<({FixedPuzzleTask intro, FixedPuzzleTask main})>
  loadTasks() async {
    final authored =
        await loadJsonAsset('assets/levels/spatial-trail.json') as List;
    FixedPuzzleTask find(bool intro) {
      final row = authored.cast<Map>().firstWhere(
        (entry) =>
            entry['track'] == 'Sokoban' &&
            (entry['intro'] == true) == intro &&
            entry['level'] == 1,
      );
      return FixedPuzzleTask(
        id: row['id'] as String,
        mode: row['track'] as String,
        params: row['params'] as String,
        seed: row['seed'] as int,
        level: row['level'] as int,
      );
    }

    return (intro: find(true), main: find(false));
  }

  final TathamEngine engine;
  final FixedPuzzleTask intro;
  final FixedPuzzleTask task;
  final int _game;
  String? _snapshot;
  late PuzzleFrame frame;
  late List<List<int>> colours;
  late ({int w, int h}) boardSize;
  SokobanArt? art;
  var _moves = 0;
  var _initial = 0;
  var _status = 0;
  var _tutorial = true;
  int? _lane;
  static const arrows = ['←', '↑', '↓', '→'];
  static const cursors = [2, 0, 1, 3];
  static const _offsets = [(-1, 0), (0, -1), (0, 1), (1, 0)];

  @override
  double get firstGate => 10;
  @override
  double get stationGap => 10;
  @override
  double get roadSpeed => 10;
  int get moves => _moves;
  bool get inTutorial => _tutorial;
  bool? lastMoved;
  bool get canUndo =>
      _lane == null && moves > 0 && phase == RunnerPhase.running;
  @override
  int get possible => _initial;
  @override
  int get goal => possible;
  @override
  int get score =>
      _status > 0 ? possible : (possible - _unplaced).clamp(0, possible);
  @override
  double get progress => possible == 0 ? 0 : score / possible;

  int get _unplaced =>
      art?.tiles
          .where(
            (cell) =>
                cell.marks.contains(SokobanMark.crate) &&
                !cell.marks.contains(SokobanMark.target),
          )
          .length ??
      _initial;

  bool get pushing {
    final route = _lane;
    final board = art;
    if (route == null || board == null) return false;
    final worker = board.tiles.firstWhere(
      (t) => t.marks.contains(SokobanMark.worker),
    );
    final (dx, dy) = _offsets[route];
    final ahead = worker.rect.center.translate(
      dx * board.tile,
      dy * board.tile,
    );
    return board.tiles.any(
      (t) => t.rect.contains(ahead) && t.marks.contains(SokobanMark.crate),
    );
  }

  void _refresh() {
    boardSize = engine.size;
    colours = engine.colours;
    frame = PuzzleFrame.parse(engine.draw());
    art = SokobanArt.parse(frame, boardSize);
    _status = engine.status;
    _snapshot = engine.saveGame();
  }

  void _apply(void Function() action) {
    engine.withBoardPreserved(() {
      if (!engine.ownsBoard &&
          (_snapshot == null || !engine.restoreGame(_game, _snapshot!))) {
        throw StateError('Could not resume the Sokoban board');
      }
      action();
      _refresh();
    });
  }

  @override
  void resetBoard() {
    _tutorial = true;
    _openTask(intro);
    clearCues();
  }

  void _openTask(FixedPuzzleTask board) {
    engine.withBoardPreserved(() {
      if (!engine.start(_game, board.params, board.seed)) {
        throw StateError('Could not open the Sokoban board');
      }
      _refresh();
    });
    _initial =
        art?.tiles.where((t) => t.marks.contains(SokobanMark.crate)).length ??
        0;
    if (_initial == 0 || _snapshot == null) {
      throw StateError('Incomplete Sokoban board');
    }
    _moves = 0;
    _lane = null;
    lastMoved = null;
  }

  @override
  RunnerQuestion nextStation() {
    _lane = null;
    return const RunnerQuestion('↦', arrows, -1);
  }

  void undoMove() {
    if (!canUndo) return;
    _apply(() {
      if (engine.undo()) _moves--;
    });
    lastMoved = null;
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running || lane < 0 || lane >= arrows.length) {
      return;
    }
    _lane = lane;
    super.choose(lane);
  }

  @override
  void advance(double seconds) {
    if (_lane != null) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final before = score;
    _apply(() {
      final initial = engine.statePos;
      engine.cursor(cursors[lane]);
      lastMoved = engine.statePos > initial;
      if (lastMoved!) _moves++;
    });
    if (_tutorial && _status > 0) {
      _tutorial = false;
      _openTask(task);
      emitCue(RunnerCueKind.checkpoint);
      return null;
    }
    if (lastMoved == false) {
      emitCue(RunnerCueKind.gateWrong);
    } else if (score > before) {
      emitCue(RunnerCueKind.checkpoint);
    }
    if (_status == 0) return null;
    emitCue(_status > 0 ? RunnerCueKind.won : RunnerCueKind.lost);
    return _status > 0 ? RoadStatus.won : RoadStatus.failed;
  }
}

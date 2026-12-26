import 'package:flutter/services.dart' show rootBundle;

import '../cake_place/model.dart' as place;
import '../cake_sort/board.dart' show CakeSkin;
import '../cake_sort/level_bank.dart' show loadCakeLevelBank;
import '../cake_sort/model.dart' as cake;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The two original games share a rule and the exact opening deal, but
/// keep their own controls, visuals, route and runtime identities.
class SliceSortRoad extends BoardPathRunner {
  SliceSortRoad(this.level, this.skin)
    : super(skin == CakeSkin.pizza ? 827 : 826) {
    restart();
  }

  static Future<SliceSortRoad> load(CakeSkin skin) async =>
      SliceSortRoad((await loadCakeLevelBank()).byLevel(1), skin);

  final cake.CakeLevel level;
  final CakeSkin skin;
  late cake.CakeBoard board;
  final _history = <cake.CakeBoard>[];
  int? sourcePlate;
  int? carriedType;
  int wrongTurns = 0;

  int get moves => _history.length;
  bool get canUndo => canEdit && _history.isNotEmpty;
  int get stars => cake.starsFor(moves, level.circles, level.min, level.path);
  int _sectors(Iterable<List<int>> plates) =>
      plates.fold(0, (count, plate) => count + plate.length);
  @override
  int get score =>
      ((_sectors(level.plates) +
          _sectors(level.queue) -
          _sectors(board.plates) -
          _sectors(board.queue)) ~/
      cake.circle);
  @override
  int get goal => level.circles;
  @override
  int get possible => goal;
  @override
  double get progress => score / goal;

  @override
  void resetBoard() {
    resetClock();
    board = level.freshBoard();
    _history.clear();
    sourcePlate = carriedType = null;
    wrongTurns = 0;
  }

  void selectPlate(int i) {
    if (!canEdit || i < 0 || i >= board.length || board.isEmpty(i)) return;
    if (sourcePlate == i) {
      clearSelection();
      return;
    }
    sourcePlate = i;
    carriedType = null;
    refreshGateChoices();
  }

  void carryType(int type) {
    final source = sourcePlate;
    if (!canEdit || source == null || !board.plates[source].contains(type)) {
      return;
    }
    carriedType = type;
    refreshGateChoices();
  }

  void clearSelection() {
    if (!canEdit) return;
    sourcePlate = carriedType = null;
    refreshGateChoices();
  }

  void undoMove() {
    if (!canUndo) return;
    board = _history.removeLast();
    clearSelection();
  }

  bool canDeliver(int lane) =>
      carriedType != null &&
      lane >= 0 &&
      lane < board.length &&
      lane != sourcePlate &&
      board.canPlace(lane, carriedType!);

  @override
  List<String> get gates => [
    for (var i = 0; i < board.length; i++)
      if (carriedType != null && sourcePlate != i)
        '${i + 1}'
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    var allowed = 0;
    for (var i = 0; i < board.length; i++) {
      if (canDeliver(i)) allowed |= 1 << i;
    }
    return RunnerQuestion('', gates, -1, answerMask: allowed);
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final next = cake.moveType(board, sourcePlate!, carriedType!, lane);
    if (next == null) {
      wrongTurns++;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    final before = score;
    _history.add(board);
    board = next;
    sourcePlate = carriedType = null;
    if (board.isCleared) return finish(true);
    // A few authored deals have legal-looking dead ends; keep the board
    // available for undo rather than treating the absence of moves as a win.
    emitCue(
      score > before ? RunnerCueKind.checkpoint : RunnerCueKind.boardMove,
    );
    return null;
  }
}

/// A different source game: the runner places an entire plate, never a
/// single sector. Sectors move between neighbouring plates on their own.
class CakePlaceRoad extends BoardPathRunner {
  CakePlaceRoad(this.level) : super(828) {
    restart();
  }

  static Future<CakePlaceRoad> load() async {
    final raw = await rootBundle.loadString('assets/levels/cake_place.json');
    return CakePlaceRoad(place.PlaceLevelSet.fromJsonString(raw).byLevel(1));
  }

  final place.PlaceLevel level;
  late place.PlaceGame game, shown;
  final _history = <place.PlaceGame>[];
  List<place.PlaceGame> _frames = const [];
  int _frame = 0;
  double _frameTime = 0;
  int? handSlot;
  int? row;
  int rejected = 0;
  bool reducedMotion = false;

  bool get animating => _frames.isNotEmpty;
  int get animationFrame => _frame;
  int get animationLength => _frames.length;
  bool get canUndo => canEdit && _history.isNotEmpty && !game.won;
  int get moves => game.used;
  int get stars => place.placeStars(game.used, level.reference);
  List<int>? get cargo => handSlot == null ? null : game.handPlate(handSlot!);
  @override
  int get score => game.done;
  @override
  int get goal => level.goal;
  @override
  int get possible => goal;
  @override
  double get progress => score / goal;
  @override
  bool get inputUnlocked => !animating;

  @override
  void resetBoard() {
    resetClock();
    _history.clear();
    _frames = const [];
    _frame = 0;
    _frameTime = 0;
    shown = game = place.PlaceGame.start(level);
    handSlot = _firstInHand();
    row = null;
    rejected = 0;
  }

  int? _firstInHand() {
    final i = game.hand.indexWhere((entry) => entry != null);
    return i < 0 ? null : i;
  }

  void selectHand(int slot) {
    if (!canEdit ||
        animating ||
        game.lost ||
        slot < 0 ||
        slot >= place.handSize ||
        game.handPlate(slot) == null) {
      return;
    }
    handSlot = slot;
    refreshGateChoices();
  }

  void selectRow(int selected) {
    if (!canEdit ||
        animating ||
        game.lost ||
        selected < 0 ||
        selected >= level.rows) {
      return;
    }
    row = selected;
    refreshGateChoices();
  }

  void undoMove() {
    if (!canUndo) return;
    _frames = const [];
    _frame = 0;
    _frameTime = 0;
    shown = game = _history.removeLast();
    handSlot = _firstInHand();
    refreshGateChoices();
  }

  int? cellForLane(int lane) => row != null && lane >= 0 && lane < level.cols
      ? row! * level.cols + lane
      : null;
  String cellLabel(int cell) =>
      '${String.fromCharCode(65 + cell % level.cols)}${(cell ~/ level.cols) + 1}';
  bool canDeliver(int lane) {
    final cell = cellForLane(lane), slot = handSlot;
    return !animating &&
        cell != null &&
        slot != null &&
        game.canPlace(slot, cell);
  }

  @override
  List<String> get gates => [
    for (var lane = 0; lane < level.cols; lane++)
      if (cellForLane(lane) case final cell?
          when !animating && !game.lost && handSlot != null)
        cellLabel(cell)
      else
        BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    var mask = 0;
    for (var i = 0; i < level.cols; i++) {
      if (canDeliver(i)) mask |= 1 << i;
    }
    return RunnerQuestion('', gates, -1, answerMask: mask);
  }

  RoadStatus? _completedMove() {
    if (game.won) return finish(true);
    // Like the original, a blocked table can still be repaired by undo.
    if (game.lost) emitCue(RunnerCueKind.gateWrong);
    return null;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    final slot = handSlot!;
    final frames = game.place(slot, cellForLane(lane)!);
    if (frames == null) {
      rejected++;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    final before = game;
    _history.add(before);
    game = frames.last;
    handSlot = game.handPlate(slot) == null ? _firstInHand() : slot;
    emitCue(
      game.done > before.done
          ? RunnerCueKind.checkpoint
          : RunnerCueKind.boardMove,
    );
    if (reducedMotion || frames.length < 2) {
      shown = game;
      return _completedMove();
    }
    _frames = frames;
    _frameTime = .26;
    _frame = 0;
    shown = frames.first;
    return null;
  }

  @override
  bool tick(double seconds) {
    if (!animating) return true;
    _frameTime -= seconds;
    if (_frameTime > 1e-8) return false;
    shown = _frames[++_frame];
    if (_frame == _frames.length - 1) {
      _frames = const [];
      final result = _completedMove();
      if (result != null) {
        timeoutStation(result);
      } else {
        refreshGateChoices();
      }
    } else {
      _frameTime += .26;
    }
    return false;
  }
}

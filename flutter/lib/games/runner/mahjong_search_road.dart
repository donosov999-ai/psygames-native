import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../mahjong/model.dart';
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The source layout retains its layers and blocking rules. Selecting a
/// tile stages it; crossing a different tile's gate attempts to pair it.
class MahjongSearchRoad extends BoardPathRunner {
  MahjongSearchRoad(this.layout, this.seed) : super(836) {
    restart();
  }

  static Future<MahjongSearchRoad> load(int seed) async {
    final raw = await rootBundle.loadString(
      'assets/levels/mahjong_layouts.json',
    );
    final layout = MahjongLayouts.fromJson(raw).forLevel(1);
    if (layout == null) {
      throw const FormatException('Missing first Mahjong layout');
    }
    return MahjongSearchRoad(layout, seed);
  }

  final LevelLayout layout;
  final int seed;
  final cfg = mahjongLevel(1);
  static const lanesPerPage = 5;
  static const _symbols = 36;
  late Random _rng;
  late Deal deal;
  List<Tile> get tiles => deal.tiles;
  late List<bool> alive;
  final _history = <List<bool>>[];
  int? source;
  int page = 0, errors = 0, blockedAttempts = 0, undos = 0, shuffles = 0;
  List<int> blockers = const [];
  double _blockerDelay = 0;
  bool _shuffleChecked = false;
  Deal? _shufflePlan;

  int get pages => (tiles.length + lanesPerPage - 1) ~/ lanesPerPage;
  int get openPairs => availablePairs(tiles, alive);
  bool get canUndo => canEdit && undos < undosPerLevel && _history.isNotEmpty;
  bool get canShuffleRemaining =>
      canEdit &&
      canShuffle(cfg.shuffles, shuffles) &&
      (openPairs > 0 || !_getShuffle().isEmpty);
  @override
  int get score => (alive.length - alive.where((inPlay) => inPlay).length) ~/ 2;
  @override
  int get goal => possible;
  @override
  int get possible => tiles.length ~/ 2;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    _rng = Random(seed);
    deal = dealSolvable(layout.places, _symbols, rnd: _rng.nextDouble);
    if (deal.tiles.isEmpty) {
      throw StateError('First Mahjong deal is not playable');
    }
    alive = List<bool>.filled(tiles.length, true);
    _history.clear();
    source = null;
    page = errors = blockedAttempts = undos = shuffles = 0;
    _resetHighlights();
    _forgetShuffle();
  }

  int? tileForLane(int lane) {
    if (lane < 0 || lane >= lanesPerPage) return null;
    final id = page * lanesPerPage + lane;
    return id < tiles.length ? id : null;
  }

  void setPage(int next) {
    if (!canEdit || next < 0 || next >= pages) return;
    page = next;
    refreshGateChoices();
  }

  void stageTile(int id) {
    if (!canEdit || id < 0 || id >= tiles.length || !alive[id]) return;
    if (source == id) {
      source = null;
      refreshGateChoices();
    } else if (source == null) {
      if (!isFree(tiles, alive, id)) {
        _markBlocked(id);
      } else {
        source = id;
        _resetHighlights();
        refreshGateChoices();
      }
    } else {
      setPage(id ~/ lanesPerPage);
    }
  }

  void _resetHighlights() {
    blockers = const [];
    _blockerDelay = 0;
  }

  void _markBlocked(int id) {
    blockedAttempts++;
    blockers = blockersOf(tiles, alive, id);
    _blockerDelay = .9;
    emitCue(RunnerCueKind.gateWrong);
  }

  Deal _getShuffle() {
    if (!_shuffleChecked) {
      _shuffleChecked = true;
      _shufflePlan = dealSolvable(
        [
          for (final (id, tile) in tiles.indexed)
            if (alive[id]) Place(x: tile.x, y: tile.y, layer: tile.layer),
        ],
        _symbols,
        rnd: _rng.nextDouble,
      );
    }
    return _shufflePlan!;
  }

  void _forgetShuffle() {
    _shuffleChecked = false;
    _shufflePlan = null;
  }

  void shuffleRemaining() {
    if (!canShuffleRemaining) return;
    final replacement = _getShuffle();
    if (replacement.isEmpty) return;
    var next = 0;
    for (final (id, tile) in tiles.indexed) {
      if (alive[id]) tile.symbol = replacement.tiles[next++].symbol;
    }
    shuffles++;
    source = null;
    _history.clear();
    _resetHighlights();
    _forgetShuffle();
    refreshGateChoices();
  }

  void undoPair() {
    if (!canUndo) return;
    alive = _history.removeLast();
    undos++;
    source = null;
    _resetHighlights();
    _forgetShuffle();
    refreshGateChoices();
  }

  bool _offers(int? id) =>
      id != null && source != null && id != source && alive[id];

  @override
  List<String> get gates => [
    for (var lane = 0; lane < lanesPerPage; lane++)
      _offers(tileForLane(lane))
          ? '${tileForLane(lane)! + 1}'
          : BoardPathRunner.blank,
  ];

  @override
  RunnerQuestion nextStation() {
    var mask = 0;
    for (var lane = 0; lane < lanesPerPage; lane++) {
      final id = tileForLane(lane);
      if (_offers(id) &&
          isFree(tiles, alive, id!) &&
          tiles[id].symbol == tiles[source!].symbol) {
        mask |= 1 << lane;
      }
    }
    return RunnerQuestion('', gates, -1, answerMask: mask);
  }

  @override
  RoadStatus? submitGate(int lane) {
    final id = tileForLane(lane);
    if (!_offers(id)) return null;
    final next = id!;
    if (!isFree(tiles, alive, next)) {
      _markBlocked(next);
      return null;
    }
    if (tiles[source!].symbol != tiles[next].symbol) {
      errors++;
      source = next;
      emitCue(RunnerCueKind.gateWrong);
      return null;
    }
    _history.add([...alive]);
    alive[source!] = alive[next] = false;
    source = null;
    _resetHighlights();
    _forgetShuffle();
    if (score == goal) return finish(true);
    emitCue(RunnerCueKind.gateCorrect);
    return null;
  }

  @override
  bool tick(double seconds) {
    if (_blockerDelay > 0 && (_blockerDelay -= seconds) <= 0) {
      _resetHighlights();
    }
    return true;
  }
}

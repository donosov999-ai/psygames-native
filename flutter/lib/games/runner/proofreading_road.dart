import 'dart:math';

import '../../shell/l10n.dart';
import '../proofreading/model.dart';
import 'road.dart';
import 'runner_cues.dart';
import 'search_board_roads.dart';

/// Each physical row has two banks of four columns. Staging a bank does
/// not touch the 8×8 source field; crossing a gate performs one source tap.
class ProofreadingRoad extends SearchBoardRoad {
  ProofreadingRoad(this.seed, this.script) : super(840) {
    restart();
  }

  final int seed;
  final String script;
  late ProofGame source;
  int? wrongAt;
  double _wrongLeft = 0;

  static Future<ProofreadingRoad> load(int seed) async {
    final scripts = await ProofScripts.load();
    return ProofreadingRoad(
      seed,
      proofScriptFor(param: '', locale: L.locale, known: scripts.byId.keys),
    );
  }

  int get physicalRows => source.params.rows;
  int get physicalColumns => source.params.cols;
  int get secondsLeft => max(0, source.params.timeLimitSec - elapsed.floor());

  @override
  int get rowCount => physicalRows * 2;
  @override
  int get columnCount => 4;
  @override
  bool get reviewing => false;
  @override
  double get roadSpeed => 16;
  @override
  int get score => source.found.length;
  @override
  int get goal => (possible * source.params.minFoundPct).ceil();
  @override
  int get possible => source.grid.total;
  @override
  double get progress => score / possible;

  @override
  void resetBoard() {
    resetClock();
    source = ProofGame(
      level: 1,
      script: script,
      rnd: Random(seed),
      nowMs: () => (elapsed * 1000).floor(),
    )..begin();
    wrongAt = selectedRow = null;
    _wrongLeft = 0;
  }

  @override
  int cellAt(int row, int column) =>
      (row ~/ 2) * physicalColumns + (row % 2) * columnCount + column;

  @override
  String cellName(int row, int column) =>
      '${String.fromCharCode(65 + (row % 2) * columnCount + column)}${row ~/ 2 + 1}';

  @override
  bool acceptsCell(int id) => !source.found.contains(id);

  @override
  bool matchesCell(int id) => true; // gate art never reveals a match

  void hint() {
    if (canEdit) source.takeHint();
  }

  @override
  RoadStatus? submitCell(int id) {
    switch (source.tap(id)) {
      case ProofTap.hit:
        wrongAt = null;
        emitCue(RunnerCueKind.gateCorrect);
        if (source.finished) return finish(source.passed);
      case ProofTap.wrong:
        wrongAt = id;
        _wrongLeft = .35;
        emitCue(RunnerCueKind.gateWrong);
      case ProofTap.ignored:
        break;
    }
    return null;
  }

  @override
  bool tick(double seconds) {
    if (_wrongLeft > 0 && (_wrongLeft -= seconds) <= 0) wrongAt = null;
    if (!source.timeUp) return true;
    source.stopByTime();
    timeoutStation(finish(source.passed));
    return false;
  }
}

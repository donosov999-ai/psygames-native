import '../scholars_mate/check.dart' show ScholarsPuzzle, movesFrom;
import '../scholars_mate/deck.dart';
import '../scholars_mate/game.dart';
import '../scholars_mate/ladder.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Choose the source on the board; only crossing an active gate taps the
/// destination in the original session. Time, checkmate and pass criteria
/// belong to ScholarsRun, not to the road's scoring.
class ScholarsRunner extends LiveLaneRun with RunnerCueSource {
  ScholarsRunner(ScholarsCorpus corpus, int seed)
    : deck = List.unmodifiable(buildDeck(corpus, level, seed: seed)),
      super(741) {
    if (deck.length != levelParams(level).count) {
      throw StateError('The introductory chess deck is incomplete');
    }
    restart();
  }

  static const level = 1;
  final List<ScholarsPuzzle> deck;
  late ScholarsRun _session;
  double _clock = 0;
  var _departed = false;
  var _verdictShown = false;
  var _page = 0;

  @override
  double get firstGate => 12;
  @override
  double get stationGap => 12;
  @override
  double get roadSpeed => 9;
  @override
  int get possible => deck.length;
  @override
  int get goal => possible - missAllowance(level);
  @override
  int get score => _session.attempts.where((a) => a.correct).length;
  @override
  double get progress => _session.attempts.length / possible;

  int get position => _session.step;
  String get fen => _session.fen;
  bool get whiteBottom => _session.whiteBottom;
  String? get selected => _session.selected;
  List<String> get legalTargets => List.unmodifiable(_session.targets);
  int get seconds => _session.secondsLeft.ceil();
  ScholarsAttempt? get lastMove =>
      _verdictShown ? _session.attempts.lastOrNull : null;
  ScholarsVerdict? get verdict => _verdictShown ? _session.verdict : null;
  bool get canSelect =>
      phase == RunnerPhase.running &&
      !_departed &&
      _session.verdict == null &&
      !_session.finished;
  bool get canPage => canSelect && _session.targets.length > 3;

  List<String?> get destinations => List.generate(3, (lane) {
    final i = _page * 3 + lane;
    return i < _session.targets.length ? _session.targets[i] : null;
  });

  bool canChoose(int lane) =>
      phase == RunnerPhase.running &&
      _session.verdict == null &&
      lane >= 0 &&
      lane < 3 &&
      destinations[lane] != null;

  @override
  void resetBoard() {
    _clock = 0;
    _session = ScholarsRun(
      level: level,
      deck: deck,
      now: () => (_clock * 1000).round(),
    );
    _page = 0;
    _departed = false;
    _verdictShown = false;
    clearCues();
  }

  static const _neutral = RunnerQuestion('—', ['—', '—', '—'], -1);

  @override
  RunnerQuestion nextStation() => _neutral;

  void _publishTargets() {
    replaceStation(
      RunnerQuestion(
        selected ?? '—',
        [for (final target in destinations) target ?? '—'],
        -1, // The chess rules, not a fixed road answer, determine correctness.
      ),
    );
  }

  /// A second tap never makes a move directly. An empty selection clears
  /// the gates rather than turning an ordinary chess-square tap into a move.
  void select(String square) {
    if (!canSelect || !RegExp(r'^[a-h][1-8]$').hasMatch(square)) return;
    _page = 0;
    if (selected == square || movesFrom(fen, square).isEmpty) {
      _session.selected = null;
      _session.targets = const [];
    } else {
      _session.tap(square);
    }
    _publishTargets();
  }

  void nextPage() {
    if (!canPage) return;
    _page = (_page + 1) % ((_session.targets.length + 2) ~/ 3);
    _publishTargets();
  }

  @override
  void choose(int lane) {
    if (!canChoose(lane)) return;
    _departed = true;
    super.choose(lane);
  }

  @override
  void steer(int delta) =>
      choose((road.target.round() + delta + 1).clamp(0, 2));

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running ||
        seconds <= 0 ||
        !seconds.isFinite ||
        seconds > .8) {
      return;
    }
    final before = position;
    // For a timed-out station, keep its source verdict frozen until the road
    // clears it. Otherwise advancing the source early could skip a puzzle.
    if (_session.verdict == null || _verdictShown) {
      _clock += seconds;
      _session.tick();
    }
    if (_session.finished) {
      final passed =
          _session.result!.accuracy >= levelThreshold(level, possible);
      road.status = passed ? RoadStatus.won : RoadStatus.failed;
      emitCue(passed ? RunnerCueKind.won : RunnerCueKind.lost);
      return;
    }
    if (before != position) {
      _page = 0;
      _verdictShown = false;
    }
    if (_session.verdict != null && !_verdictShown && !_departed) {
      // Time expired without any departure. Cross the row, without a move.
      _departed = true;
      replaceStation(_neutral);
      super.choose(1);
    }
    if (_departed) super.advance(seconds);
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    if (_session.verdict == null) {
      final destination = destinations[lane];
      if (destination == null) {
        // This can only happen without a selected destination. Keep the same
        // live board, so the puzzle cannot be scored by an empty lane.
        _departed = false;
        return null;
      }
      _session.tap(destination);
    }
    _departed = false;
    _verdictShown = true;
    emitCue(
      lastMove!.correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
    );
    return null;
  }
}

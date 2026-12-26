import 'dart:math';

import '../languages/json_asset.dart';
import '../word_pairs/model.dart';
import 'live_lane_run.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Timed study, then untimed recall. Choosing a lane starts a short approach;
/// a physical crossing commits the answer to the original WordPairsSession.
class WordPairsRunner extends LiveLaneRun
    with RunnerCueSource
    implements RunnerInputGate {
  WordPairsRunner(this.content, this.locale, this.seed) : super(739) {
    restart();
  }

  static Future<WordPairsContent> loadContent() async =>
      WordPairsContent.fromJson(
        await loadJsonAsset('assets/word-pairs.json') as Map,
      );

  final WordPairsContent content;
  final String locale;
  final int seed;
  late WordPairsSession _session;
  late List<WordPair> _promptOrder;
  double _studyRemaining = 0;
  var _page = 0;
  var _departed = false;

  @override
  double get firstGate => 18;
  @override
  double get stationGap => 18;
  @override
  double get roadSpeed => 8;
  @override
  bool get inputUnlocked => _session.phase == WordPairsPhase.match;
  @override
  int get possible => _session.pairs.length;
  @override
  int get goal => possible - wordPairsMaxErrors(possible);
  @override
  int get score => _session.score.clamp(0, _session.matched.length);
  @override
  double get progress => _session.matched.length / possible;

  List<WordPair> get studyPairs =>
      inputUnlocked || _session.phase == WordPairsPhase.result
      ? const []
      : List.unmodifiable(_session.pairs);
  int get studySeconds => _studyRemaining.ceil();
  int get errors => _session.errors;
  int get allowedErrors => wordPairsMaxErrors(possible);
  int get matched => _session.matched.length;
  bool get canRotate => inputUnlocked && !_departed && _available.length > 3;

  List<String> get _available {
    final completed = {
      for (final pair in _session.pairs)
        if (_session.matched.contains(pair.id)) pair.right,
    };
    return _session.right.where((w) => !completed.contains(w)).toList();
  }

  WordPair get _current =>
      _promptOrder.firstWhere((pair) => !_session.matched.contains(pair.id));

  List<String?> get visibleOptions {
    if (!inputUnlocked) return const [];
    final choices = _available;
    return List.generate(
      3,
      (lane) => lane < choices.length
          ? choices[(lane + _page) % choices.length]
          : null,
    );
  }

  @override
  void resetBoard() {
    final rng = Random(seed);
    _session = WordPairsSession.build(
      content: content,
      locale: locale,
      targetLocale: locale,
      mode: 'random',
      level: 1,
      seen: const [],
      random: rng,
    ).session;
    if (_session.pairs.length != wordPairsLevelParams(1).pairCount) {
      throw StateError('The packaged word-pairs deck is incomplete');
    }
    _promptOrder = [..._session.pairs]..shuffle(rng);
    _studyRemaining = _session.memorizeMs / 1000;
    _page = 0;
    _departed = false;
    clearCues();
  }

  RunnerQuestion _station() {
    if (!inputUnlocked) {
      // Labels must not expose word pairs while the road is behind the study.
      return const RunnerQuestion('—', ['—', '—', '—'], -1);
    }
    final choices = visibleOptions;
    return RunnerQuestion(_current.left, [
      for (final choice in choices) choice ?? '—',
    ], choices.indexOf(_current.right));
  }

  @override
  RunnerQuestion? nextStation() {
    _departed = false;
    if (_session.phase == WordPairsPhase.result) return null;
    return _station();
  }

  void rotateChoices() {
    if (!canRotate) return;
    _page = (_page + 3) % _available.length;
    replaceStation(_station());
  }

  @override
  void choose(int lane) {
    if (phase != RunnerPhase.running ||
        !inputUnlocked ||
        lane < 0 ||
        lane >= 3 ||
        visibleOptions[lane] == null) {
      return;
    }
    _departed = true;
    super.choose(lane);
  }

  @override
  void steer(int delta) =>
      choose((road.target.round() + delta + 1).clamp(0, 2));

  @override
  void advance(double seconds) {
    if (phase != RunnerPhase.running || seconds <= 0 || !seconds.isFinite) {
      return;
    }
    if (_studyRemaining > 0) {
      _studyRemaining = max(0, _studyRemaining - seconds);
      if (_studyRemaining == 0) {
        _session.startMatching();
        replaceStation(_station());
      }
    } else if (_departed) {
      super.advance(seconds);
    }
  }

  @override
  RoadStatus? commitCrossing(int lane) {
    final word = visibleOptions[lane];
    if (word == null) return null;
    final before = matched;
    _session.tapLeft(_current.id);
    _session.tapRight(word);
    final matchedNow = matched > before;
    if (matchedNow) _page = 0;
    emitCue(matchedNow ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (_session.phase != WordPairsPhase.result) return null;
    emitCue(_session.passed ? RunnerCueKind.won : RunnerCueKind.lost);
    return _session.passed ? RoadStatus.won : RoadStatus.failed;
  }
}

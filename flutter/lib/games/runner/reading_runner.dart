import 'dart:math';

import 'package:flutter/services.dart';

import '../anagrams/model.dart';
import '../rmet/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// A tile is consumed only when the runner crosses its gate. An alternative
/// spelling formed from those tiles counts if classic Anagrams accepts it.
class AnagramRunner extends ReactiveLaneRun {
  AnagramRunner(this.bank, this.seed) : super(768) {
    restart();
  }

  static final level = AnagramLevel.of(1);
  final WordBank bank;
  final int seed;
  late ClassicGame _game;
  late AnagramRound word;
  final _picked = <int>[];
  int completed = 0;
  int _solved = 0;
  bool? lastCorrect;
  String lastWord = '';
  double _showUntil = 0;

  String get assembled => _picked.map((i) => word.letters[i]).join();
  @override
  int get score => _solved;
  @override
  int get possible => level.trials;
  @override
  int get goal => (possible / 2).ceil();
  @override
  double get progress => completed / possible;
  @override
  bool get inputUnlocked => elapsed >= _showUntil;
  @override
  double get stationGap => 9;

  @override
  void resetBoard() {
    resetClock();
    _game = ClassicGame(bank: bank, level: level, rnd: Random(seed));
    word = _game.next();
    completed = _solved = 0;
    lastCorrect = null;
    lastWord = '';
    _showUntil = 0;
    _picked.clear();
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', [
    for (final (i, letter) in word.letters.indexed)
      _picked.contains(i) ? '—' : letter,
  ], -1);

  @override
  bool canAim(int lane) => super.canAim(lane) && !_picked.contains(lane);

  @override
  bool tick(double seconds) => inputUnlocked;

  @override
  RoadStatus? submitGate(int lane) {
    if (!_picked.contains(lane) && lane >= 0 && lane < word.letters.length) {
      _picked.add(lane);
    }
    if (_picked.length < word.letters.length) return null;
    lastWord = assembled;
    final correct = _game.accepts(lastWord);
    lastCorrect = correct;
    _showUntil = elapsed + .65;
    emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    if (correct) return _nextWord(solved: true);
    // A wrong ordering is a retry, not an invisible dead end.
    _picked.clear();
    return null;
  }

  RoadStatus? _nextWord({required bool solved}) {
    if (solved) _solved++;
    completed++;
    _picked.clear();
    if (completed >= possible) return finish(score >= goal);
    word = _game.next();
    return null;
  }

  void clearLetters() {
    if (phase != RunnerPhase.running || !inputUnlocked) return;
    _picked.clear();
    aimedGate = null;
    replaceStation(nextStation());
  }

  void skipWord() {
    if (phase != RunnerPhase.running || !inputUnlocked) return;
    aimedGate = null;
    lastCorrect = null;
    lastWord = '';
    timeoutStation(_nextWord(solved: false));
  }
}

/// The actual eye-image exercise: the image is the stimulus and all four
/// source emotion words are traversable gates. No text hint exposes the answer.
class EmotionRunner extends ReactiveLaneRun {
  EmotionRunner(this.content, this.locale, this.seed) : super(769) {
    restart();
  }

  static const trials = 9;
  final RmetContent content;
  final String locale;
  final int seed;
  late RmetSession session;
  double _shownAt = 0;
  double _showUntil = 0;
  ({String? file, String chosen, bool correct})? feedback;

  @override
  int get score => session.hits;
  @override
  int get possible => trials;
  @override
  int get goal => (possible * 2 / 3).ceil();
  @override
  double get progress => (session.hits + session.errors) / possible;
  @override
  bool get inputUnlocked => elapsed >= _showUntil;
  @override
  double get stationGap => 13;

  @override
  void resetBoard() {
    resetClock();
    session = RmetSession.start(content, locale, trials, seed: seed);
    _shownAt = _showUntil = 0;
    feedback = null;
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion(
    '',
    List.unmodifiable(session.options),
    session.options.indexOf(session.current.correctFor(locale)),
  );

  @override
  bool tick(double seconds) => inputUnlocked;

  @override
  RoadStatus? submitGate(int lane) {
    final file = session.currentFile;
    final choice = session.options[lane];
    session.answer(choice, ((elapsed - _shownAt) * 1000).round());
    final correct = session.feedback!.correct;
    feedback = (file: file, chosen: choice, correct: correct);
    emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    session.next();
    if (session.finished) return finish(session.metrics.passed);
    _shownAt = _showUntil = elapsed + .75;
    return null;
  }

  static Future<RmetContent> readContent() async => RmetContent.fromJsonString(
    await rootBundle.loadString('assets/rmet.json', cache: false),
  );
}

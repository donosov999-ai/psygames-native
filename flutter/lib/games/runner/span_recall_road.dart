import 'dart:math' as math;

import '../languages/json_asset.dart';
import '../ospan/model.dart' as math_span;
import '../reading_span/model.dart' as reading;
import 'board_path_runner.dart';
import 'pilot_run.dart';
import 'road.dart';
import 'runner_cues.dart';

enum SpanRoadStage { judge, reveal, hold, recall }

/// Judgments and recall produce independent results. During recall neither
/// the gate layout nor immediate feedback knows the next expected token.
abstract class SpanRecallRoad extends BoardPathRunner {
  SpanRecallRoad(super.levelId, this.seed, this.language);
  final int seed;
  final String language;
  static const pageSize = 4;
  static const commitMark = '→';
  static const yesMark = '✓';
  static const noMark = '×';

  SpanRoadStage stage = SpanRoadStage.judge;
  int judged = 0, judgeHits = 0;
  int? recallErrors;
  double _wait = 0;
  int page = 0;
  bool sending = false;
  final _draft = <String>[];
  List<String> get draft => List.unmodifiable(_draft);

  /// The stable choices do not change based on the current answer slot.
  List<String> get bank;
  String get stimulus;
  bool get correctJudgment;
  bool judge(bool decision);
  void startDeal();
  String? get visibleToken => null;
  int get letterMs => 0;
  int get holdMs => 0;
  int assess(List<String> input);
  int get recallScore;
  bool get mathJudgment;

  bool get waiting =>
      stage == SpanRoadStage.reveal || stage == SpanRoadStage.hold;
  bool get recalling => stage == SpanRoadStage.recall;
  bool get canEditRecall => canEdit && recalling;
  int get pageCount => (bank.length / pageSize).ceil();
  List<String> get pageChoices =>
      bank.skip(page * pageSize).take(pageSize).toList();
  @override
  double get stationGap => 8;
  @override
  bool get inputUnlocked => !waiting;
  @override
  int get score => recallScore;
  @override
  int get goal => possible;
  @override
  double get progress => recallErrors != null
      ? 1
      : (judged + _draft.length.clamp(0, possible)) / (possible * 2 + 1);

  @override
  void resetBoard() {
    resetClock();
    stage = SpanRoadStage.judge;
    judged = judgeHits = 0;
    page = 0;
    _wait = 0;
    recallErrors = null;
    _draft.clear();
    sending = false;
    startDeal();
  }

  void pageBy(int delta) {
    if (!canEditRecall || sending || pageCount < 2) return;
    page = (page + delta) % pageCount;
    refreshGateChoices();
  }

  void undoToken() {
    if (!canEditRecall || _draft.isEmpty) return;
    _draft.removeLast();
    refreshGateChoices();
  }

  void toggleSend() {
    if (!canEditRecall) return;
    sending = !sending;
    refreshGateChoices();
  }

  @override
  List<String> get gates {
    const blank = BoardPathRunner.blank;
    if (waiting) return const [blank, blank, blank];
    if (!recalling) return const [yesMark, blank, noMark];
    if (sending) return const [blank, commitMark, blank];
    // One extra place is enough to preserve the source's "extra token"
    // behavior without allowing unbounded drafts.
    final options = _draft.length > possible ? const <String>[] : pageChoices;
    return [...options, ...List.filled(pageSize - options.length, blank)];
  }

  @override
  RunnerQuestion nextStation() {
    final choices = gates;
    final mask = (recalling || waiting)
        ? choices.indexed.fold<int>(
            0,
            (mask, item) =>
                item.$2 == BoardPathRunner.blank ? mask : mask | 1 << item.$1,
          )
        : 1 << (correctJudgment ? 0 : 2);
    return RunnerQuestion('', choices, -1, answerMask: mask);
  }

  void _afterJudge() {
    if (judged < possible) {
      stage = SpanRoadStage.judge;
    } else if (holdMs > 0) {
      stage = SpanRoadStage.hold;
      _wait = holdMs / 1000;
    } else {
      stage = SpanRoadStage.recall;
    }
  }

  @override
  bool tick(double seconds) {
    if (!waiting) return true;
    _wait -= seconds;
    if (_wait <= 1e-8) {
      if (stage == SpanRoadStage.reveal) {
        _afterJudge();
      } else {
        stage = SpanRoadStage.recall;
      }
      refreshGateChoices();
    }
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    if (stage == SpanRoadStage.judge) {
      final correct = judge(lane == 0);
      judged++;
      if (correct) judgeHits++;
      emitCue(correct ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
      if (letterMs > 0) {
        stage = SpanRoadStage.reveal;
        _wait = letterMs / 1000;
      } else {
        _afterJudge();
      }
      return null;
    }
    if (sending) {
      final errors = recallErrors = assess(_draft);
      return finish(errors == 0);
    }
    _draft.add(question!.choices[lane]);
    emitCue(RunnerCueKind.boardMove);
    return null;
  }
}

class ReadingSpanRoad extends SpanRecallRoad {
  ReadingSpanRoad(int seed, String language, this.pool, {this.level = 1})
    : super(820, seed, language) {
    restart();
  }

  final List<reading.RspanSentence> pool;
  final int level;
  late reading.ReadingSpanGame _game;
  late reading.RspanLevelParams _settings;
  late List<String> _bank;

  static Future<ReadingSpanRoad> load(int seed, String language) async {
    final source =
        await loadJsonAsset('assets/reading_span/sentences.json') as List;
    return ReadingSpanRoad(seed, language, [
      for (final row in source)
        reading.RspanSentence.fromJson((row as Map).cast<String, Object?>()),
    ]);
  }

  @override
  void startDeal() {
    final random = math.Random(seed);
    _settings = reading.RspanLevelParams.of(level, pool.length);
    final deal = reading.rspanDeal(pool, possible, const [], random.nextDouble);
    _game = reading.ReadingSpanGame(level: level, seq: deal.picked);
    _bank = List.unmodifiable(
      reading.rspanRecallChoices(_game.seq, pool, language, random.nextDouble),
    );
  }

  @override
  List<String> get bank => _bank;
  @override
  int get possible => _settings.setSize;
  @override
  int get holdMs => _settings.holdMs;
  @override
  bool get mathJudgment => false;
  @override
  String get stimulus =>
      stage == SpanRoadStage.judge ? _game.current.text(language) : '';
  @override
  bool get correctJudgment => _game.current.ok;
  @override
  bool judge(bool decision) => _game.judge(decision);
  @override
  int get recallScore => _game.hits;
  int get sourceScore => _game.score;
  @override
  int assess(List<String> input) {
    _game.check(language, input.join(' '));
    return _game.errors;
  }
}

class OspanRoad extends SpanRecallRoad {
  OspanRoad(int seed, String language) : super(821, seed, language) {
    restart();
  }

  static final _settings = math_span.levelParams(1);
  late List<({math_span.Equation equation, String letter})> _deal;
  int _hits = 0;

  @override
  List<String> get bank =>
      language.startsWith('ru') ? math_span.lettersRu : math_span.lettersEn;
  @override
  int get possible => _settings.setSize;
  @override
  int get letterMs => _settings.letterMs;
  @override
  bool get mathJudgment => true;
  @override
  String? get visibleToken =>
      stage == SpanRoadStage.reveal ? _deal[judged - 1].letter : null;
  @override
  String get stimulus {
    if (stage != SpanRoadStage.judge) return '';
    final eq = _deal[judged].equation;
    return '${eq.left} = ${eq.right}';
  }

  @override
  bool get correctJudgment => _deal[judged].equation.isCorrect;
  @override
  bool judge(bool decision) => decision == correctJudgment;
  @override
  int get recallScore => _hits;

  @override
  void startDeal() {
    _hits = 0;
    final random = math.Random(seed).nextDouble;
    final pool = bank;
    _deal = [
      for (var i = 0; i < possible; i++)
        (
          equation: math_span.makeEquation(
            _settings.mathLoad,
            _settings.hardMath,
            random,
          ),
          letter: pool[(random() * pool.length).floor()],
        ),
    ];
  }

  @override
  int assess(List<String> input) {
    final letters = [for (final trial in _deal) trial.letter];
    _hits = [
      for (final (i, letter) in letters.indexed)
        if (i < input.length && letter == input[i]) i,
    ].length;
    return math_span.ospanRecallErrors(letters, input.join());
  }
}

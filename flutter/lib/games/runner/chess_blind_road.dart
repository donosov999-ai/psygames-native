import 'dart:math';

import '../chess_blind/game.dart';
import '../chess_blind/positions.dart';
import '../chess_blind/questions.dart';
import '../chess_blind/screen.dart'
    show
        blindFirstMs,
        blindStepMs,
        blindMoveAtMs,
        blindHighlightMs,
        blindTailMs,
        blindNoMovesMs,
        revealPickRightMs,
        revealPickWrongMs;
import 'board_path_runner.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Preserve the source's exposure, hidden moves and questions. The six
/// original options stay visible in two banks; crossing chooses one piece.
class ChessBlindRoad extends BoardPathRunner {
  ChessBlindRoad(this.corpus, this.seed) : super(850) {
    restart();
  }

  final PositionCorpus corpus;
  final int seed;
  late ChessBlindGame source;
  double _blindStart = 0, _revealUntil = 0;
  int shownMoves = 0, moveNumber = 0, bank = 0;
  int? highlightedFrom, highlightedTo;
  ({Question question, bool right})? reveal;

  static Future<ChessBlindRoad> load(int seed) async =>
      ChessBlindRoad(await PositionCorpus.load(), seed);

  @override
  int get possible => source.total;
  @override
  int get goal => max(0, possible - 1);
  @override
  int get score => source.right;
  @override
  double get progress => possible == 0 ? 0 : source.asked / possible;
  @override
  bool get inputUnlocked =>
      source.phase == ChessBlindPhase.quiz && reveal == null;

  int get exposeLeft => max(0, (source.params.exposeSec - elapsed).ceil());
  bool get canSelect => canEdit && inputUnlocked;
  bool get masked => source.phase != ChessBlindPhase.expose;
  List<PuzzlePiece> get pieces => switch (source.phase) {
    ChessBlindPhase.expose => source.start,
    ChessBlindPhase.blind => source.piecesAfter(shownMoves),
    _ => source.finalPieces,
  };
  List<String> get options => source.current?.options ?? const [];

  static String label(int i) => String.fromCharCode(65 + i);

  void selectQuestion(int square) {
    if (canSelect && source.select(square)) {
      bank = 0;
      refreshGateChoices();
    }
  }

  void selectBank(int next) {
    if (canSelect && next >= 0 && next * 3 < options.length) {
      bank = next;
      refreshGateChoices();
    }
  }

  @override
  List<String> get gates => [
    for (var i = 0; i < 3; i++)
      if (inputUnlocked && bank * 3 + i < options.length)
        label(bank * 3 + i)
      else
        BoardPathRunner.blank,
  ];

  @override
  void resetBoard() {
    resetClock();
    source = ChessBlindGame.start(
      level: 1,
      corpus: corpus,
      random: Random(seed),
    );
    _blindStart = _revealUntil = 0;
    shownMoves = moveNumber = bank = 0;
    reveal = null;
    highlightedFrom = highlightedTo = null;
  }

  @override
  bool tick(double seconds) {
    switch (source.phase) {
      case ChessBlindPhase.expose:
        if (elapsed >= source.params.exposeSec) {
          source.beginBlind();
          _blindStart = source.params.exposeSec.toDouble();
        }
      case ChessBlindPhase.blind:
        final ms = ((elapsed - _blindStart) * 1000).round();
        highlightedFrom = highlightedTo = null;
        for (final (i, move) in source.moves.indexed) {
          final base = blindFirstMs + i * blindStepMs;
          if (ms >= base) moveNumber = i + 1;
          if (ms >= base + blindMoveAtMs) shownMoves = i + 1;
          if (ms >= base && ms < base + blindHighlightMs) {
            highlightedFrom = move.from;
            highlightedTo = move.to;
          }
        }
        final duration = source.moves.isEmpty
            ? blindNoMovesMs
            : blindFirstMs + source.moves.length * blindStepMs + blindTailMs;
        if (ms >= duration) {
          shownMoves = source.moves.length;
          highlightedFrom = highlightedTo = null;
          source.beginQuiz();
          refreshGateChoices();
        }
      case ChessBlindPhase.quiz:
      case ChessBlindPhase.done:
        if (reveal != null && elapsed >= _revealUntil) {
          reveal = null;
          refreshGateChoices();
        }
        if (source.phase == ChessBlindPhase.done && reveal == null) {
          timeoutStation(finish(source.passed));
          return false;
        }
      case ChessBlindPhase.interference:
        // Level 1 has no interference phase by the original ladder.
        break;
    }
    return inputUnlocked;
  }

  @override
  RoadStatus? submitGate(int lane) {
    final current = source.current;
    final i = bank * 3 + lane;
    if (!inputUnlocked ||
        current == null ||
        lane < 0 ||
        lane >= 3 ||
        i >= options.length) {
      return null;
    }
    final token = options[i];
    final answer = source.answer(piece: token[0], white: token[1] == 'w');
    reveal = (question: current, right: answer);
    _revealUntil =
        elapsed + (answer ? revealPickRightMs : revealPickWrongMs) / 1000;
    emitCue(answer ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
    bank = 0;
    return null;
  }
}

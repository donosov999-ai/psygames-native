import 'dart:math';

import '../chess_blind/ladder.dart';
import 'source.dart';

enum ChessCreditScope { trailOnly }

/// The source level is a difficulty parameter. No personal record presently
/// proves a win on the exact fixed round, so it cannot be used as a credit ID.
final class ChessCreditEntry {
  ChessCreditEntry._({
    required this.round,
    required this.gameId,
    required this.modeId,
    required this.sourceLevel,
    required this.seed,
    required this.corpusItems,
    required this.reason,
  });

  final ChessTrailRound round;
  final String gameId;
  final String modeId;
  final int sourceLevel;
  final int seed;
  final List<List<Object?>> corpusItems;
  final String reason;

  String get trailTaskId => round.taskId;
  String get route => round.data['route'] as String;
  String get difficultyVersion => 'chess/v1';
  String? get sourceLevelId => null;
  ChessCreditScope get scope => ChessCreditScope.trailOnly;

  // The shared ledger accepts trail wins under this ID, with no outgoing or
  // incoming credit for a personal level. Null is the shell's trail-only key.
  ({String id, Null source}) get projectionTask =>
      (id: trailTaskId, source: null);

  Map<String, Object?> toJson() => {
    'trailTaskId': trailTaskId,
    'route': route,
    'gameId': gameId,
    'modeId': modeId,
    'sourceLevel': sourceLevel,
    'sourceLevelId': sourceLevelId,
    'difficultyVersion': difficultyVersion,
    'seed': seed,
    'scope': scope.name,
    'reason': reason,
    'corpusItems': corpusItems,
  };
}

/// Game-side input to the shared trail controller. No profile IO, map
/// ordering, awarding of credit or session lifecycle is owned here.
final class ChessCreditSource {
  const ChessCreditSource(this.source);

  final ChessTrailSource source;

  /// Inputs for shell TrailGenerator, one queue per existing game/mode.
  /// Its allocator owns the interleave and pins a previously issued map.
  List<List<ChessCreditEntry>> get queues => [
    for (final track in ChessTrailTrack.values)
      [for (var level = 1; level <= track.levels; level++) at(track, level)],
  ];

  List<String> get opening => [
    for (final track in ChessTrailTrack.values) at(track, 1).trailTaskId,
  ];

  static String idOf(ChessCreditEntry entry) => entry.trailTaskId;

  static Object identityOf(ChessCreditEntry entry) => entry.round.data;

  Iterable<ChessCreditEntry> get entries sync* {
    for (
      var level = 1;
      ChessTrailTrack.values.any((track) => track.levels >= level);
      level++
    ) {
      for (final track in ChessTrailTrack.values) {
        if (level <= track.levels) yield at(track, level);
      }
    }
  }

  ChessCreditEntry at(ChessTrailTrack track, int level) {
    final round = source.round(track, level);
    final params = round.data['params'] as Map<String, Object?>;
    final seed = params['seed'] as int;
    final rows = round.data['round'] as List<Object?>;
    final (gameId, modeId, reason) = switch (track) {
      ChessTrailTrack.mate => (
        'scholars_mate',
        'levels',
        'Standard wins do not store the ordered FEN, pre-moves and solutions.',
      ),
      ChessTrailTrack.find => (
        'find_move',
        'normal',
        'Historical reports of puzzle IDs do not prove a saved win of this exact versioned round.',
      ),
      ChessTrailTrack.queens => (
        'knights_queens_queens',
        'queens',
        'Personal stars do not bind a win to exact board codes and corpus ordinals.',
      ),
      ChessTrailTrack.tour => (
        'knights_queens_tour',
        'tour',
        'Personal stars do not bind the exact route, rules, time and clean result after Undo.',
      ),
      ChessTrailTrack.solitaire => (
        'solitaire_chess',
        'normal',
        'Personal stars do not bind a win to exact board codes and corpus ordinals.',
      ),
      ChessTrailTrack.memory => (
        'chess_blind',
        puzzleLevelParams(level).quizType.name,
        'Personal results omit the exact starting FEN, hidden moves, questions and stimuli.',
      ),
    };
    final List<List<Object?>> items;
    if (track == ChessTrailTrack.memory) {
      final params = puzzleLevelParams(level);
      final entry = source.memory.pickPuzzle(
        params.pieces,
        puzzleMinUnique(params.quizType, params.questions),
        Random(seed),
      );
      // The corpus has no external stable ID; full FEN is the identity.
      items = [
        ['fen', entry.fen],
        ['realizedRound', ...rows],
      ];
    } else {
      // Preserve the whole row: external corpus ID where present and the exact
      // position/rules behind each ordinal or authored starter.
      items = [for (final row in rows) (row as List).cast<Object?>()];
    }
    return ChessCreditEntry._(
      round: round,
      gameId: gameId,
      modeId: modeId,
      sourceLevel: level,
      seed: seed,
      corpusItems: items,
      reason:
          level == 1 &&
              track != ChessTrailTrack.solitaire &&
              track != ChessTrailTrack.memory
          ? 'Authored starter boards are mixed with stock boards. $reason'
          : reason,
    );
  }
}

import '../picture_pairs/model.dart';
import 'trail_map.g.dart';
import 'trail_sources.dart';

typedef SpanBoardIdentity = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String? boardFingerprint,
});

/// Structural match for the shell's TrailSourceKey (progress.dart).
typedef SpanShellSourceKey = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String variantKey,
});

class SpanCreditSource {
  const SpanCreditSource(this.trailTaskId, this.board, this.reason);

  final String trailTaskId;
  final SpanBoardIdentity board;
  final String reason;

  bool get shared => board.boardFingerprint != null;

  SpanShellSourceKey? get shellKey {
    final fingerprint = board.boardFingerprint;
    if (fingerprint == null) return null;
    return (
      gameId: board.gameId,
      modeId: board.modeId,
      sourceLevelId: board.sourceLevelId,
      difficultyVersion: board.difficultyVersion,
      variantKey: fingerprint,
    );
  }
}

/// Structural match for the shell's TrailTask. Trail-only tasks have no source.
final spanShellTrailTasks =
    List<({String id, SpanShellSourceKey? source})>.unmodifiable([
      for (final row in spanCreditSources.values)
        (id: row.trailTaskId, source: row.shellKey),
    ]);

final _steps = {
  for (final collection in spanTrailSources().values)
    for (final step in collection) step.id: step,
};

final spanCreditSources = Map<String, SpanCreditSource>.unmodifiable({
  for (final id in spanTrailMap) id: _creditFor(_steps[id]!),
});

SpanCreditSource _creditFor(SpanTrailStep step) {
  final parts = step.id.split('/');
  if (parts.first == 'picture-pairs') {
    final key = parts.skip(1).join('/');
    final (mode, version, fingerprint) = pairsAuthoredIdentityAt(step.level)!;
    return SpanCreditSource(step.id, (
      gameId: pairsGameId,
      modeId: mode,
      sourceLevelId: key,
      difficultyVersion: version,
      boardFingerprint: fingerprint,
    ), 'Same authored board and rules in the individual game and on the trail');
  }

  final (game, reason) = switch (parts.first) {
    'matrix' => (
      'memory_matrix',
      'Personal rounds are randomized and legacy stars mix both modes',
    ),
    'corsi' => (
      'corsi',
      'Personal sequences are randomized even within the same layout',
    ),
    'quick-count' => (
      'quick_count',
      'Personal dot flashes are randomly sampled',
    ),
    'spatial' => ('spatial_span', 'Personal sequences are randomized'),
    'n-back' => (
      'n_back',
      'Random stream, adjustable trial count and audio availability',
    ),
    'targets' => (
      'targets',
      'Endurance mode and randomized rounds differ from a single trail stage',
    ),
    'reading-span' => (
      'reading_span',
      'The trail has a fixed text series, independent of the personal freshness pool',
    ),
    'digit-span' => (
      'digit_span_all',
      'The exact digit rows in the trial cannot be inferred from historical stars',
    ),
    'listening-span' => (
      'listening_span',
      'The scored word sequence and language are fixed separately from personal sessions',
    ),
    'mnemonics' => (
      'mnemonics',
      'Fixed rows cannot be credited from the personal ladder shared by three modes',
    ),
    'ospan' => (
      'ospan',
      'The trail fixes the equations and letters; ordinary rounds are random',
    ),
    _ => throw StateError('Unregistered Span source: ${step.id}'),
  };
  return SpanCreditSource(step.id, (
    gameId: game,
    modeId: parts[1],
    sourceLevelId: parts.last,
    difficultyVersion: 'span-trail-v1',
    boardFingerprint: null,
  ), reason);
}

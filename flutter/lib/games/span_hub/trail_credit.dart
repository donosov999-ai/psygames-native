import '../../shell/level_transition.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/progress.dart';
import '../picture_pairs/model.dart';
import 'trail_credit_source.dart';
import 'trail_credit_store.dart';

const spanCreditHub = 'span_grid_trail';

// The host and standalone games use the same durable per-storage queue.
final _ledgers = Expando<TrailCreditLedger>();

TrailCreditLedger _ledger(SharedState state) =>
    _ledgers[state] ??= TrailCreditLedger(
      read: state.get,
      write: state.set,
      applySourceCredit: (profile, source, stars) =>
          applySpanSourceCredit(state, profile, source, stars),
    );

final _bySource = {for (final task in spanShellTrailTasks) ?task.source: task};

TrailGuestCredit? spanGuestCredit(SharedState state, String id) {
  final source = spanCreditSources[id]?.shellKey;
  if (source == null) return null;
  final TrailTask task = (id: id, source: source);
  return TrailGuestCredit(
    task,
    (victory) =>
        _ledger(state).record(hub: spanCreditHub, task: task, victory: victory),
  );
}

Future<void> recordSpanPersonalVictory(
  SharedState state,
  String profile,
  TrailSourceKey source,
  int stars,
) async {
  final task = _bySource[source];
  if (task == null) return;
  await _ledger(state).record(
    hub: spanCreditHub,
    task: task,
    victory: ConfirmedTrailVictory(
      profile: profile,
      origin: TrailVictoryOrigin.ordinaryGame,
      stars: stars,
      source: source,
    ),
  );
}

Future<void> recoverSpanTrailCredits(SharedState state, String profile) =>
    _ledger(state).recover(profile, spanCreditHub);

Map<String, int> spanCreditedTrailStars(SharedState state, String profile) =>
    _ledger(state).stars(profile, spanCreditHub);

/// The ordinary game reads only proven fixed boards and never closes a gap.
int nextSpanCreditedPairsLevel(SharedState state, String profile, int from) {
  final stars = spanCreditedTrailStars(state, profile);
  var level = from;
  while (true) {
    final identity = pairsAuthoredIdentityAt(level);
    if (identity == null) return level;
    final (mode, version, fingerprint) = identity;
    final id =
        _bySource[(
              gameId: pairsGameId,
              modeId: mode,
              sourceLevelId: PairsCommonStep.of(level).key,
              difficultyVersion: version,
              variantKey: fingerprint,
            )]
            ?.id;
    if (id == null || (stars[id] ?? 0) == 0) return level;
    level++;
  }
}

String spanPairsResumeId(String taskId) =>
    'span_grid_${taskId.replaceAll('/', '_')}';

TrailProjection spanCreditProjection(
  SharedState state,
  String profile, {
  required int fromIndex,
}) => TrailProjection(
  tasks: spanShellTrailTasks,
  stars: spanCreditedTrailStars(state, profile),
  fromIndex: fromIndex,
  hasUnfinishedAttempt: (task) =>
      task.source?.gameId == pairsGameId &&
      ResumeStore(
            state,
            spanPairsResumeId(task.id),
            pairsResumeVersion,
            profile: profile,
          ).peek() !=
          null,
);

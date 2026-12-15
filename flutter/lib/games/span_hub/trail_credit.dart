import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail/progress.dart';
import '../picture_pairs/model.dart';
import 'trail_credit_source.dart';
import 'trail_credit_store.dart';

const spanCreditHub = 'span_grid_trail';

final _registrations = Expando<TrailCreditService>();

TrailCreditService spanCreditService(SharedState state) =>
    _registrations[state] ??= (TrailCreditService.of(state)
      ..register(
        hub: spanCreditHub,
        tasks: spanShellTrailTasks,
        applySourceCredit: (profile, source, stars) =>
            applySpanSourceCredit(state, profile, source, stars),
      ));

TrailGuestCredit? spanGuestCredit(SharedState state, String id) =>
    spanCreditService(state).guest(spanCreditHub, id);

Future<void> recordSpanPersonalVictory(
  SharedState state,
  String profile,
  TrailSourceKey source,
  int stars,
) =>
    spanCreditService(state)
        .recordSourceVictory(profile: profile, source: source, stars: stars);

Future<void> recoverSpanTrailCredits(SharedState state, String profile) =>
    spanCreditService(state).recover(spanCreditHub, profile);

Map<String, int> spanCreditedTrailStars(SharedState state, String profile) =>
    spanCreditService(state).stars(spanCreditHub, profile);

/// The ordinary game reads only proven fixed boards and never closes a gap.
int nextSpanCreditedPairsLevel(SharedState state, String profile, int from) =>
    spanCreditService(state).nextSourceLevel(
      hub: spanCreditHub,
      profile: profile,
      from: from,
      sourceAt: (level) {
        final identity = pairsAuthoredIdentityAt(level);
        if (identity == null) return null;
        final (mode, version, fingerprint) = identity;
        return (
          gameId: pairsGameId,
          modeId: mode,
          sourceLevelId: PairsCommonStep.of(level).key,
          difficultyVersion: version,
          variantKey: fingerprint,
        );
      },
    );

String spanPairsResumeId(String taskId) =>
    'span_grid_${taskId.replaceAll('/', '_')}';

TrailProjection spanCreditProjection(
  SharedState state,
  String profile, {
  required int fromIndex,
}) => spanCreditService(state).project(
  spanCreditHub,
  profile,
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

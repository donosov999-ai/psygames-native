import 'dart:convert';

import '../iowa/model.dart' as iowa;
import '../../shell/trail_checkpoint.dart';
import 'inventory.dart';
import 'plan.dart';

/// Source-side metadata only. It does not read/write profile data, move a
/// cursor, certify a victory, or implement the shared cross-credit engine.
enum AttentionCreditPolicy { trailOnly, conditionalShared }

enum AttentionDealKind { taskSeeded, savedRandom, adaptive, fixedPayouts }

/// Structurally identical to the shell's TrailSourceKey at 6a5b8047; the
/// shell is not copied into this branch and the record grants no credit.
typedef AttentionSourceKey = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String variantKey,
});

class _ModeSpec {
  const _ModeSpec(this.gameId, this.modeId, this.deal, this.reason);
  final String gameId;
  final String modeId;
  final AttentionDealKind deal;
  final String reason;
}

// Explicit routing: identities are not derived by transforming a URL.
const _modeSpecs = <String, _ModeSpec>{
  '/games/stroop': _ModeSpec(
    'stroop',
    'ink',
    AttentionDealKind.taskSeeded,
    'mode_shared_stars_and_fixed_schedule',
  ),
  '/games/stroop-emotional': _ModeSpec(
    'stroop_emotional',
    'levels',
    AttentionDealKind.taskSeeded,
    'language_bank_and_fixed_schedule',
  ),
  '/games/choice-rt': _ModeSpec(
    'choice_rt',
    'levels',
    AttentionDealKind.taskSeeded,
    'fixed_schedule',
  ),
  '/games/flanker': _ModeSpec(
    'flanker',
    'levels',
    AttentionDealKind.taskSeeded,
    'fixed_schedule',
  ),
  '/games/simon': _ModeSpec(
    'simon',
    'levels',
    AttentionDealKind.taskSeeded,
    'fixed_schedule',
  ),
  '/games/ant': _ModeSpec(
    'ant',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_stimulus_schedule',
  ),
  '/games/cpt': _ModeSpec(
    'cpt',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_stimulus_schedule',
  ),
  '/games/switching-task': _ModeSpec(
    'switching_task',
    'mix',
    AttentionDealKind.taskSeeded,
    'mode_shared_stars_and_fixed_schedule',
  ),
  '/games/wcst': _ModeSpec(
    'wcst',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_deal',
  ),
  '/games/go-no-go': _ModeSpec(
    'go_no_go',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_stimulus_schedule',
  ),
  '/games/stop-signal': _ModeSpec(
    'stop_signal',
    'levels',
    AttentionDealKind.adaptive,
    'trail_resets_personal_ssd',
  ),
  '/games/inhibition?mode=mixed': _ModeSpec(
    'inhibition',
    'mixed',
    AttentionDealKind.savedRandom,
    'mode_shared_stars_and_saved_schedule',
  ),
  '/games/posner': _ModeSpec(
    'posner',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_stimulus_schedule',
  ),
  '/games/prl': _ModeSpec(
    'prl',
    'levels',
    AttentionDealKind.taskSeeded,
    'free_mode_and_fixed_schedule',
  ),
  '/games/iowa': _ModeSpec(
    'iowa',
    'levels_60',
    AttentionDealKind.fixedPayouts,
    'requires_certified_length_and_bank_version',
  ),
  '/games/bart': _ModeSpec(
    'bart',
    'levels',
    AttentionDealKind.savedRandom,
    'classic_mode_and_saved_burst_schedule',
  ),
  '/games/roll-and-bank': _ModeSpec(
    'roll_and_bank',
    'levels',
    AttentionDealKind.savedRandom,
    'saved_die_stream',
  ),
};

class AttentionCreditSource {
  const AttentionCreditSource({
    required this.step,
    required this.gameId,
    required this.modeId,
    required this.deal,
    required this.policy,
    required this.reason,
    required this.condition,
  });

  final AttentionStep step;
  final String gameId;
  final String modeId;
  final AttentionDealKind deal;
  final AttentionCreditPolicy policy;
  final String reason;

  /// Exact current model data, not a claim about a historical save's version.
  final String condition;

  /// Only a future, profile-bound event which actually captured these
  /// conditions may use this key. Legacy stars are never sufficient.
  AttentionSourceKey? get proposedSourceKey =>
      policy != AttentionCreditPolicy.conditionalShared
      ? null
      : (
          gameId: gameId,
          modeId: modeId,
          sourceLevelId: '${step.level}',
          difficultyVersion: condition,
          variantKey: 'fixed-payouts:60:initial-2000',
        );

  /// Structurally compatible with the shell's TrailTask record. A non-null
  /// source is only a candidate; an authoritative victory is still required.
  ({String id, AttentionSourceKey? source}) get projectionTask =>
      (id: step.key, source: proposedSourceKey);

  int? get taskSeed => deal == AttentionDealKind.taskSeeded
      ? TrailCheckpoint.seedForTask(step.key)
      : null;

  Map<String, Object?> toJson() => {
    'trailTaskId': step.key,
    'gameId': gameId,
    'modeId': modeId,
    'sourceLevelId': step.level,
    'route': step.route,
    'track': step.track,
    'condition': jsonDecode(condition),
    'dealKind': deal.name,
    if (taskSeed != null) 'trailTaskSeed': taskSeed,
    'policy': policy.name,
    'reason': reason,
    // Existing stars contain neither a mode nor an authored condition version.
    if (proposedSourceKey case final key?)
      'proposedShellSourceKey': {
        'gameId': key.gameId,
        'modeId': key.modeId,
        'sourceLevelId': key.sourceLevelId,
        'difficultyVersion': key.difficultyVersion,
        'variantKey': key.variantKey,
      },
    'legacyStarsProveEquivalence': false,
  };
}

/// The map must be the authored map consumed by the game, not a new generator.
List<AttentionCreditSource> describeAttentionSources(AttentionPlan plan) {
  final byRoute = {for (final source in attentionSources) source.route: source};
  if (byRoute.length != attentionSources.length ||
      byRoute.keys.toSet().difference(_modeSpecs.keys.toSet()).isNotEmpty ||
      _modeSpecs.keys.toSet().difference(byRoute.keys.toSet()).isNotEmpty) {
    throw StateError('Attention source adapter requires explicit mode review');
  }
  final seen = <String>{};
  return List.unmodifiable([
    for (final step in plan.steps) _describe(step, byRoute, seen),
  ]);
}

AttentionCreditSource _describe(
  AttentionStep step,
  Map<String, AttentionSource> byRoute,
  Set<String> seen,
) {
  final spec = _modeSpecs[step.route];
  final source = byRoute[step.route];
  if (step.track != 'regular' ||
      spec == null ||
      source == null ||
      !source.levels.contains(step.level) ||
      !seen.add(step.key)) {
    throw FormatException('Unknown or duplicate attention task: ${step.key}');
  }
  final parameters = source.fingerprint(step.level);
  if (step.route == '/games/iowa' &&
      iowa.IowaGame(level: step.level).trials != 60) {
    throw StateError('Review Iowa route trial count before matching');
  }
  final condition = step.route == '/games/iowa'
      ? iowaSourceCondition(step.level, trials: 60)
      : jsonEncode({'model': parameters});
  return AttentionCreditSource(
    step: step,
    gameId: spec.gameId,
    modeId: spec.modeId,
    deal: spec.deal,
    policy: step.route == '/games/iowa'
        ? AttentionCreditPolicy.conditionalShared
        : AttentionCreditPolicy.trailOnly,
    reason: spec.reason,
    condition: condition,
  );
}

/// Iowa's route builds the same model with 60 picks in both contexts. The
/// full payout bank is included, so a later bank change cannot alias it.
String iowaSourceCondition(int level, {required int trials}) => jsonEncode({
  'levelCondition': iowa.IowaLevel.of(level).condition,
  'trials': trials,
  'startBank': iowa.IowaGame(level: level, trials: trials).startBank,
  'wins': {for (final d in iowa.Deck.values) d.name: iowa.deckWin[d]},
  'losses': {for (final d in iowa.Deck.values) d.name: iowa.deckLossPattern[d]},
});

/// This only compares source conditions. It never proves a win or authorises
/// credit; the shell must provide a profile-bound certified outcome separately.
bool sameIowaConditions(
  AttentionCreditSource task, {
  required int level,
  required int trials,
  required String recordedCondition,
}) =>
    task.gameId == 'iowa' &&
    task.modeId == 'levels_60' &&
    task.step.level == level &&
    trials == 60 &&
    recordedCondition == task.condition;

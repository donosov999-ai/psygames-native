import 'package:flutter/widgets.dart';

import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/credit_service.dart';
import '../../shell/trail/progress.dart';
import '../math_slider/model.dart' show trialsPerRound;
import '../search_counting_credit/sources.dart';
import 'plan.dart';

const countingCreditHub = 'counting_hub_trail';
const _route = '/games/math-slider';
const _gameId = 'math_slider';
final _services = Expando<Future<TrailCreditService>>();

/// The numbered Math Slider bank fixes the entire round, including the
/// warm-up question. Counter, Patterns and SET still use a different random
/// stream on the trail, even when their rules match the personal round.
TrailSourceKey? countingExactSource(Step step) {
  if (step.route != _route || step.rounds != null) return null;
  return resolveHubCredit(step.toJson()).sharedIdentity;
}

Future<TrailCreditService> countingCreditService(SharedState state) =>
    _services[state] ??= _register(state);

Future<TrailCreditService> _register(SharedState state) async {
  try {
    // Registration describes the source catalog, not a profile's route
    // ordering. The authored runner still reads the published map asset and
    // checks the ID and exact source again before accepting a guest result.
    final steps = [...opening, ...sources.values.expand((steps) => steps)];
    final levels = <TrailSourceKey, int>{};
    final tasks = <TrailTask>[];
    for (final step in steps) {
      final source = countingExactSource(step);
      if (source != null) levels[source] = step.gameLevel;
      tasks.add((id: step.taskId, source: source));
    }
    return TrailCreditService.of(state)..register(
      hub: countingCreditHub,
      tasks: tasks,
      applySourceCredit: (profile, source, earned) async {
        final level = levels[source];
        if (level == null) throw StateError('Unknown Counting source');
        final store = SharedLevelStore(state, profile: profile);
        final stars = await store.readStars(_gameId);
        if ((stars[level] ?? 0) < earned) {
          await store.writeStars(_gameId, {...stars, level: earned});
        }
      },
    );
  } catch (_) {
    _services[state] = null;
    rethrow;
  }
}

Future<void> Function(SavedLevelWin)? captureMathSliderVictory(
  BuildContext context, {
  required SharedState state,
  required String profile,
  required int level,
  required String seed,
  required int questionCount,
}) {
  if (GamePreset.isWarmup ||
      seed != 'math-slider-$level' ||
      questionCount != trialsPerRound) {
    return null;
  }
  final source = stockIdentityForNormalLaunch(_route, level, const {});
  final guest = LevelTransition.guestWinOf(context);
  if (source == null || (GamePreset.isTransit && guest == null)) return null;
  return (result) async {
    if (result.level != level ||
        !context.mounted ||
        state.activeProfile != profile) {
      return;
    }
    if (guest != null) {
      guest(source, result);
    } else {
      await TrailCreditService.of(state).recordSourceVictory(
        profile: profile,
        source: source,
        stars: result.stars,
      );
    }
  };
}

Future<void> recoverMathSliderCredit(
  SharedState state,
  String profile,
  LevelLadder ladder,
) async {
  if (GamePreset.isTransit ||
      GamePreset.isWarmup ||
      ladder.isReplay ||
      GamePreset.str('level').isNotEmpty ||
      GamePreset.str('trials').isNotEmpty ||
      state.get('psygames_resume_${_gameId}_${SharedState.progressProfile(profile)}') != null) {
    return;
  }
  try {
    final source = stockIdentityForNormalLaunch(_route, ladder.level, const {});
    final service = TrailCreditService.of(state);
    if (state.get(TrailCreditLedger.storageKey(profile, countingCreditHub)) ==
            null &&
        (source == null || !service.hasSourceVictory(profile, source))) {
      return;
    }
    final credit = await countingCreditService(state);
    await credit.recover(countingCreditHub, profile);
    final next = credit.nextSourceLevel(
      hub: countingCreditHub,
      profile: profile,
      from: ladder.level,
      sourceAt: (level) =>
          stockIdentityForNormalLaunch(_route, level, const {}),
    );
    if (next != ladder.level && state.activeProfile == profile) {
      await ladder.setLevel(next);
    }
  } catch (error) {
    debugPrint('Counting credit not ready: ${error.runtimeType}');
  }
}

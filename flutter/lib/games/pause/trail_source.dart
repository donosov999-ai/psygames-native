import 'dart:convert';

import 'package:practice_kit/practice_kit.dart';

import 'breathing.dart';
import 'eye_gym.dart';

/// Local source contract until the common trail credit port is available.
/// These IDs describe tasks, not a position in the trail or a personal rank.
class RelaxationSource {
  const RelaxationSource(
    this.taskId,
    this.gameId,
    this.route,
    this.modeId,
    this.sourceId,
    this.rulesVersion,
    this.signature,
  );

  final String taskId;
  final String gameId;
  final String route;
  final String modeId;
  final String sourceId;
  final int rulesVersion;
  final String signature;
}

enum RelaxationLaunch { standalone, relaxationTrail, other }

/// Optional section port. The common host supplies origin and attempt ID,
/// and decides whether/how the candidate can be stored.
class RelaxationTrailObserver {
  const RelaxationTrailObserver({
    required this.launch,
    required this.nextAttemptId,
    required this.onCompletion,
  });

  final RelaxationLaunch launch;
  final String Function() nextAttemptId;
  final void Function(RelaxationCompletion) onCompletion;
}

class RelaxationCompletion {
  const RelaxationCompletion(this.source, this.profileId, this.attemptId);

  final RelaxationSource source;
  final String profileId;
  final String attemptId;
}

class RelaxationAttempt {
  const RelaxationAttempt({
    required this.launch,
    required this.profileId,
    required this.attemptId,
    required this.initialSignature,
  });

  final RelaxationLaunch launch;
  final String profileId;
  final String attemptId;
  final String initialSignature;

  /// Credit admission only. Storage, the current slot, and idempotency belong
  /// to the core. No game result, reward or statistic is written here.
  RelaxationCompletion? admit({
    required RelaxationSource source,
    required String activeProfileId,
    required String finalSignature,
    required bool naturallyCompleted,
    required bool editedOrSkipped,
  }) {
    if (launch == RelaxationLaunch.other ||
        profileId.isEmpty ||
        profileId != activeProfileId ||
        attemptId.isEmpty ||
        !naturallyCompleted ||
        editedOrSkipped ||
        initialSignature != source.signature ||
        finalSignature != source.signature) {
      return null;
    }
    return RelaxationCompletion(source, profileId, attemptId);
  }
}

/// Snapshot the performed timeline. Plan ID alone cannot distinguish an
/// extended plan, nor detect a change in a catalog program with the same ID.
/// Translated text is presentation; only included fields affect this match.
String practiceTrailSignature(Json plan, {required String modeId}) =>
    jsonEncode([
      modeId,
      plan['version'],
      plan['mode'],
      plan['context'],
      plan['guideMode'],
      plan['visualLeaderMode'],
      plan['durationMs'],
      for (final selection in objects(plan['selections']))
        [selection['setId'], selection['programId']],
      for (final step in objects(plan['timeline']))
        [
          step['lane'],
          step['setId'],
          step['programId'],
          step['stepId'],
          step['startMs'],
          step['endMs'],
          step['channel'],
          step['motion'],
          step['attentionPeakStartMs'],
          step['attentionPeakEndMs'],
        ],
    ]);

String eyeTrailSignature(EyeGymRun run) => jsonEncode([
  run.byLevel ? 'ranked-full' : 'free',
  run.level,
  run.speed,
  for (final step in run.steps) [step.key, step.pattern, step.dur],
]);

Json relaxationSoloPlan(
  Practices engine, {
  required String set,
  required String program,
  required int durationMs,
  String locale = 'ru',
}) => engine.plan({
  'mode': 'solo',
  'context': 'desk-visible',
  'locale': locale,
  'guideMode': 'visual',
  'durationMs': durationMs,
  'selections': [
    {'setId': set, 'programId': program},
  ],
  'acknowledgedWarnings': const <String>[],
  'confirmedPriorExperience': const <String>[],
  'allowExperimental': true,
  'soloCompletions': const <String, int>{},
  'advisory': true,
});

/// One proven current stock variant per source. These are candidates for the
/// common map authoring API; no personal data or published map is consulted.
List<RelaxationSource> relaxationTrailSources(Practices engine) {
  final breath = breathTechFor('box');
  final duration = breathDurationMs(
    steps: objects(engine.program('breathing', breath.program)['steps']),
    format: 'cycles',
    cycles: 6,
    minutes: 0,
  );
  final breathPlan = relaxationSoloPlan(
    engine,
    set: 'breathing',
    program: breath.program,
    durationMs: duration,
  );
  final eyes = eyeGymLevel(1);
  final eyeRun = EyeGymRun(
    steps: eyeSteps('full', eyes.scale),
    level: 1,
    byLevel: true,
    speed: eyes.speed,
    now: 0,
  );
  final pausePlan = relaxationSoloPlan(
    engine,
    set: 'relaxation',
    program: 'pmr-groups',
    durationMs: 120000,
  );
  const breathMode = 'box:cycles:6';
  const pauseMode = 'solo:desk-visible:visual:120000';
  return List.unmodifiable([
    RelaxationSource(
      'relaxation/breathing/box-6cy-v1',
      'breathing',
      '/games/breathing',
      breathMode,
      'breathing/box',
      1,
      practiceTrailSignature(breathPlan, modeId: breathMode),
    ),
    RelaxationSource(
      'relaxation/eye-gym/full-l1-v1',
      'eye_gym',
      '/games/eye-gym',
      'ranked-full',
      'eye_gym/ranked-full/1',
      1,
      eyeTrailSignature(eyeRun),
    ),
    RelaxationSource(
      'relaxation/pause/pmr-groups-2min-v1',
      'pause',
      '/games/pause',
      pauseMode,
      'relaxation/pmr-groups',
      1,
      practiceTrailSignature(pausePlan, modeId: pauseMode),
    ),
  ]);
}

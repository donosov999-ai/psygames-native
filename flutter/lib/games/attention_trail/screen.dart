import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_step_preview.dart';
import '../stroop/screen.dart' show StroopSetupPreview;
import 'extra_cards.dart';
import 'inventory.dart';
import 'plan.dart';

/// Порядок, в котором прежняя тропа хранила пройденное по номерам уровней.
String attentionTrailOrderKey(String profile) =>
    SharedState.gamePreferenceKey('attention_trail_order');

/// «Тропа внимания» объявляет только свои задания. Порядок, следующий шаг, «Пропустить»,
/// настройки и сохранение — у общей тропы [AuthoredHubTrail].
class AttentionTrailScreen extends StatelessWidget {
  const AttentionTrailScreen({super.key, required this.state, this.plan});
  final SharedState state;

  /// An explicitly supplied authored plan keeps its exact order. The standard
  /// hub route loads its full catalogue and allows per-profile scheduling.
  final AttentionPlan? plan;

  @override
  Widget build(BuildContext context) => AuthoredHubTrail(
    state: state,
    host: 'attention_trail',
    title: L.t('attentionConflict'),
    startKey: const Key('attention-trail-start'),
    adaptive: plan == null,
    allowReplay: false,
    load: () async => [
      for (final step in (plan ?? AttentionPlan.decode(await rootBundle.loadString(AttentionPlan.asset))).steps)
        _step(step),
    ],
    numberedOrder: () => _savedOrder(state),
    composition: plan != null ? null : AuthoredTrailComposition(
      hubRoute: '/games/attention-conflict',
      trailRoute: '/games/attention-trail',
      suiteIds: attentionHubModeSuites,
      additionalCards: attentionExtraCards,
      preferredFirst: '/games/stroop',
      orderByMastery: false,
      playlistStep: (step) => _step(AttentionStep(step.route, step.level), game: step.game),
    ),
  );
}

List<String> _savedOrder(SharedState state) {
  final raw = state.get(attentionTrailOrderKey(state.activeProfile));
  return [
    if (raw != null)
      for (final row in jsonDecode(raw) as List)
        AttentionStep.fromJson((row as Map).cast<String, dynamic>()).key,
  ];
}

AuthoredTrailStep _step(AttentionStep step, {String? game}) => AuthoredTrailStep(
  step.key, step.route,
  (context, state, host, {skipAction}) => LevelTransition.play(
    context,
    state: state,
    host: host,
    step: LadderTransit(game: step.route, gameLevel: step.level, taskId: step.key),
    skipAction: skipAction,
  ),
  rosterRoute: game ?? Uri.parse(step.route).path,
  modeRoute: step.route,
  level: step.level,
  preview: TrailStepPreview(
    taskId: step.key,
    route: step.route,
    example: Uri.parse(step.route).path == '/games/stroop' ? const StroopSetupPreview() : null,
  ),
);

import 'package:flutter/material.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/profile_schedule.dart' show TrailSettingsGame;
import '../../shell/trail_step_preview.dart';
import '../memory_matrix/screen.dart' show MatrixSetupPreview;
import '../picture_pairs/model.dart' show pairsResumeVersion;
import 'trail_checkpoint.dart';
import 'trail_credit.dart';
import 'trail_map.g.dart';
import 'trail_sources.dart';

final spanTrailSteps = spanTrailStepsFrom(spanTrailSources());

/// Match one checkbox per catalogue game, not per layout, delivery or seed.
String spanTrailRosterRoute(SpanTrailStep step) => Uri.parse(step.route).path;

/// «Быстрый счёт» был режимом «Корси» и стоял в настройках тропы в наборе «Позиции». Он там и
/// остаётся своей строкой: у того, кто выбирал игры сам, его ступени не пропадут.
Map<String, TrailSettingsGame> spanTrailGroups() => {
  '/games/quick-count': (id: '/games/memory-matrix', label: L.t('suitePositions')),
};

/// Адрес режима без служебной пометки тропы.
String _playRoute(String route) {
  final uri = Uri.parse(route);
  final query = {...uri.queryParameters}..remove('spanTrail');
  return query.isEmpty
      ? uri.path
      : uri.replace(queryParameters: query).toString();
}

/// «Тропа памяти» объявляет только свои задания. Порядок, следующий шаг, «Пропустить»,
/// настройки и сохранение — у общей тропы [AuthoredHubTrail].
class SpanTrailScreen extends StatelessWidget {
  const SpanTrailScreen({super.key, required this.state});
  final SharedState state;

  @override
  Widget build(BuildContext context) => AuthoredHubTrail(
    state: state,
    host: spanCreditHub,
    title: L.t('spanGroup'),
    startKey: const Key('span-trail-start'),
    adaptive: true,
    load: () async => spanTrailSteps.map(_authored).toList(),
    loadCredit: (state) async => spanCreditService(state),
    hasResume: (id) => _hasAttempt(state, id),
    numberedOrder: () => spanTrailMap,
    composition: AuthoredTrailComposition(
      hubRoute: '/games/span',
      trailRoute: '/games/span-trail',
      suiteIds: const {'suite_positions'},
      displayGroups: spanTrailGroups(),
      orderByMastery: false,
      playlistStep: _fromPlaylist,
    ),
  );
}

AuthoredTrailStep _authored(SpanTrailStep step) => _step(
  step.id, step.name, step.route, step.level,
  game: spanTrailRosterRoute(step),
);

AuthoredTrailStep _fromPlaylist(PlaylistStep step) => _step(
  step.id, step.label,
  '${step.route}${step.route.contains('?') ? '&' : '?'}spanTrail=1', step.level,
  game: step.game,
);

AuthoredTrailStep _step(String id, String label, String route, int level, {required String game}) {
  final uri = Uri.parse(route);
  return AuthoredTrailStep(
    id, label,
    (context, state, host, {skipAction}) => LevelTransition.play(
      context,
      state: state,
      host: host,
      step: LadderTransit(
        game: '$route&spanTrailTask=${Uri.encodeQueryComponent(id)}',
        gameLevel: level,
        taskId: id,
      ),
      credit: spanGuestCredit(state, id),
      skipAction: skipAction,
    ),
    rosterRoute: game,
    modeRoute: _playRoute(route),
    level: level,
    preview: TrailStepPreview(
      taskId: id,
      route: route,
      example: uri.path == '/games/memory-matrix'
          ? MatrixSetupPreview.trail(
              level: level,
              mode: uri.queryParameters['mode'] ?? 'static',
              size: int.tryParse(uri.queryParameters['size'] ?? '') ?? 3,
            )
          : null,
    ),
  );
}

bool _hasAttempt(SharedState state, String id) {
  final profile = state.activeProfile;
  return SpanTrailCheckpoint.has(state, profile, id) ||
      (id.startsWith('picture-pairs/') &&
          ResumeStore(state, spanPairsResumeId(id), pairsResumeVersion, profile: profile).peek() != null);
}

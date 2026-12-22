import '../sudoku/modes.dart';
import '../../shell/authored_hub_trail.dart';
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_step_preview.dart';

import 'playlist.dart';

/// Один проход по всем играм каталога. Уровень на старте — текущий уровень
/// пользователя в этой игре из единого прогресса, а не фиксированная единица.
Future<List<AuthoredTrailStep>> loadUnifiedTrail(SharedState state) async =>
    prepareUnifiedTrail(state, await loadUnifiedPlaylist());

/// Launch adapter. The common trail runner receives ready tasks and selects
/// their order; only legacy current-level entries need the player's state.
Future<List<AuthoredTrailStep>> prepareUnifiedTrail(
  SharedState state,
  List<UnifiedPlaylistEntry> playlist,
) async {
  final store = SharedLevelStore(state);
  final steps = <AuthoredTrailStep>[];
  for (final entry in playlist) {
    final uri = Uri.parse(entry.route);
    final mode = uri.path == '/games/sudoku'
        ? sideModeFrom(uri.queryParameters['mode'])
        : null;
    final level = mode != null
        ? SideProgress(state, mode).step
        : (await store.readInt('${entry.levelKey}.level') ?? 1);
    steps.add(
      AuthoredTrailStep(
        entry.id,
        L.t(entry.nameKey),
        (context, shared, host, {skipAction}) => LevelTransition.play(
          context,
          state: shared,
          host: host,
          step: LadderTransit(
            game: entry.route,
            gameLevel: level,
            taskId: entry.id,
          ),
          skipAction: skipAction,
        ),
        preview: TrailStepPreview(taskId: entry.id, route: entry.route),
      ),
    );
  }
  return List.unmodifiable(steps);
}

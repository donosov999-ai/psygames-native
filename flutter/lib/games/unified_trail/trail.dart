import '../../shell/authored_hub_trail.dart';
import '../../shell/hub_screen.dart' show HubCard, HubCardRoster;
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/standalone_game_homes.dart';
import '../../shell/trail_step_preview.dart';

/// Практики и сами развилки в общую тропу не входят: это не тренировочные игры.
bool _isGame(String route) {
  if (!route.startsWith('/games/')) return false;
  const excluded = {
    '/games/relaxation-hub',
    '/games/relaxation-trail',
    '/games/pause',
    '/games/breathing',
    '/games/eye-gym',
  };
  if (excluded.contains(route)) return false;
  return true;
}

/// Один проход по всем играм каталога. Уровень на старте — текущий уровень
/// пользователя в этой игре из единого прогресса, а не фиксированная единица.
Future<List<AuthoredTrailStep>> loadUnifiedTrail(SharedState state) async {
  final bundle = await HubCardRoster.loadCatalog();
  final cards = <String, HubCard>{};
  for (final list in (bundle['hubs'] as Map).values) {
    for (final raw in list as List) {
      final card = HubCard.fromJson(raw as Map<String, dynamic>);
      if (_isGame(card.route)) cards[card.route] = card;
    }
  }
  for (final raw in (bundle['extra'] as Map).values) {
    final card = HubCard.fromJson(raw as Map<String, dynamic>);
    if (_isGame(card.route)) cards[card.route] = card;
  }
  final store = SharedLevelStore(state);
  final steps = <AuthoredTrailStep>[];
  for (final card in cards.values) {
    final id = 'unified/${card.route}';
    final levelKey = card.levelKey ?? StandaloneGameHomes.levelKey(card.route);
    final level = await store.readInt('$levelKey.level') ?? 1;
    steps.add(AuthoredTrailStep(
      id,
      L.t(card.nameKey),
      (context, shared, host, {skipAction}) => LevelTransition.play(
        context,
        state: shared,
        host: host,
        step: LadderTransit(game: card.route, gameLevel: level, taskId: id),
        skipAction: skipAction,
      ),
      preview: TrailStepPreview(taskId: id, route: card.route),
    ));
  }
  return steps;
}
